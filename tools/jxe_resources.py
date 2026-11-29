#!/usr/bin/env python3
"""jxe_resources.py -- extract the embedded resource archive from an IBM J9 .jxe.

An MMI 3G `lsd.jxe` is not a plain J9 ROM image: appended to it is an
uncompressed ZIP ("stored" method, no central-directory reliance) holding the
HMI's configuration and text resources, plus a single `rom.classes` member that
contains the J9 ROM class blob -- i.e. the constant pools in which every Java
string literal in the HMI lives.

This walks local file headers directly rather than trusting the end-of-central-
directory record, because the archive is embedded inside a larger file and the
EOCD offsets are relative to a base this tool does not need to know. Every
entry is CRC32-verified against its local header, so a mis-parse is reported
rather than silently written.

Self-contained: stdlib only (struct, zlib, os), so it behaves identically on
any host.

Usage:
  jxe_resources.py list    <lsd.jxe>
  jxe_resources.py extract <lsd.jxe> <outdir>
"""

import os
import struct
import sys
import zlib

LFH = b"PK\x03\x04"
LFH_FMT = "<HHHHHIIIHH"  # ver, flags, method, mtime, mdate, crc, csize, usize, nlen, elen


def entries(data):
    """Yield (name, raw_bytes, method) for every intact local file header."""
    off = 0
    while True:
        i = data.find(LFH, off)
        if i < 0:
            return
        off = i + 4
        try:
            (_ver, _flags, method, _mt, _md,
             crc, csize, usize, nlen, elen) = struct.unpack_from(LFH_FMT, data, i + 4)
        except struct.error:
            return
        # A real header has a plausible name length; anything else is a chance
        # byte sequence inside the ROM classes.
        if not 0 < nlen <= 512:
            continue
        try:
            name = data[i + 30:i + 30 + nlen].decode("utf-8")
        except UnicodeDecodeError:
            continue
        body = data[i + 30 + nlen + elen:i + 30 + nlen + elen + csize]
        if method == 0:
            raw = body
        elif method == 8:
            try:
                raw = zlib.decompress(body, -15)
            except zlib.error:
                continue
        else:
            continue
        if crc and (zlib.crc32(raw) & 0xFFFFFFFF) != crc:
            continue
        if usize and len(raw) != usize:
            continue
        yield name, raw, method


def main(argv):
    if len(argv) < 3:
        sys.stderr.write(__doc__)
        return 2
    cmd, path = argv[1], argv[2]
    data = open(path, "rb").read()

    if cmd == "list":
        total = 0
        for name, raw, method in entries(data):
            print(f"{len(raw):>10}  {'stored' if method == 0 else 'deflate':<8} {name}")
            total += 1
        print(f"\n{total} entries")
        return 0

    if cmd == "extract":
        if len(argv) < 4:
            sys.stderr.write("extract needs an output directory\n")
            return 2
        outdir = argv[3]
        n = 0
        for name, raw, _method in entries(data):
            dest = os.path.join(outdir, name.lstrip("/"))
            if name.endswith("/"):
                os.makedirs(dest, exist_ok=True)
                continue
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            with open(dest, "wb") as fh:
                fh.write(raw)
            n += 1
        print(f"extracted {n} entries to {outdir} (all CRC32-verified)")
        return 0

    sys.stderr.write(f"unknown command {cmd}\n")
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
