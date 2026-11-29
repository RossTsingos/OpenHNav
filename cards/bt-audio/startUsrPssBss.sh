#!/bin/ksh
# OpenHNav-BT: started by the factory /usr/bin/PSSBSSProcess.sh in place of
# the stock launch. Runs the Bluetooth stack with a pss.cfg that adds
# A2DP_SINK and AVRCP_CONTROLLER.
#
# Telephony safety (v0.3): the patched process is watched for the whole run.
# If it exits at any time, the stock configuration is started within ~5 s.
# After 3 such failures the stock configuration is used at every start, until
# the OpenHNav card is run again (it clears the count).
# To go back to stock: run the OpenHNav card with UNINSTALL, or delete this file.
D=/HBpersistence/OpenHNav
STOCK=/mnt/sss/general/pss.cfg
L=$D/pssbss.log
MAXFAIL=3

# keep the log small: start a new one past ~200 lines
[ -f $L ] && [ "$(grep -c -v 'x9q#OpenHNav#none' $L 2>/dev/null)" -gt 200 ] 2>/dev/null && mv -f $L $L.old

fails=$(cat $D/fails 2>/dev/null)
case "$fails" in ''|*[!0-9]*) fails=0 ;; esac

if [ -r $D/pss.cfg ] && [ ! -f $D/DISABLE ] && [ $fails -lt $MAXFAIL ]; then
    /usr/bin/PSSBSSProcess -f $D/pss.cfg &
    PID=$!
    echo "$(date) start: patched pss.cfg, pid $PID (failures so far: $fails)" >> $L
    (
        n=0
        while kill -0 $PID 2>/dev/null; do
            sleep 5
            n=$((n + 5))
        done
        echo $((fails + 1)) > $D/fails
        echo "$(date) patched pid $PID exited after ~${n} s: starting stock pss.cfg (failure $((fails + 1)) of $MAXFAIL)" >> $L
        /usr/bin/PSSBSSProcess -f $STOCK &
        echo "$(date) stock started, pid $!" >> $L
    ) &
else
    echo "$(date) start: stock pss.cfg (failures: $fails, safe mode after $MAXFAIL)" >> $L
    /usr/bin/PSSBSSProcess -f $STOCK &
fi
