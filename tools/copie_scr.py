#!/usr/bin/env python3
"""copie_scr.sh codec for the MMI 3G proc_scriptlauncher (symmetric XOR keystream).

Clean reimplementation for OpenHNav. Verified (see docs/13):
  * decodes 50bvd/mmi3g-green-menu-activator sdcard/copie_scr.sh byte-for-byte
    to their published docs/copie_scr.sh.dec;
  * the seed 0x001be3ac is checked for in our own ifs-root/bin/proc_scriptlauncher.

Usage: copie_scr.py {encode|decode} IN OUT      (both directions are the same op)
       copie_scr.py selftest ENCODED DECODED
"""
import sys

SEED = 0x001BE3AC
M = 0xFFFFFFFF


def _step(s):
    r1 = ((s >> 1) | (s << 31)) & M
    r3 = (((r1 >> 16) & 0xFF) + r1) & M
    return (r3 - ((((r3 >> 8) & 0xFF) << 16) & M)) & M


def keystream(n):
    s = _step(SEED)            # first PRNG output is discarded
    for _ in range(n):
        yield s & 0xFF         # output is the pre-step state
        s = _step(s)


def xcode(data: bytes) -> bytes:
    return bytes(b ^ k for b, k in zip(data, keystream(len(data))))


def main(argv):
    if len(argv) == 4 and argv[1] in ("encode", "decode"):
        data = open(argv[2], "rb").read()
        out = xcode(data)
        if argv[1] == "encode" and b"\r\n" in data:
            sys.exit("refusing: input contains CRLF; MMI ksh needs LF-only")
        open(argv[3], "wb").write(out)
        print(f"{argv[1]}d {len(data)} bytes -> {argv[3]}")
    elif len(argv) == 4 and argv[1] == "selftest":
        enc, dec = open(argv[2], "rb").read(), open(argv[3], "rb").read()
        ok = xcode(enc) == dec and xcode(dec) == enc
        print("selftest", "PASS" if ok else "FAIL", f"({len(enc)} bytes)")
        sys.exit(0 if ok else 1)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv)
