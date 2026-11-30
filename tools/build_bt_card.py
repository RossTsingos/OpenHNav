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

VERSION = "0.10.0"
# cksums of hooks shipped by earlier versions (v0.1.0-v0.2.1); install replaces them
OLD_HOOK_SUMS = "3816835018 968,939166359 1629,3207053502 1619,2418377501 1790,2635454293 1879,2078068311 2478,1836313794 2550"   # v0.1-0.2.1, v0.3.0, v0.4.0, v0.5.0, v0.6.x, v0.7.0, v0.8.x-0.9.0
SHOWSCREEN_SHA256 = "033174eb41f30a6197aac7fafcfbe22adcdeb0c637e9a43937ee90d20fd9bdd5"
DEFAULT_SS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "analysis", "repos", "mmi3g-toolkit-upstream", "core", "bin", "showScreen")
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "cards", "bt-audio")
PSS_SHA256 = "1905fe90d01f80572b2e667f9d27ac1fde91f411f406a265cbdb2a5c014d24fa"
OLD = b"Bluetooth.Services=RFCOMM,BTHS,FBUS_RFCOMM,FBUS_L2CAP,HFPGW,IrMC,SDAP,SIMAP,SPPCRD,SPPCRD_TERM,HSP\n"
DEV = b"#Bluetooth.Services=RFCOMM,BTHS,FBUS_RFCOMM,FBUS_L2CAP,HFPGW,IrMC,OPP,SDAP,SIMAP,SPPCRD,SPPDUN,A2DP_SINK,A2DP_SOURCE,AVRCP_TARGET,AVRCP_CONTROLLER,A2DP,AVRCP,HSP\n"
AUDIO6 = b",A2DP_SINK,A2DP_SOURCE,AVRCP_TARGET,AVRCP_CONTROLLER,A2DP,AVRCP"
# factory copy-paste bug: the MediaRm1 block sets MediaRm2.Type / .StreamingDevice
# libscp_core.so: LogMode:[LogToFile, LogToCom, LogToBoth]; production uses 1 with a
# file name, so 1 = LogToFile (2 = serial console: v0.6.0 wrote nothing to /fs/tmpfs).
# Files are named "%s_%d" (pss_trace_00.log ... on the car). 5 x 1 MB on the
# 23 MB RAM disk: v0.6.1's 5 x 100 KB held only ~16 s of trace.
TRACE = [(b"MonitorService.LogMode = 1\n", b"MonitorService.LogMode = 1\nMonitorService.ReceiveEnable = 1\n"),
         (b"MonitorService.LogFileSize = -1\n", b"MonitorService.LogFileSize = 1000000\nMonitorService.LogFileCount = 5\n"),
         (b"MonitorService.LogFileName = /hbsystem/multicore/temic/0\n", b"MonitorService.LogFileName = /fs/tmpfs/pss_trace\n"),
         (b"MonitorService.MonitoringEnable = 0\n", b"MonitorService.MonitoringEnable = 1\n")]
# AVRCP fix (car trace 2026-11-30, v0.7.0): the iPhone opens AVRCP itself; with
# ControllerAutoConnect = 0 the stack rejects it, the reject fails ("error when
# parsing localChannelRole"), the half-open channel holds the only controller
# slot, and the HMI's own AVRCP connect then gets NO_RESOURCES and drops A2DP.
AVRCP_FIX = [(b"Media1.ControllerAutoConnect = 0\n", b"Media1.ControllerAutoConnect = 1\n"),
             (b"BSS_AVRCP.MaxControllerConnections = 1\n", b"BSS_AVRCP.MaxControllerConnections = 2\n")]
RM_FIX = [(b"MediaRm2.Type = MEDIA_TYPE_BT_PLAYER\n", b"MediaRm1.Type = MEDIA_TYPE_BT_PLAYER\n"),
          (b"MediaRm2.StreamingDevice = 0\n", b"MediaRm1.StreamingDevice = 0\n")]


def sub1(data, old, new):
    """replace a whole line that must occur exactly once"""
    n = data.count(b"\n" + old)
    if n != 1:
        sys.exit(f"expected one line {old!r}, found {n}")
    return data.replace(b"\n" + old, b"\n" + new, 1)


def variants(pss):
    dev_on = sub1(sub1(pss, OLD, b"#" + OLD), DEV, DEV[1:])           # Harman's line 320, 322 off
    v1 = dev_on
    v2 = dev_on
    for a, b_ in RM_FIX:
        v2 = sub1(v2, a, b_)
    v3 = sub1(pss, OLD, OLD[:-1] + AUDIO6 + b"\n")
    for a, b_ in RM_FIX:
        v3 = sub1(v3, a, b_)
    # v3 = car-proven v2 + monitor file trace (LogToFile, as production, but
    # enabled and written to the RAM disk /fs/tmpfs). Diagnostic only.
    v3 = v2
    for a, b_ in TRACE:
        v3 = sub1(v3, a, b_)
    v4 = v3                   # v4 = traced v3 + AVRCP fix
    for a, b_ in AVRCP_FIX:
        v4 = sub1(v4, a, b_)
    # v5 = v4 without the handsfree profile (HFPGW): audio only, at the user's
    # request - telephony is not needed, and HFP competes with the audio player.
    dev_line = DEV[1:]
    v5 = sub1(v4, dev_line, dev_line.replace(b",HFPGW,", b","))
    return [v1, v2, v3, v4, v5]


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
    vs = variants(pss)

    hook = open(os.path.join(SRC, "startUsrPssBss.sh"), "rb").read()
    clean = open(os.path.join(SRC, "cleanupUsrPssBss.sh"), "rb").read()
    launcher = open(os.path.join(SRC, "launcher.sh"), "rb").read()
    run = open(os.path.join(SRC, "run.sh"), "rb").read()
    for n, d in [("cleanup", clean), ("hook", hook), ("launcher", launcher), ("run.sh", run)]:
        check_lf(n, d)

    vals = {b"@@PSS_FACTORY@@": posix_cksum(pss), b"@@PSS_V1@@": posix_cksum(vs[0]), b"@@PSS_V2@@": posix_cksum(vs[1]), b"@@PSS_V3@@": posix_cksum(vs[2]), b"@@PSS_V4@@": posix_cksum(vs[3]), b"@@PSS_V5@@": posix_cksum(vs[4]),
            b"@@HOOK_SUM@@": posix_cksum(hook), b"@@CLEAN_SUM@@": posix_cksum(clean), b"@@OLD_HOOK_SUMS@@": OLD_HOOK_SUMS, b"@@VERSION@@": VERSION}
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
        for i, v in enumerate(vs, 1):
            open(os.path.join(root, "openhnav", "payload", f"pss_v{i}.cfg"), "wb").write(v)
        open(os.path.join(root, "openhnav", "payload", "startUsrPssBss.sh"), "wb").write(hook)
        open(os.path.join(root, "openhnav", "payload", "cleanupUsrPssBss.sh"), "wb").write(clean)
        shutil.copy(os.path.join(SRC, "README.txt"), os.path.join(root, "README.txt"))
        os.makedirs(os.path.join(root, "openhnav", "bin"))
        open(os.path.join(root, "openhnav", "bin", "showScreen"), "wb").write(ss)
        shutil.copytree(scr, os.path.join(root, "openhnav", "screens"))
        # v0.8.1: ship the one-shot device-list reset again. The firmware
        # corrupts A2DP history records in-session (an address terminator
        # overwritten: '...C5tA2DP_SOURCE'), so this tests the AVRCP fix in a
        # clean first session after a reset.
        if not variant.endswith("uninstall"):
            open(os.path.join(root, "RESET_BT_HISTORY"), "wb").close()
        if variant.endswith("uninstall"):
            open(os.path.join(root, "UNINSTALL"), "wb").close()
        for p in ("copie_scr.sh", "openhnav/run.sh", "openhnav/payload/startUsrPssBss.sh", "openhnav/payload/cleanupUsrPssBss.sh"):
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
