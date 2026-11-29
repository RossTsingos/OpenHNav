#!/usr/bin/env python3
"""QNX F3S (flash filesystem v3) reader for MMI 3G `efs-*.efs` images.

Handles the *uncompressed* F3S variant used by main unit MU9308 (MMI 3G High,
variant 41): `align_pow2 == 2`, `QSSL_F3S` signature at offset 0x2c.

Format reference: `research/F3S_FORMAT.md` in dspl1236/MMI3G-Toolkit (MIT),
cross-checked byte-for-byte against our own `efs-system.efs` headers before
use. The scan strategy below (locate every `stat_s`, walk back to its dirent
header) is the one that document describes.

IMPORTANT CAVEAT — output is FLAT, not a tree.
  Directory membership lives in the F3S extent records (`first_unit` /
  `first_index`) and this reader does not follow them. Do not assume the dirent
  stream is depth-first: on our `efs-system.efs`, attributing each file to the
  nearest preceding directory puts `lsd.sh` under `HMITunerEvolution` instead of
  `lsd`. Entry names are basenames with no recoverable path.

IMPORTANT CAVEAT — file sizes are heuristic.
  `stat_s` carries no size field. Real sizes live in the F3S extent records,
  which this reader does not resolve. We take a file's content as running from
  the end of its `stat_s` to the start of the next dirent header, which means
  trailing flash padding (0xff) and inter-record slack are included. Text files
  are therefore over-long by a few bytes of 0xff; binaries may be over-long.
  Use --strip-pad for text. Never treat an extracted length as authoritative.

Usage:
  f3s.py info    <image>
  f3s.py list    <image> [--filter SUBSTR]
  f3s.py extract <image> <outdir> [--filter SUBSTR] [--strip-pad]
"""
import argparse
import os
import struct
import sys

FTYPE = {0x1: "fifo", 0x2: "chr", 0x4: "dir", 0x6: "blk",
         0x8: "file", 0xa: "link", 0xc: "sock"}


def u16(d, o):
    return struct.unpack_from("<H", d, o)[0]


def u32(d, o):
    return struct.unpack_from("<I", d, o)[0]


def read_headers(d):
    """unit_info_s @0, unit_logi_s @0x10, boot_info_s @(sig-4)."""
    sig = d.find(b"QSSL_F3S")
    if sig < 0:
        raise ValueError("no QSSL_F3S signature — not an F3S image")
    b = sig - 4
    h = {
        "unit_struct_size": u16(d, 0),
        "endian": chr(d[2]),
        "unit_pow2": u16(d, 4),
        "erase_count": u32(d, 8),
        "logi_struct_size": u16(d, 0x10),
        "logi": u16(d, 0x12),
        "age": u32(d, 0x14),
        "md5": d[0x18:0x28].hex(),
        "boot_off": b,
        "rev_major": d[b + 2],
        "rev_minor": d[b + 3],
        "unit_index": u16(d, b + 12),
        "unit_total": u16(d, b + 14),
        "unit_spare": u16(d, b + 16),
        "align_pow2": u16(d, b + 18),
        "root_unit": u16(d, b + 20),
        "root_index": u16(d, b + 22),
    }
    h["unit_size"] = 1 << h["unit_pow2"]
    h["dirent_start"] = b + 24
    return h


def scan(d):
    """Find every dirent by locating `stat_s` and walking back to its header.

    dirent := u16 struct_size(8) | u8 moves | u8 namelen | u16 first_unit
              | u16 first_index | name[align4(namelen)] | stat_s(20)
    stat_s := u16 struct_size(20) | u16 mode | u32 uid | u32 gid
              | u32 mtime | u32 ctime
    """
    out = []
    n = len(d)
    i = 0
    while i < n - 24:
        # candidate stat_s: struct_size == 20 and mode's type nibble is known
        if d[i] == 0x14 and d[i + 1] == 0x00 and (d[i + 3] >> 4) in FTYPE:
            for back in range(4, 140, 4):
                h = i - 8 - back
                if h < 0:
                    break
                if d[h] != 0x08 or d[h + 1] != 0x00:
                    continue
                namelen = d[h + 3]
                if not 1 <= namelen <= 128:
                    continue
                if h + 8 + ((namelen + 3) & ~3) != i:
                    continue
                raw = d[h + 8:h + 8 + namelen].rstrip(b"\x00")
                try:
                    name = raw.decode("ascii")
                except UnicodeDecodeError:
                    continue
                if not name or not all(0x20 <= c < 0x7f for c in raw):
                    continue
                mode = u16(d, i + 2)
                out.append({
                    "hdr": h, "stat": i, "name": name, "mode": mode,
                    "type": FTYPE[(mode >> 12) & 0xf],
                    "uid": u32(d, i + 4), "gid": u32(d, i + 8),
                    "mtime": u32(d, i + 12), "ctime": u32(d, i + 16),
                    "first_unit": u16(d, h + 4), "first_index": u16(d, h + 6),
                })
                break
        i += 1

    out.sort(key=lambda e: e["stat"])

    # Content runs from end of stat_s to the next dirent header (heuristic).
    for k, e in enumerate(out):
        e["content_start"] = e["stat"] + 20
        e["content_end"] = out[k + 1]["hdr"] if k + 1 < len(out) else n
        e["size"] = max(0, e["content_end"] - e["content_start"])

    # NOTE: no parent/path attribution. Tempting as it is to assume the dirent
    # stream is depth-first and attribute each file to the nearest preceding
    # directory, that is demonstrably wrong on this image: `lsd.sh` would land
    # under `HMITunerEvolution` rather than `lsd`. Real directory membership is
    # held in the F3S extent records (`first_unit`/`first_index`), which this
    # reader does not resolve. Output is therefore a flat list, and callers must
    # not infer paths from it.
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("cmd", choices=["info", "list", "extract"])
    ap.add_argument("image")
    ap.add_argument("outdir", nargs="?")
    ap.add_argument("--filter", help="only entries whose name contains this")
    ap.add_argument("--strip-pad", action="store_true",
                    help="strip trailing 0xff/0x00 flash padding (text files)")
    a = ap.parse_args()

    d = open(a.image, "rb").read()
    h = read_headers(d)

    if a.cmd == "info":
        print(f"image            {a.image}")
        print(f"size             {len(d):,}")
        print(f"endian           {h['endian']!r}")
        print(f"unit_pow2        {h['unit_pow2']} -> {h['unit_size']:,} bytes/unit")
        print(f"unit_total       {h['unit_total']}"
              f"  ({h['unit_total'] * h['unit_size']:,} bytes)")
        print(f"unit_spare       {h['unit_spare']}")
        print(f"align_pow2       {h['align_pow2']}"
              f"  ({'uncompressed' if h['align_pow2'] == 2 else 'COMPRESSED - unsupported'})")
        print(f"f3s rev          {h['rev_major']}.{h['rev_minor']}")
        print(f"root extptr      ({h['root_unit']}:{h['root_index']})")
        print(f"erase_count      {h['erase_count']}")
        print(f"md5              {h['md5']}")
        print(f"dirents start    0x{h['dirent_start']:x}")
        if h["align_pow2"] != 2:
            print("\nWARNING: compressed F3S variant; this reader handles only align_pow2=2")
            return 1
        e = scan(d)
        kinds = {}
        for x in e:
            kinds[x["type"]] = kinds.get(x["type"], 0) + 1
        print(f"entries          {len(e)}  {kinds}")
        return 0

    entries = scan(d)
    if a.filter:
        entries = [e for e in entries if a.filter.lower() in e["name"].lower()]

    if a.cmd == "list":
        for e in entries:
            sz = f"{e['size']:>9,}" if e["type"] == "file" else " " * 9
            print(f"{e['type']:<4} {e['mode'] & 0o7777:04o} {sz}  "
                  f"@0x{e['content_start']:08x}  ({e['first_unit']}:"
                  f"{e['first_index']})  {e['name']}")
        return 0

    # extract
    if not a.outdir:
        ap.error("extract needs an outdir")
    written = 0
    os.makedirs(a.outdir, exist_ok=True)
    for e in entries:
        if e["type"] != "file" or e["size"] <= 0:
            continue
        sub = a.outdir
        body = d[e["content_start"]:e["content_end"]]
        if a.strip_pad:
            body = body.rstrip(b"\xff").rstrip(b"\x00")
        # basename only: never trust an image-supplied path
        p = os.path.join(sub, os.path.basename(e["name"]))
        if os.path.exists(p):
            p = f"{p}.0x{e['hdr']:x}"
        with open(p, "wb") as f:
            f.write(body)
        written += 1
    print(f"wrote {written} files to {a.outdir}/")
    return 0


if __name__ == "__main__":
    sys.exit(main())
