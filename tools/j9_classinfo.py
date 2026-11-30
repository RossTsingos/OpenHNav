#!/usr/bin/env python3
"""List the strings (method names, signatures, constants) referenced by one
class in an IBM J9 ROM image (rom.classes from lsd.jxe). Read-only.

J9 ROM classes refer to UTF8 records (u16 length + bytes) through
self-relative pointers (SRPs): value at address p points to p + value.
The class header holds romSize at +0 and the className SRP at +8.

usage: j9_classinfo.py ROM_CLASSES CLASS/NAME [CLASS/NAME ...]
"""
import re, struct, sys

def utf8_at(d, t):
    if t < 0 or t + 2 > len(d): return None
    n, = struct.unpack_from('<H', d, t)
    if n == 0 or n > 300 or t + 2 + n > len(d): return None
    s = d[t+2:t+2+n]
    if all(32 <= c < 127 for c in s): return s.decode()
    return None

def main(path, names):
    d = open(path, 'rb').read()
    for name in names:
        nb = name.encode(); rec = struct.pack('<H', len(nb)) + nb
        targets = [m.start() for m in re.finditer(re.escape(rec), d)]
        found = False
        for tgt in targets:
            for p in range(0, len(d) - 4, 4):           # SRPs are 4-byte aligned
                v, = struct.unpack_from('<i', d, p)
                if p + v != tgt: continue
                start = p - 8
                rom_size, = struct.unpack_from('<I', d, start)
                if not (32 <= rom_size <= 200000): continue
                sup = utf8_at(d, start + 12 + struct.unpack_from('<i', d, start + 12)[0])
                print(f"== {name}  romClass@{start} size={rom_size} super={sup}")
                seen = []
                for q in range(start + 16, start + rom_size, 4):
                    v2, = struct.unpack_from('<i', d, q)
                    s = utf8_at(d, q + v2)
                    if s and (not seen or seen[-1] != s): seen.append(s)
                print("   " + " | ".join(seen))
                found = True
        if not found: print(f"== {name}: no ROM class found")

if __name__ == '__main__':
    if len(sys.argv) < 3: sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2:])
