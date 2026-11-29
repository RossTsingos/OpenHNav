#!/bin/ksh
# OpenHNav BT-audio card launcher (decoded form of copie_scr.sh).
# proc_scriptlauncher passes the SD mount point as $1.
SDPATH=$1
if [ -z "$SDPATH" ] || [ ! -d "$SDPATH" ]; then
    SDPATH=/mnt/$(ls /mnt | grep 'sdcard.*t' | grep -v '^$' | while read -r d; do echo "$d"; break; done)
fi
mount -uw $SDPATH 2>/dev/null || mount -u $SDPATH
cd $SDPATH || exit 1
exec /bin/ksh ./openhnav/run.sh $SDPATH > $SDPATH/openhnav/console.txt 2>&1
