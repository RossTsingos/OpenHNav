#!/usr/bin/env python3
"""Build the OpenHNav Bluetooth-audio SD cards (install + uninstall).

usage: build_bt_card.py FACTORY_PSS_CFG OUTDIR [SHOWSCREEN]

SHOWSCREEN defaults to the MMI3G-Toolkit copy (core/bin/showScreen); it must
match SHOWSCREEN_SHA256, the binary already run on the target car.

FACTORY_PSS_CFG is sss/general/0/default/pss.cfg from the 8R0 906 961 DF
package; it is checked by SHA-256 before anything is built.
"""
import hashlib
import os
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from copie_scr import xcode  # noqa: E402

VERSION = "0.3.0"
# cksums of hooks shipped by earlier versions (v0.1.0-v0.2.1); install replaces them
OLD_HOOK_SUMS = "3816835018 968"
SHOWSCREEN_SHA256 = "033174eb41f30a6197aac7fafcfbe22adcdeb0c637e9a43937ee90d20fd9bdd5"
DEFAULT_SS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "analysis", "repos", "mmi3g-toolkit-upstream", "core", "bin", "showScreen")
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "cards", "bt-audio")
PSS_SHA256 = "1905fe90d01f80572b2e667f9d27ac1fde91f411f406a265cbdb2a5c014d24fa"
OLD = b"Bluetooth.Services=RFCOMM,BTHS,FBUS_RFCOMM,FBUS_L2CAP,HFPGW,IrMC,SDAP,SIMAP,SPPCRD,SPPCRD_TERM,HSP\n"
NEW = OLD[:-1] + b",A2DP_SINK,AVRCP_CONTROLLER\n"


def posix_cksum(data: bytes) -> str:
    """POSIX cksum (CRC-32/CKSUM over data then length); returns 'crc size'."""
    crc = 0
    def upd(b):
        nonlocal crc
        crc ^= b << 24
        for _ in range(8):
            crc = ((crc << 1) ^ 0x04C11DB7) if crc & 0x80000000 else (crc << 1)
            crc &= 0xFFFFFFFF
    for b in data:
        upd(b)
    n = len(data)
    while n:
        upd(n & 0xFF)
        n >>= 8
    return f"{(~crc) & 0xFFFFFFFF} {len(data)}"


def check_lf(name, data):
    if b"\r" in data:
        sys.exit(f"{name}: contains CR; the MMI ksh needs LF-only")


def main(pss_path, out, ss_path=DEFAULT_SS):
    ss = open(ss_path, "rb").read()
    if hashlib.sha256(ss).hexdigest() != SHOWSCREEN_SHA256:
        sys.exit("showScreen SHA-256 mismatch: not the binary already run on the car")
    scr = os.path.join(out, ".screens")
    subprocess.run(["python3", os.path.join(HERE, "make_screens.py"), scr], check=True, cwd="/tmp",
                   stdout=subprocess.DEVNULL)
    pss = open(pss_path, "rb").read()
    if hashlib.sha256(pss).hexdigest() != PSS_SHA256:
        sys.exit("factory pss.cfg SHA-256 mismatch: wrong file")
    lines = pss.split(b"\n")
    hits = [i for i, l in enumerate(lines) if l + b"\n" == OLD]
    if len(hits) != 1:
        sys.exit(f"expected exactly one active Bluetooth.Services line, found {len(hits)}")
    patched = pss.replace(b"\n" + OLD, b"\n" + NEW, 1)
    assert len(patched) == len(pss) + len(NEW) - len(OLD)

    hook = open(os.path.join(SRC, "startUsrPssBss.sh"), "rb").read()
    launcher = open(os.path.join(SRC, "launcher.sh"), "rb").read()
    run = open(os.path.join(SRC, "run.sh"), "rb").read()
    for n, d in [("hook", hook), ("launcher", launcher), ("run.sh", run)]:
        check_lf(n, d)

    vals = {b"@@PSS_FACTORY@@": posix_cksum(pss), b"@@PSS_PATCHED@@": posix_cksum(patched),
            b"@@HOOK_SUM@@": posix_cksum(hook), b"@@OLD_HOOK_SUMS@@": OLD_HOOK_SUMS, b"@@VERSION@@": VERSION}
    # cross-check our cksum against the host's POSIX cksum
    host = subprocess.run(["cksum", pss_path], capture_output=True, text=True).stdout.split()
    if " ".join(host[:2]) != vals[b"@@PSS_FACTORY@@"]:
        sys.exit(f"cksum self-check failed: {host[:2]} vs {vals[b'@@PSS_FACTORY@@']}")
    for k, v in vals.items():
        run = run.replace(k, v.encode() if isinstance(v, str) else v)
    if b"@@" in run:
        sys.exit("unfilled placeholder in run.sh")

    for variant in ("OpenHNav-BT-install", "OpenHNav-BT-uninstall"):
        root = os.path.join(out, variant)
        if os.path.exists(root):
            shutil.rmtree(root)
        os.makedirs(os.path.join(root, "openhnav", "payload"))
        open(os.path.join(root, "copie_scr.sh"), "wb").write(xcode(launcher))
        open(os.path.join(root, "openhnav", "run.sh"), "wb").write(run)
        open(os.path.join(root, "openhnav", "payload", "pss.cfg"), "wb").write(patched)
        open(os.path.join(root, "openhnav", "payload", "startUsrPssBss.sh"), "wb").write(hook)
        shutil.copy(os.path.join(SRC, "README.txt"), os.path.join(root, "README.txt"))
        os.makedirs(os.path.join(root, "openhnav", "bin"))
        open(os.path.join(root, "openhnav", "bin", "showScreen"), "wb").write(ss)
        shutil.copytree(scr, os.path.join(root, "openhnav", "screens"))
        if variant.endswith("uninstall"):
            open(os.path.join(root, "UNINSTALL"), "wb").close()
        for p in ("copie_scr.sh", "openhnav/run.sh", "openhnav/payload/startUsrPssBss.sh"):
            os.chmod(os.path.join(root, p), 0o755)
        assert xcode(open(os.path.join(root, "copie_scr.sh"), "rb").read()) == launcher
        print(f"built {root}")
    shutil.rmtree(scr)
    for k, v in vals.items():
        print(f"  {k.decode().strip('@')}: {v}")


if __name__ == "__main__":
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    main(*sys.argv[1:])
