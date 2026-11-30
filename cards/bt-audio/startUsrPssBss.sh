#!/bin/ksh
# OpenHNav-BT v0.10: started by the factory /usr/bin/PSSBSSProcess.sh in place
# of the stock launch.
#
# Tries pss.cfg variants in the order of SEQ, one per MMI start. If the
# Bluetooth process exits, the failure is counted and the NEXT start uses the
# next variant. When every variant has failed, the stock configuration is used
# at every start (telephony as from the factory) until the card is run again.
#   v5 = v4 without handsfree (HFPGW): audio only   (being tested)
#   v4 = v3 + AVRCP fix (accept the phone's AVRCP; 2 controller slots)
#   v3 = v2 + monitor file trace to /fs/tmpfs (RAM)      (diagnostic)
#   v2 = Harman development service list + MediaRm1 fix  (car-proven 2026-11-30)
#   v1 = Harman development service list                  (car-proven 2026-11-30)
#   failures 0 -> v5, 1 -> v2, 2 -> v1, 3+ -> stock
# To go back to stock at once: run the OpenHNav card with UNINSTALL, or delete
# this file.
D=/HBpersistence/OpenHNav
STOCK=/mnt/sss/general/pss.cfg
L=$D/pssbss.log
P=/HBpersistence
SEQ="5 2 1"

[ -f $L ] && [ "$(grep -c -v 'x9q#OpenHNav#none' $L 2>/dev/null)" -gt 200 ] 2>/dev/null && mv -f $L $L.old

# One-shot reset of the Bluetooth device list (bss.ddb = /addr_ul/bss.ddb, and
# its backup bss.bak), requested by the card. Done here, before the stack starts,
# so the stack never sees the files disappear. The old files are kept.
if [ -f $D/reset_bt_history ]; then
    [ -d $D/bss_removed ] || mkdir $D/bss_removed
    n=$(date +%H%M%S 2>/dev/null)
    for f in bss.ddb bss.bak; do
        [ -f $P/$f ] && mv -f $P/$f $D/bss_removed/$f.$n
    done
    rm -f $D/reset_bt_history
    echo "$(date) Bluetooth device list cleared (old files in $D/bss_removed, suffix .$n)" >> $L
fi

fails=$(cat $D/fails 2>/dev/null)
case "$fails" in ''|*[!0-9]*) fails=0 ;; esac
V=""; NVAR=0
for v in $SEQ; do
    [ $NVAR -eq $fails ] && V=$v
    NVAR=$((NVAR + 1))
done
CFG=$D/pss_v$V.cfg

if [ -n "$V" ] && [ -r $CFG ] && [ ! -f $D/DISABLE ]; then
    /usr/bin/PSSBSSProcess -f $CFG &
    PID=$!
    echo "$(date) start: variant v$V ($CFG), pid $PID" >> $L
    (
        n=0
        while kill -0 $PID 2>/dev/null; do
            sleep 5
            n=$((n + 5))
            [ $n -eq 120 ] && echo "$(date) variant v$V still running after 120 s" >> $L
        done
        echo $((fails + 1)) > $D/fails
        echo "$(date) variant v$V exited after ~${n} s; next MMI start uses the next variant" >> $L
        /usr/bin/PSSBSSProcess -f $STOCK &
    ) &
else
    echo "$(date) start: stock pss.cfg (failures: $fails of $NVAR variants)" >> $L
    /usr/bin/PSSBSSProcess -f $STOCK &
fi
