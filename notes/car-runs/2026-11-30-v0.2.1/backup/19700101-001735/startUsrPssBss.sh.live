#!/bin/ksh
# OpenHNav-BT: started by the factory /usr/bin/PSSBSSProcess.sh in place of
# the stock launch. Runs the Bluetooth stack with a pss.cfg that adds
# A2DP_SINK and AVRCP_CONTROLLER. If that process is gone after 30 s, the
# stock configuration is started instead, so telephony keeps working.
# To go back to stock: run the OpenHNav card with UNINSTALL, or delete this file.
D=/HBpersistence/OpenHNav
STOCK=/mnt/sss/general/pss.cfg
if [ -r $D/pss.cfg ] && [ ! -f $D/DISABLE ]; then
    /usr/bin/PSSBSSProcess -f $D/pss.cfg &
    PID=$!
    echo "$(date) patched pss.cfg started, pid $PID" > $D/pssbss.log
    (
        sleep 30
        if kill -0 $PID 2>/dev/null; then
            echo "$(date) patched still running after 30 s: OK" >> $D/pssbss.log
        else
            echo "$(date) patched exited: starting stock pss.cfg" >> $D/pssbss.log
            /usr/bin/PSSBSSProcess -f $STOCK &
        fi
    ) &
else
    /usr/bin/PSSBSSProcess -f $STOCK &
fi
