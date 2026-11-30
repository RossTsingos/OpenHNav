#!/bin/ksh
# Simulated-unit test for the OpenHNav BT card. usage: test_bt_card.sh OUTDIR FACTORY_PSS FACTORY_LSD
OUT=$1; PSS=$2; LSDF=$3; SH=${SH:-/bin/ksh}
T=$(mktemp -d /tmp/ohn.XXXX); pass=0; fail=0
export LC_ALL=C
# QNX-strict tools, as seen on the car 2026-11-30: grep rejects an empty
# pattern; mkdir -p failed on the SD card.
mkdir $T/qnx
printf '#!/bin/sh\nfor a in "$@"; do [ -z "$a" ] && { echo "grep: must specify a pattern" >&2; exit 2; }; done\nexec /usr/bin/grep "$@"\n' > $T/qnx/grep
printf '#!/bin/sh\nfor a in "$@"; do [ "$a" = -p ] && { echo "mkdir: -p not used on the car" >&2; exit 1; }; done\nexec /bin/mkdir "$@"\n' > $T/qnx/mkdir
chmod +x $T/qnx/grep $T/qnx/mkdir
# Only the commands that exist in the DF firmware (checked against ifs-root):
# the card runs with PATH=$T/qnx and nothing else, so a missing tool (tr,
# tail, sed, head, wc ...) fails the tests instead of failing on the car.
for c in cksum cp chmod mv rm cat ls date mount df sleep kill; do
    for d in /bin /usr/bin /usr/sbin /sbin; do [ -x $d/$c ] && { ln -s $d/$c $T/qnx/$c; break; }; done
    [ -x $T/qnx/$c ] || { echo "test setup: no $c"; exit 1; }
done
printf '#!/bin/sh\necho "pid tid name"\n[ -n "$FAKE_PSS" ] && echo "1 1 usr/bin/PSSBSSProcess"\nexit 0\n' > $T/qnx/pidin
printf '#!/bin/sh\necho "fake slog: PSSBSSProcess crashed"\n' > $T/qnx/sloginfo
chmod +x $T/qnx/pidin $T/qnx/sloginfo
QPATH=$T/qnx
printf '#!/bin/sh\nn=${1##*/}; echo ${n%%.png} >> %s/screens.log; sleep 5\n' $T > $T/ss; chmod +x $T/ss
seq() { tr '\n' ' ' < $T/screens.log 2>/dev/null | sed 's/ $//'; }
cp "$PSS" $T/pss.factory; PSS=$T/pss.factory; cp "$LSDF" $T/lsd.factory; LSDF=$T/lsd.factory
ok() { if eval "$2"; then echo "  PASS $1"; pass=$((pass+1)); else echo "  FAIL $1"; fail=$((fail+1)); fi; }
mkroot() {   # $1 = root
  rm -rf $1; mkdir -p $1/etc $1/mnt/sss/general $1/mnt/efs-system/lsd $1/HBpersistence $1/dev/shmem $1/mnt/efs-persist
  : > $1/etc/pci-3g_9308.cfg; cp "$PSS" $1/mnt/sss/general/pss.cfg; cp "$LSDF" $1/mnt/efs-system/lsd/lsd.sh
  chmod 755 $1/mnt/efs-system/lsd/lsd.sh; echo HNav_TEST > $1/dev/shmem/sw_trainname.txt
}
card() {     # $1 variant, $2 root
  rm -rf $T/sd $T/screens.log; cp -R $OUT/$1 $T/sd
  [ -n "$CARD_ADD" ] && : > $T/sd/$CARD_ADD
  PATH=$QPATH OPENHNAV_TEST_SS=$T/ss OPENHNAV_TEST_ROOT=$2 $SH $T/sd/openhnav/run.sh $T/sd > $T/out.txt 2>&1; echo $? > $T/rc
}
R=$T/root; L=$R/mnt/efs-system/lsd/lsd.sh

echo "1. install on factory unit"; mkroot $R; card OpenHNav-BT-install $R
ok "exit 0"                 '[ "$(cat $T/rc)" = 0 ]'
ok "RESULT OK"              'grep -q "RESULT: OK" $T/sd/openhnav/log.txt'
ok "hook installed"         'cmp -s $R/HBpersistence/startUsrPssBss.sh $OUT/OpenHNav-BT-install/openhnav/payload/startUsrPssBss.sh'
ok "5 variants installed"   'for v in 1 2 3 4 5; do cmp -s $OUT/OpenHNav-BT-install/openhnav/payload/pss_v$v.cfg $R/HBpersistence/OpenHNav/pss_v$v.cfg || exit 1; done'
ok "v1 = Harman dev line 320 on, 322 off" '[ "$(diff $PSS $R/HBpersistence/OpenHNav/pss_v1.cfg | grep -c "^[<>]")" = 4 ] && grep -q "^Bluetooth.Services=.*A2DP_SINK,A2DP_SOURCE,AVRCP_TARGET,AVRCP_CONTROLLER,A2DP,AVRCP,HSP$" $R/HBpersistence/OpenHNav/pss_v1.cfg'
ok "v5 = v4 without HFPGW" '[ "$(diff $R/HBpersistence/OpenHNav/pss_v4.cfg $R/HBpersistence/OpenHNav/pss_v5.cfg | grep -c "^[<>]")" = 2 ] && grep "^Bluetooth.Services=" $R/HBpersistence/OpenHNav/pss_v5.cfg | grep -q A2DP_SINK && ! grep "^Bluetooth.Services=" $R/HBpersistence/OpenHNav/pss_v5.cfg | grep -q HFPGW'
ok "v4 = v3 + AVRCP fix (2 lines)" '[ "$(diff $R/HBpersistence/OpenHNav/pss_v3.cfg $R/HBpersistence/OpenHNav/pss_v4.cfg | grep -c "^[<>]")" = 4 ] && grep -q "^Media1.ControllerAutoConnect = 1$" $R/HBpersistence/OpenHNav/pss_v4.cfg && grep -q "^BSS_AVRCP.MaxControllerConnections = 2$" $R/HBpersistence/OpenHNav/pss_v4.cfg && grep -q "^Media2.ControllerAutoConnect = 0$" $R/HBpersistence/OpenHNav/pss_v4.cfg'
ok "RESET file shipped"     '[ -f $OUT/OpenHNav-BT-install/RESET_BT_HISTORY ] && [ ! -f $OUT/OpenHNav-BT-uninstall/RESET_BT_HISTORY ]'
ok "v3 = v2 + file trace to RAM" '[ "$(diff $R/HBpersistence/OpenHNav/pss_v2.cfg $R/HBpersistence/OpenHNav/pss_v3.cfg | grep -c "^[<>]")" = 8 ] && grep -q "^MonitorService.LogFileName = /fs/tmpfs/pss_trace$" $R/HBpersistence/OpenHNav/pss_v3.cfg && grep -q "^MonitorService.MonitoringEnable = 1$" $R/HBpersistence/OpenHNav/pss_v3.cfg && grep -q "^MonitorService.LogMode = 1$" $R/HBpersistence/OpenHNav/pss_v3.cfg && ! grep -q "^MonitorService.LogMode = 2" $R/HBpersistence/OpenHNav/pss_v3.cfg'
ok "v2 = v1 + MediaRm1 fix" '[ "$(diff $R/HBpersistence/OpenHNav/pss_v1.cfg $R/HBpersistence/OpenHNav/pss_v2.cfg | grep -c "^[<>]")" = 4 ] && grep -q "^MediaRm1.Type = MEDIA_TYPE_BT_PLAYER$" $R/HBpersistence/OpenHNav/pss_v2.cfg'
ok "factory pss.cfg untouched" 'cmp -s $PSS $R/mnt/sss/general/pss.cfg'
ok "lsd.sh +1 line, before j9" '[ "$(diff $LSDF $L | grep -c "^>")" = 1 ] && grep -B1 "^j9 " $L | head -1 | grep -q OpenHNav-BT'
ok "lsd.sh mode kept 755"   '[ "$(stat -f %Lp $L)" = 755 ]'
ok "lsd.sh parses"          '/bin/ksh -n $L'
ok "flag set"               '[ -f $R/HBpersistence/OpenHNav/bt_media_on ]'
ok "orig lsd backup"        'cmp -s $LSDF $R/HBpersistence/OpenHNav/lsd.sh.orig'
ok "snapshot on card"       'ls $T/sd/openhnav/backup/*/pss.cfg.live $T/sd/openhnav/backup/*/df.txt >/dev/null'
ok "line counts logged"     'grep -q "lines=88 ours=0" $T/sd/openhnav/log.txt'
ok "screens: running, done" '[ "$(seq)" = "install_running install_done" ]'
cp $L $T/lsd.installed

echo "2. run install again (idempotent)"; card OpenHNav-BT-install $R
ok "RESULT OK again"        'grep -c "RESULT: OK" $T/sd/openhnav/log.txt | grep -q 1'
ok "lsd.sh unchanged"       'cmp -s $L $T/lsd.installed'

echo "3. edited lsd.sh really passes the -D only when the flag exists"
mkdir -p $T/bin; printf '#!/bin/sh\necho "$@" > %s/j9args\n' $T > $T/bin/j9; chmod +x $T/bin/j9
# the flag path is absolute (/HBpersistence/...), so test a copy pointing at the fake root
sed "s#/HBpersistence/OpenHNav/bt_media_on#$R/HBpersistence/OpenHNav/bt_media_on#" $L > $T/lsd.run
PATH=$T/bin:$PATH TIMELOGGER=: $SH $T/lsd.run >/dev/null 2>&1
ok "-Dmedia.config.bt=installed passed to j9" 'grep -q -- "-Dmedia.config.bt=installed" $T/j9args'
ok "-jxe still last arg"    'grep -q -- "-jxe:/lsd/lsd.jxe$" $T/j9args'
rm $R/HBpersistence/OpenHNav/bt_media_on; PATH=$T/bin:$PATH $SH $T/lsd.run >/dev/null 2>&1
ok "no -D without flag"     '! grep -q -- "media.config.bt" $T/j9args'
: > $R/HBpersistence/OpenHNav/bt_media_on

echo "4. hook: whole-run watchdog, failure count, safe mode"
cat > $T/bin/PSSBSSProcess <<'X'
#!/bin/sh
echo "$@" >> "$PSSLOG"; sleep ${PSSLIFE:-30}; exit 1
X
chmod +x $T/bin/PSSBSSProcess
H=$R/HBpersistence/OpenHNav
mkhook() { sed -e "s#/usr/bin/PSSBSSProcess#$T/bin/PSSBSSProcess#g" -e "s#D=/HBpersistence/OpenHNav#D=$H#" -e "s#^P=/HBpersistence#P=$R/HBpersistence#" \
    -e "s#sleep 5#sleep 1#" $R/HBpersistence/startUsrPssBss.sh > $T/hook; }
mkhook; rm -f $H/fails $H/pssbss.log
run_hook() { PATH=$QPATH:$T/bin PSSLOG=$1 PSSLIFE=$2 $SH $T/hook; }
# boot 1: v5 (audio only) crashes after 3 s -> stock now, count 1
run_hook $T/pss1 3; sleep 6
ok "boot 1 runs v5"            'head -1 $T/pss1 | grep -q "OpenHNav/pss_v5.cfg"'
ok "stock after v5 crash"      'sed -n 2p $T/pss1 | grep -q "/mnt/sss/general/pss.cfg"'
ok "failure counted (1)"       '[ "$(cat $H/fails)" = 1 ]'
pkill -f "$T/bin/PSSBSSProcess" 2>/dev/null; sleep 2
# boot 2: car-proven v2 (untraced), boot 3: car-proven v1
run_hook $T/pss2 1; sleep 4
ok "boot 2 runs proven v2"     'head -1 $T/pss2 | grep -q "OpenHNav/pss_v2.cfg" && [ "$(cat $H/fails)" = 2 ]'
pkill -f "$T/bin/PSSBSSProcess" 2>/dev/null; sleep 2
run_hook $T/pss3 1; sleep 4
ok "boot 3 runs proven v1"     'head -1 $T/pss3 | grep -q "OpenHNav/pss_v1.cfg" && [ "$(cat $H/fails)" = 3 ]'
pkill -f "$T/bin/PSSBSSProcess" 2>/dev/null; sleep 2
# boot 4: all failed -> stock only, nothing else started
run_hook $T/pss4 30; sleep 2
ok "boot 4: stock only"        '[ "$(cat $T/pss4)" = "-f /mnt/sss/general/pss.cfg" ]'
ok "stock start logged"        'grep -q "start: stock pss.cfg (failures: 3 of 3" $H/pssbss.log'
pkill -f "$T/bin/PSSBSSProcess" 2>/dev/null; sleep 1
# v2 stays in use while it keeps running (count 1 = v5 failed once)
echo 1 > $H/fails; run_hook $T/pss6 30; sleep 3
ok "v2 kept while healthy"     'head -1 $T/pss6 | grep -q pss_v2.cfg && [ "$(cat $H/fails)" = 1 ]'
pkill -f "$T/bin/PSSBSSProcess" 2>/dev/null; sleep 2
# one-shot device-list reset, before the stack starts
echo ddb > $R/HBpersistence/bss.ddb; echo bak > $R/HBpersistence/bss.bak; : > $H/reset_bt_history; rm -f $H/fails
run_hook $T/pss7 30; sleep 2
ok "device list moved aside"   '[ ! -f $R/HBpersistence/bss.ddb ] && [ ! -f $R/HBpersistence/bss.bak ] && [ "$(cat $H/bss_removed/bss.ddb.*)" = ddb ] && [ "$(cat $H/bss_removed/bss.bak.*)" = bak ]'
ok "reset is one-shot, logged" '[ ! -f $H/reset_bt_history ] && grep -q "Bluetooth device list cleared" $H/pssbss.log'
ok "stack still started"       'head -1 $T/pss7 | grep -q pss_v5.cfg'
pkill -f "$T/bin/PSSBSSProcess" 2>/dev/null; sleep 2
echo new > $R/HBpersistence/bss.ddb; run_hook $T/pss8 30; sleep 2
ok "no reset without request"  '[ "$(cat $R/HBpersistence/bss.ddb)" = new ]'
pkill -f "$T/bin/PSSBSSProcess" 2>/dev/null; sleep 2
rm -f $R/HBpersistence/bss.ddb; rm -rf $H/bss_removed
# a healthy variant is left alone
rm -f $H/fails; run_hook $T/pss5 30; sleep 3
ok "healthy v5 left running"   'head -1 $T/pss5 | grep -q pss_v5.cfg && [ "$(grep -c . $T/pss5)" -eq 1 ] && [ ! -f $H/fails ]'
pkill -f "$T/bin/PSSBSSProcess" 2>/dev/null; sleep 2
echo 3 > $H/fails
echo "   (diagnostics) run the card now: failure count must be collected, then cleared"
mkdir -p $R/fs/tmpfs; echo "trace data" > $R/fs/tmpfs/pss_trace_0; echo more > $R/fs/tmpfs/pss_trace_1
printf "DDB v4.0\0\0\0\098:E8:59:AF:95:C5tA2DP_SOURCE\0ddbdata\n" > $R/HBpersistence/bss.ddb
FAKE_PSS=1; export FAKE_PSS; CARD_ADD=RESET_BT_HISTORY card OpenHNav-BT-install $R; unset FAKE_PSS
ok "device list copied to card" 'grep -q ddbdata $T/sd/openhnav/backup/*/bss.ddb'
ok "corrupt record detected"  'grep -q "history      : 1 corrupted" $T/sd/openhnav/log.txt'
rm -f $R/HBpersistence/bss.ddb
ok "trace files collected"   'ls $T/sd/openhnav/backup/*/pss_trace_0 $T/sd/openhnav/backup/*/pss_trace_1 >/dev/null && grep -q "bt trace     : 2 file(s)" $T/sd/openhnav/log.txt'
ok "RESULT OK"                 'grep -q "RESULT: OK" $T/sd/openhnav/log.txt'
ok "bt log + fails + slog saved" 'ls $T/sd/openhnav/backup/*/pssbss.log $T/sd/openhnav/backup/*/fails $T/sd/openhnav/backup/*/sloginfo.txt >/dev/null && grep -q crashed $T/sd/openhnav/backup/*/sloginfo.txt'
ok "summary in log"            'grep -q "bt failures  : 3" $T/sd/openhnav/log.txt && grep -q "1 thread(s) running" $T/sd/openhnav/log.txt'
ok "count cleared"             '[ ! -f $H/fails ]'
ok "reset requested by card"   '[ -f $H/reset_bt_history ] && grep -q "will be cleared at the next MMI start" $T/sd/openhnav/log.txt'
ok "RESET file removed from card" '[ ! -f $T/sd/RESET_BT_HISTORY ] && grep -q "removed from the card (one-shot)" $T/sd/openhnav/log.txt'
rm -f $H/reset_bt_history
# second run of the same card (step e): no new reset request
PATH=$QPATH OPENHNAV_TEST_SS=$T/ss OPENHNAV_TEST_ROOT=$R $SH $T/sd/openhnav/run.sh $T/sd > $T/out2.txt 2>&1
ok "second run: no new reset"  '[ ! -f $H/reset_bt_history ]'
rm -f $H/reset_bt_history

echo "5. uninstall"; card OpenHNav-BT-uninstall $R
ok "RESULT OK"              'grep -q "RESULT: OK" $T/sd/openhnav/log.txt'
ok "cleanup hook installed" 'cmp -s $R/HBpersistence/startUsrPssBss.sh $OUT/OpenHNav-BT-uninstall/openhnav/payload/cleanupUsrPssBss.sh && [ "$(stat -f %Lp $R/HBpersistence/startUsrPssBss.sh)" = 755 ]'
ok "uninstall log explains re-pair" 'grep -q "Pair the phone again after that restart" $T/sd/openhnav/log.txt'
# the cleanup hook at the next start: device list aside, self-delete, factory start
echo ddb > $R/HBpersistence/bss.ddb; echo bak > $R/HBpersistence/bss.bak
sed -e "s#/usr/bin/PSSBSSProcess#$T/bin/PSSBSSProcess#g" -e "s#^D=/HBpersistence/OpenHNav#D=$R/HBpersistence/OpenHNav#" -e "s#^P=/HBpersistence#P=$R/HBpersistence#" $R/HBpersistence/startUsrPssBss.sh > $T/cleanhook
PATH=$QPATH:$T/bin PSSLOG=$T/pssC PSSLIFE=2 $SH $T/cleanhook; sleep 1
ok "cleanup: device list moved" '[ ! -f $R/HBpersistence/bss.ddb ] && [ ! -f $R/HBpersistence/bss.bak ] && [ "$(cat $R/HBpersistence/OpenHNav/bss_removed/bss.ddb.uninstall.*)" = ddb ]'
ok "cleanup: deleted itself"    '[ ! -f $R/HBpersistence/startUsrPssBss.sh ]'
ok "cleanup: factory start"     '[ "$(cat $T/pssC)" = "-f /mnt/sss/general/pss.cfg" ]'
pkill -f "$T/bin/PSSBSSProcess" 2>/dev/null; sleep 3
ok "flag removed"           '[ ! -f $R/HBpersistence/OpenHNav/bt_media_on ]'
ok "screens: uninstall"     '[ "$(seq)" = "uninstall_running uninstall_done" ]'
ok "no OpenHNav line"       '! grep -q OpenHNav $L'
ok "lsd.sh = factory (bar final newline)" 'diff <(cat $LSDF; echo) $L >/dev/null || cmp -s $LSDF $L'
ok "lsd.sh mode kept 755"   '[ "$(stat -f %Lp $L)" = 755 ]'

echo "6. lsd.sh already carries a wifi-sta block"; mkroot $R
{ echo '#!/bin/ksh'; echo '# BEGIN MMI WIFI-STA'; echo 'true'; echo '# END MMI WIFI-STA'; tail -n +2 $LSDF; } > $L
cp $L $T/lsd.wifi; card OpenHNav-BT-install $R
ok "RESULT OK"              'grep -q "RESULT: OK" $T/sd/openhnav/log.txt'
ok "wifi block kept"        'grep -q "BEGIN MMI WIFI-STA" $L && [ "$(diff $T/lsd.wifi $L | grep -c "^[<>]")" = 1 ]'

echo "7. non-factory pss.cfg -> gate 1 refused, flag not set"; mkroot $R
echo "# changed" >> $R/mnt/sss/general/pss.cfg; card OpenHNav-BT-install $R
ok "FAILED reported"        'grep -q "RESULT: FAILED" $T/sd/openhnav/log.txt'
ok "no hook"                '[ ! -f $R/HBpersistence/startUsrPssBss.sh ]'
ok "flag not set"           '[ ! -f $R/HBpersistence/OpenHNav/bt_media_on ]'
ok "live copy saved"        'ls $T/sd/openhnav/backup/*/pss.cfg.live >/dev/null'
ok "screens: running, failed" '[ "$(seq)" = "install_running failed" ]'

echo "8. foreign startUsrPssBss.sh is never overwritten"; mkroot $R
echo 'mine' > $R/HBpersistence/startUsrPssBss.sh; card OpenHNav-BT-install $R
ok "foreign hook kept"      '[ "$(cat $R/HBpersistence/startUsrPssBss.sh)" = mine ]'

echo "9. not a 9308 unit -> nothing changed"; mkroot $R; rm $R/etc/pci-3g_9308.cfg; cp $L $T/l9
card OpenHNav-BT-install $R
ok "refused"                'grep -q "not an MMI 3G High 9308" $T/sd/openhnav/log.txt'
ok "screen: failed only"    '[ "$(seq)" = "failed" ]'
ok "lsd.sh untouched"       'cmp -s $L $T/l9 && [ ! -d $R/HBpersistence/OpenHNav ]'

echo "10. car state 2026-11-30: gate 1 already in, gate 2 not"; mkroot $R
mkdir $R/HBpersistence/OpenHNav
cp $OUT/OpenHNav-BT-install/openhnav/payload/pss_v1.cfg $OUT/OpenHNav-BT-install/openhnav/payload/pss_v2.cfg $R/HBpersistence/OpenHNav/
cp $OUT/OpenHNav-BT-install/openhnav/payload/startUsrPssBss.sh $R/HBpersistence/startUsrPssBss.sh
card OpenHNav-BT-install $R
ok "RESULT OK"              'grep -q "RESULT: OK" $T/sd/openhnav/log.txt'
ok "gate 2 now applied"     '[ "$(grep -c OpenHNav-BT $L)" = 1 ] && [ -f $R/HBpersistence/OpenHNav/bt_media_on ]'
ok "no stderr noise"        '! grep -q -e "must specify" -e "No such file" -e "not used on the car" $T/out.txt'

echo "11. upgrade: v0.2 hook on the unit is replaced, not refused"; mkroot $R
cp $(dirname $0)/fixtures-hook-v0.2.sh $R/HBpersistence/startUsrPssBss.sh
card OpenHNav-BT-install $R
ok "RESULT OK"              'grep -q "RESULT: OK" $T/sd/openhnav/log.txt'
ok "hook is v0.3"           'cmp -s $R/HBpersistence/startUsrPssBss.sh $OUT/OpenHNav-BT-install/openhnav/payload/startUsrPssBss.sh'
mkroot $R; cp $(dirname $0)/fixtures-hook-v0.2.sh $R/HBpersistence/startUsrPssBss.sh; card OpenHNav-BT-uninstall $R
ok "uninstall replaces a v0.2 hook with cleanup" 'cmp -s $R/HBpersistence/startUsrPssBss.sh $OUT/OpenHNav-BT-uninstall/openhnav/payload/cleanupUsrPssBss.sh'
mkroot $R; card OpenHNav-BT-uninstall $R
ok "uninstall with no hook installs cleanup" 'cmp -s $R/HBpersistence/startUsrPssBss.sh $OUT/OpenHNav-BT-uninstall/openhnav/payload/cleanupUsrPssBss.sh'
card OpenHNav-BT-install $R
ok "install replaces a cleanup hook" 'grep -q "RESULT: OK" $T/sd/openhnav/log.txt && cmp -s $R/HBpersistence/startUsrPssBss.sh $OUT/OpenHNav-BT-install/openhnav/payload/startUsrPssBss.sh'

echo; echo "passed $pass, failed $fail"; rm -rf $T; [ $fail = 0 ]
