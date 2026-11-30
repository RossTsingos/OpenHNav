#!/bin/ksh
# OpenHNav-BT v0.4: started by the factory /usr/bin/PSSBSSProcess.sh in place
# of the stock launch.
#
# Tries pss.cfg variants one per MMI start. If the Bluetooth process exits,
# the failure is counted and the NEXT start uses the next variant. When every
# variant has failed, the stock configuration is used at every start (telephony
# as from the factory) until the OpenHNav card is run again.
#   failures 0 -> pss_v1.cfg, 1 -> pss_v2.cfg, 2 -> pss_v3.cfg, 3+ -> stock
# To go back to stock at once: run the OpenHNav card with UNINSTALL, or delete
# this file.
D=/HBpersistence/OpenHNav
STOCK=/mnt/sss/general/pss.cfg
L=$D/pssbss.log
NVAR=3

[ -f $L ] && [ "$(grep -c -v 'x9q#OpenHNav#none' $L 2>/dev/null)" -gt 200 ] 2>/dev/null && mv -f $L $L.old

fails=$(cat $D/fails 2>/dev/null)
case "$fails" in ''|*[!0-9]*) fails=0 ;; esac
CFG=$D/pss_v$((fails + 1)).cfg

if [ $fails -lt $NVAR ] && [ -r $CFG ] && [ ! -f $D/DISABLE ]; then
    /usr/bin/PSSBSSProcess -f $CFG &
    PID=$!
    echo "$(date) start: variant v$((fails + 1)) ($CFG), pid $PID" >> $L
    (
        n=0
        while kill -0 $PID 2>/dev/null; do
            sleep 5
            n=$((n + 5))
            [ $n -eq 120 ] && echo "$(date) variant v$((fails + 1)) still running after 120 s" >> $L
        done
        echo $((fails + 1)) > $D/fails
        echo "$(date) variant v$((fails + 1)) exited after ~${n} s; next MMI start uses the next variant" >> $L
        /usr/bin/PSSBSSProcess -f $STOCK &
    ) &
else
    echo "$(date) start: stock pss.cfg (failures: $fails of $NVAR variants)" >> $L
    /usr/bin/PSSBSSProcess -f $STOCK &
fi
