#!/bin/ksh
# OpenHNav-BT one-shot cleanup, installed by the UNINSTALL card in place of the
# OpenHNav hook. Run once by the factory /usr/bin/PSSBSSProcess.sh at the next
# MMI start, BEFORE the Bluetooth stack starts:
#   1. moves the Bluetooth device list (bss.ddb, bss.bak) aside - it holds
#      A2DP history records that this firmware corrupts, which would keep the
#      HMI in its history-remove loop even on the factory configuration;
#   2. deletes itself, so every later start is the factory launch;
#   3. starts the stack with the factory configuration.
# The phone must be paired again afterwards. The old files are kept.
D=/HBpersistence/OpenHNav
P=/HBpersistence
[ -d $D ] || mkdir $D
[ -d $D/bss_removed ] || mkdir $D/bss_removed
n=$(date +%H%M%S 2>/dev/null)
for f in bss.ddb bss.bak; do
    [ -f $P/$f ] && mv -f $P/$f $D/bss_removed/$f.uninstall.$n
done
rm -f $P/startUsrPssBss.sh
echo "$(date) uninstall cleanup: device list moved to $D/bss_removed (.uninstall.$n); factory start" >> $D/pssbss.log
/usr/bin/PSSBSSProcess -f /mnt/sss/general/pss.cfg &
