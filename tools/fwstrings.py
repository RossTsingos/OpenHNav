#!/usr/bin/env python3
"""
fwstrings.py -- extract and grep printable strings from firmware binaries.

Self-contained (no binutils dependency) so it behaves identically on any
host. Supports ASCII and UTF-16LE extraction, and a regex filter mode for
symbol hunting across a whole extracted tree.

Usage:
  fwstrings.py dump  <file> [minlen]
  fwstrings.py grep  <pattern> <path...>        # path may be a directory
  fwstrings.py count <pattern> <path...>        # per-file hit counts
"""

import os
import re
import sys

PRINTABLE = bytes(range(0x20, 0x7F)) + b"\t"
_TBL = bytearray(256)
for b in PRINTABLE:
    _TBL[b] = 1


def ascii_strings(data, minlen=4):
    out = []
    start = None
    for i, b in enumerate(data):
        if _TBL[b]:
            if start is None:
                start = i
        else:
            if start is not None and i - start >= minlen:
                out.append((start, data[start:i].decode("ascii")))
            start = None
    if start is not None and len(data) - start >= minlen:
        out.append((start, data[start:].decode("ascii")))
    return out


def utf16le_strings(data, minlen=4):
    out = []
    i = 0
    n = len(data)
    while i + 1 < n:
        if _TBL[data[i]] and data[i + 1] == 0:
            j = i
            chars = []
            while j + 1 < n and _TBL[data[j]] and data[j + 1] == 0:
                chars.append(chr(data[j]))
                j += 2
            if len(chars) >= minlen:
                out.append((i, "".join(chars)))
            i = j
        else:
            i += 1
    return out


def walk(paths):
    for p in paths:
        if os.path.isdir(p):
            for root, dirs, files in os.walk(p):
                dirs[:] = [d for d in dirs if d != "_IFS_META"]
                for f in sorted(files):
                    yield os.path.join(root, f)
        elif os.path.isfile(p):
            yield p


def main(argv):
    if len(argv) < 3:
        print(__doc__.strip())
        return 2
    cmd = argv[1]

    if cmd == "dump":
        minlen = int(argv[3]) if len(argv) > 3 else 4
        data = open(argv[2], "rb").read()
        for off, s in ascii_strings(data, minlen):
            print(f"{off:>10} {s}")
        return 0

    if cmd in ("grep", "count"):
        rx = re.compile(argv[2], re.I)
        for path in walk(argv[3:]):
            try:
                data = open(path, "rb").read()
            except OSError:
                continue
            hits = []
            for off, s in ascii_strings(data, 4):
                if rx.search(s):
                    hits.append((off, s))
            for off, s in utf16le_strings(data, 4):
                if rx.search(s):
                    hits.append((off, "[u16] " + s))
            if not hits:
                continue
            if cmd == "count":
                print(f"{len(hits):>6}  {path}")
            else:
                print(f"\n===== {path} ({len(hits)} hits) =====")
                for off, s in hits:
                    print(f"  {off:>9} {s}")
        return 0

    print("unknown command", cmd)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
