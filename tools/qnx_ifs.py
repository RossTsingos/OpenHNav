#!/usr/bin/env python3
"""
qnx_ifs.py -- QNX6 Image Filesystem (IFS) reader/extractor.

Parses the QNX Neutrino boot image format used by Harman/Becker MMI 3G
firmware (ifs-root.ifs, ifs-emg.ifs).

Layout:
  [startup_header] [startup code] [image_header "imagefs"] [dirents...] [file data]

Structures follow QNX 6.x <sys/image.h>. All offsets inside the image
filesystem are relative to the start of the image_header.

Usage:
  qnx_ifs.py list    <image.ifs>
  qnx_ifs.py extract <image.ifs> <outdir>
  qnx_ifs.py info    <image.ifs>
"""

import os
import struct
import sys

STARTUP_SIG_LE = 0x00FF7EEB
IMAGE_SIG = b"imagefs"

S_IFMT = 0o170000
S_IFIFO = 0o010000
S_IFCHR = 0o020000
S_IFDIR = 0o040000
S_IFBLK = 0o060000
S_IFREG = 0o100000
S_IFLNK = 0o120000


class IfsError(Exception):
    pass


class Entry:
    __slots__ = ("ino", "mode", "uid", "gid", "mtime", "path", "kind",
                 "offset", "size", "target", "dev", "rdev")

    def __init__(self, **kw):
        for k in self.__slots__:
            setattr(self, k, kw.get(k))

    @property
    def perm(self):
        return self.mode & 0o7777

    def __repr__(self):
        return f"<{self.kind} {self.path} ino={self.ino} size={self.size}>"


class IfsImage:
    def __init__(self, data):
        self.data = data
        self.startup = None
        self.img_base = None
        self.hdr = {}
        self.entries = []
        self._parse()

    # ---------- startup header ----------

    def _parse_startup(self):
        d = self.data
        if len(d) < 256:
            raise IfsError("file too small")
        sig = struct.unpack_from("<I", d, 0)[0]
        if sig != STARTUP_SIG_LE:
            return None
        # struct startup_header (QNX 6.x), little endian
        f = struct.unpack_from("<IBBHIIIIIIIIIIHHI", d, 0)
        names = ("signature", "version", "flags1", "flags2", "header_size",
                 "machine", "startup_vaddr", "paddr_bias", "image_paddr",
                 "ram_paddr", "ram_size", "startup_size", "stored_size",
                 "imagefs_paddr", "imagefs_size", "preboot_size", "zero0")
        # machine is uint16 + flags; use explicit field layout instead
        s = {}
        (s["signature"], s["version"], s["flags1"], s["flags2"],
         s["header_size"], s["machine"], s["startup_vaddr"], s["paddr_bias"],
         s["image_paddr"], s["ram_paddr"], s["ram_size"], s["startup_size"],
         s["stored_size"], s["imagefs_paddr"], s["imagefs_size"],
         s["preboot_size"]) = struct.unpack_from(
            "<IBBHHHIIIIIIIIIH", d, 0)
        self.startup = s
        return s

    # ---------- image header ----------

    def _find_image_header(self):
        d = self.data
        # Prefer the signature whose header fields are self-consistent.
        pos = -1
        while True:
            pos = d.find(IMAGE_SIG, pos + 1)
            if pos < 0:
                return None
            if pos + 0x60 > len(d):
                return None
            flags = d[pos + 7]
            image_size, hdr_dir_size, dir_offset = struct.unpack_from(
                "<III", d, pos + 8)
            if not (0 < image_size <= len(d) - pos):
                continue
            if not (0 < dir_offset < hdr_dir_size <= image_size):
                continue
            return pos
        return None

    def _parse_image_header(self, base):
        d = self.data
        h = {}
        h["flags"] = d[base + 7]
        (h["image_size"], h["hdr_dir_size"], h["dir_offset"]) = \
            struct.unpack_from("<III", d, base + 8)
        h["boot_ino"] = struct.unpack_from("<4I", d, base + 20)
        (h["script_ino"], h["chain_paddr"]) = struct.unpack_from(
            "<II", d, base + 36)
        h["spare"] = struct.unpack_from("<10I", d, base + 44)
        h["mountflags"] = struct.unpack_from("<I", d, base + 84)[0]
        mp_end = d.find(b"\x00", base + 88)
        h["mountpoint"] = d[base + 88:mp_end].decode("latin-1")
        self.hdr = h
        return h

    # ---------- dirents ----------

    def _parse_dirents(self, base, h):
        d = self.data
        off = base + h["dir_offset"]
        end = base + h["hdr_dir_size"]
        out = []
        while off < end:
            size, extattr_offset, ino, mode, gid, uid, mtime = \
                struct.unpack_from("<HHIIIII", d, off)
            if size == 0:
                break
            rec = d[off:off + size]
            body = 24  # offset of the union within the dirent
            ftype = mode & S_IFMT
            e = Entry(ino=ino & 0x0FFFFFFF, mode=mode, uid=uid, gid=gid,
                      mtime=mtime, size=0, offset=None, target=None)
            try:
                if ftype == S_IFREG:
                    foff, fsize = struct.unpack_from("<II", rec, body)
                    path = self._cstr(rec, body + 8)
                    e.kind = "file"
                    e.offset = foff
                    e.size = fsize
                    e.path = path
                elif ftype == S_IFDIR:
                    e.kind = "dir"
                    e.path = self._cstr(rec, body)
                elif ftype == S_IFLNK:
                    sym_off, sym_size = struct.unpack_from("<HH", rec, body)
                    path = self._cstr(rec, body + 4)
                    e.kind = "symlink"
                    e.path = path
                    e.target = self._cstr(rec, body + 4 + sym_off)
                    e.size = sym_size
                else:
                    dev, rdev = struct.unpack_from("<II", rec, body)
                    e.kind = "device"
                    e.dev, e.rdev = dev, rdev
                    e.path = self._cstr(rec, body + 8)
            except Exception:
                off += size
                continue
            if e.path is not None:
                out.append(e)
            off += size
        self.entries = out
        return out

    @staticmethod
    def _cstr(buf, off):
        end = buf.find(b"\x00", off)
        if end < 0:
            end = len(buf)
        return buf[off:end].decode("latin-1")

    # ---------- driver ----------

    def _parse(self):
        self._parse_startup()
        base = self._find_image_header()
        if base is None:
            raise IfsError("no valid 'imagefs' image header found")
        self.img_base = base
        h = self._parse_image_header(base)
        self._parse_dirents(base, h)

    def read(self, entry):
        if entry.kind != "file":
            return b""
        start = self.img_base + entry.offset
        return self.data[start:start + entry.size]

    # ---------- output ----------

    def info(self):
        lines = []
        if self.startup:
            s = self.startup
            lines.append("startup_header:")
            for k in ("version", "flags1", "flags2", "header_size", "machine",
                      "startup_vaddr", "paddr_bias", "image_paddr",
                      "ram_paddr", "ram_size", "startup_size", "stored_size",
                      "imagefs_paddr", "imagefs_size", "preboot_size"):
                v = s[k]
                lines.append(f"  {k:<16} 0x{v:08x} ({v})")
        else:
            lines.append("startup_header: ABSENT (raw imagefs, not bootable)")
        lines.append(f"image_header at file offset {self.img_base} "
                     f"(0x{self.img_base:x})")
        h = self.hdr
        for k in ("flags", "image_size", "hdr_dir_size", "dir_offset",
                  "script_ino", "chain_paddr", "mountflags"):
            lines.append(f"  {k:<16} 0x{h[k]:08x} ({h[k]})")
        lines.append(f"  boot_ino         {h['boot_ino']}")
        lines.append(f"  mountpoint       {h['mountpoint']!r}")
        counts = {}
        for e in self.entries:
            counts[e.kind] = counts.get(e.kind, 0) + 1
        lines.append(f"entries: {len(self.entries)} {counts}")
        total = sum(e.size for e in self.entries if e.kind == "file")
        lines.append(f"total file bytes: {total}")
        return "\n".join(lines)

    def listing(self):
        rows = []
        for e in sorted(self.entries, key=lambda x: x.path):
            k = {"file": "-", "dir": "d", "symlink": "l", "device": "c"}[e.kind]
            extra = f" -> {e.target}" if e.kind == "symlink" else ""
            rows.append(f"{k}{e.perm:04o} {e.uid:>5} {e.gid:>5} "
                        f"{e.size:>10} {e.path}{extra}")
        return "\n".join(rows)

    def extract(self, outdir):
        n_file = n_dir = n_link = n_dev = 0
        links = []
        for e in self.entries:
            rel = e.path.lstrip("/")
            if not rel or ".." in rel.split("/"):
                continue
            dest = os.path.join(outdir, rel)
            if e.kind == "dir":
                os.makedirs(dest, exist_ok=True)
                n_dir += 1
            elif e.kind == "file":
                os.makedirs(os.path.dirname(dest) or outdir, exist_ok=True)
                with open(dest, "wb") as fh:
                    fh.write(self.read(e))
                mode = e.perm & 0o777
                os.chmod(dest, mode if mode else 0o644)
                n_file += 1
            elif e.kind == "symlink":
                links.append((rel, e.target))
                n_link += 1
            else:
                n_dev += 1
        # Record symlinks and devices as metadata rather than creating them,
        # so the tree stays inspectable on a case-insensitive host FS.
        meta = os.path.join(outdir, "_IFS_META")
        os.makedirs(meta, exist_ok=True)
        with open(os.path.join(meta, "symlinks.txt"), "w") as fh:
            for rel, tgt in links:
                fh.write(f"{rel} -> {tgt}\n")
        with open(os.path.join(meta, "devices.txt"), "w") as fh:
            for e in self.entries:
                if e.kind == "device":
                    fh.write(f"{e.path} mode={e.mode:o} dev={e.dev} "
                             f"rdev={e.rdev}\n")
        with open(os.path.join(meta, "listing.txt"), "w") as fh:
            fh.write(self.listing() + "\n")
        with open(os.path.join(meta, "info.txt"), "w") as fh:
            fh.write(self.info() + "\n")
        return dict(files=n_file, dirs=n_dir, symlinks=n_link, devices=n_dev)


def main(argv):
    if len(argv) < 3:
        print(__doc__.strip())
        return 2
    cmd, path = argv[1], argv[2]
    img = IfsImage(open(path, "rb").read())
    if cmd == "info":
        print(img.info())
    elif cmd == "list":
        print(img.listing())
    elif cmd == "extract":
        if len(argv) < 4:
            print("extract needs <outdir>")
            return 2
        outdir = argv[3]
        os.makedirs(outdir, exist_ok=True)
        res = img.extract(outdir)
        print(img.info())
        print("extracted:", res)
    else:
        print("unknown command", cmd)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
