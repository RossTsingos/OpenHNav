#!/usr/bin/env python3
"""Stage a one-variable Bluetooth configuration experiment; host only.

Usage: python3 tools/build_v011_bench.py EXISTING_V010_OUT NEW_EMPTY_OUT
No vehicle I/O. The staged cards have disabled autorun and no approval marker.
"""
import hashlib
import shutil
import subprocess
import sys
from pathlib import Path

PIN = {
    'openhnav/run.sh': '810ad8a12acc40b87078e53fc662f6bf1340d33dabc7c099f4d056a3196d8b4e',
    'openhnav/payload/startUsrPssBss.sh': '20f43ac1aae2dafe456efdf5a1a0bc3dc880e54653e8be1cdcc7739041332d7a',
    'openhnav/payload/pss_v3.cfg': '05d748875cbc4aee6fcc337e82d52dda72247d586d3fd550f2d0cdf7586732ce',
    'openhnav/payload/cleanupUsrPssBss.sh': '95fdcec54f7f6932681d76c9f5bdcfd4b4c2abcff38f0d84f4bb5f7d300aaea1',
    'openhnav/bin/showScreen': '033174eb41f30a6197aac7fafcfbe22adcdeb0c637e9a43937ee90d20fd9bdd5',
}


def once(data, old, new):
    if data.count(old) != 1:
        raise ValueError('unexpected template: ' + repr(old))
    return data.replace(old, new, 1)


def ck(data):
    return ' '.join(subprocess.check_output(['cksum'], input=data).decode().split()[:2]).encode()


def build(src, dest):
    src, dest = Path(src), Path(dest)
    if dest.exists():
        raise ValueError('output must not exist')
    # Read and verify both input sets before creating the output.
    for mode in ('install', 'uninstall'):
        root = src / ('OpenHNav-BT-' + mode)
        for name, expected in PIN.items():
            if hashlib.sha256((root / name).read_bytes()).hexdigest() != expected:
                raise ValueError('template hash mismatch: ' + name)
    dest.mkdir(parents=True)
    for mode in ('install', 'uninstall'):
        root = src / ('OpenHNav-BT-' + mode)
        target = dest / ('OpenHNav-v0.11.1-' + mode + '-STAGED')
        payload = target / 'openhnav/payload'
        payload.mkdir(parents=True)
        # Copy only required assets, never backup logs or device databases.
        names = ['openhnav/bin/showScreen', 'openhnav/payload/cleanupUsrPssBss.sh']
        names += ['openhnav/payload/pss_v%d.cfg' % i for i in range(1, 6)]
        names += ['openhnav/screens/' + s + '.png' for s in ('install_running', 'install_done', 'uninstall_running', 'uninstall_done', 'failed')]
        for name in names:
            out = target / name
            out.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(root / name, out)
        shutil.copyfile(root / 'copie_scr.sh', target / 'copie_scr.sh.disabled')
        v3 = (payload / 'pss_v3.cfg').read_bytes()
        v6 = once(v3, b'BSS_AVRCP.MaxControllerConnections = 1\n', b'BSS_AVRCP.MaxControllerConnections = 2\n')
        assert b'Media1.ControllerAutoConnect = 0\n' in v6
        assert b',HFPGW,' in next(l for l in v6.splitlines() if l.startswith(b'Bluetooth.Services='))
        (payload / 'pss_v6.cfg').write_bytes(v6)
        hook = (root / 'openhnav/payload/startUsrPssBss.sh').read_bytes()
        oldhook = ck(hook)
        hook = once(hook, b'SEQ="5 2 1"', b'SEQ="6 2 1"')
        hook = hook.replace(b'OpenHNav-BT v0.10:', b'OpenHNav-BT v0.11.1:')
        hook = hook.replace(b'failures 0 -> v5', b'failures 0 -> v6')
        hook = hook.replace(b'#   v5 =', b'#   v6 = v3 + one additional AVRCP controller slot; bench only\n#   v5 =')
        (payload / 'startUsrPssBss.sh').write_bytes(hook)
        run = (root / 'openhnav/run.sh').read_bytes()
        run = once(run, b'VERSION=0.10.0', b'VERSION=0.11.1')
        run = once(run, b'PSS_V5="1361081605 19451"', b'PSS_V5="1361081605 19451"; PSS_V6="' + ck(v6) + b'"')
        run = once(run, b'HOOK_SUM="388587596 2618"', b'HOOK_SUM="' + ck(hook) + b'"')
        run = once(run, b'1836313794 2550"', b'1836313794 2550,' + oldhook + b'"')
        run = once(run, b'log "Mode    : $MODE"', b'log "Mode    : $MODE"\nif [ "$MODE" = install ] && [ ! -f "$SD/BENCH_TEST_APPROVED" ]; then\n    bad "staged bench experiment not approved; no configuration changed"; finish\nfi')
        run = once(run, b'put "$CARD/payload/pss_v5.cfg" $MYDIR/pss_v5.cfg 644 "$PSS_V5" &&', b'put "$CARD/payload/pss_v5.cfg" $MYDIR/pss_v5.cfg 644 "$PSS_V5" &&\n           put "$CARD/payload/pss_v6.cfg" $MYDIR/pss_v6.cfg 644 "$PSS_V6" &&')
        if run.count(b'$MYDIR/pss_v5.cfg') != 3:
            raise ValueError('unexpected v5 paths')
        run = run.replace(b'$MYDIR/pss_v5.cfg\n', b'$MYDIR/pss_v5.cfg $MYDIR/pss_v6.cfg\n')
        run = once(run, b'$MYDIR/pss_v5.cfg $MYDIR/pssbss.log', b'$MYDIR/pss_v5.cfg $MYDIR/pss_v6.cfg $MYDIR/pssbss.log')
        run = once(run, b'pss_v1..v3.cfg and $HOOK (v5 = audio only, no handsfree, first; then v2, v1, stock)', b'pss_v1..v6.cfg and $HOOK (v6 = v3 + extra AVRCP controller slot; then v2, v1, stock)')
        (target / 'openhnav/run.sh').write_bytes(run)
        (target / ('RESET_BT_HISTORY' if mode == 'install' else 'UNINSTALL')).touch()
        (target / 'README.txt').write_text('OpenHNav v0.11.1 STAGED BENCH EXPERIMENT\nDo not insert into the vehicle. Autorun disabled; approval marker absent.\nThis is an unvalidated configuration-only experiment, not a native binary fix.\nKeep the matching uninstall package. See the top-level TEST-PLAN.txt.\n')
        for p in (target / 'openhnav/run.sh', payload / 'startUsrPssBss.sh', payload / 'cleanupUsrPssBss.sh'):
            p.chmod(0o755)
            subprocess.run(['bash', '-n', str(p)], check=True)
        assert not (target / 'copie_scr.sh').exists()
        assert not (target / 'BENCH_TEST_APPROVED').exists()
        assert ck(v6) in run and ck(hook) in run
        print(mode, 'v6 cksum:', ck(v6).decode(), 'hook:', ck(hook).decode())
    (dest / 'TEST-PLAN.txt').write_text('''OpenHNav v0.11.1 — staged bench experiment

NOT validated for vehicle deployment. No autorun file or approval marker shipped.
Goal: isolate the AVRCP resource-limit hypothesis. v6 = v3 with MaxControllerConnections 2 instead of 1. HFPGW remains enabled and ControllerAutoConnect remains 0. This is NOT a fix for history corruption.

Before activation: verify working factory pairing on an isolated 9308 K0257_5 bench head unit, a known-good recovery path and regulated power. Review matching uninstall package and run the full ksh test suite (not executed here). Confirm source and all checksums. The older uninstall card does not recognise the new hook.

Bench test: establish factory baseline, then compare v3 and v6 with same phone, trace conditions, pairing and reconnect sequence. Measure A2DP responses, AVRCP results, invalid history calls and actual audible output. Stop on pairing failure, crash, history loop or unavailable controls. Restore factory state and verify pairing and original functions. A running process alone is not success.

No new firmware executable, flash image or security bypass. The inherited installation script still edits the HMI startup shell script and persistent configuration; its cleanup and watchdog limitations remain. Do not deploy until those are resolved and bench-tested.

All raw capture logs and pairing data must remain local. Never publish the output with device data.
''')
    return dest


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    build(*sys.argv[1:])
