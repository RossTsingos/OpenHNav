#!/bin/ksh
folder=""
device=""
timestamp=$(getTime)

if [ -f /fs/usb0/engdump/here ]; then
	device=/fs/usb0
elif [ -f /fs/usb1/engdump/here ]; then
	device=/fs/usb1
elif [ -f /fs/usb2/engdump/here ]; then
	device=/fs/usb2
elif [ -f /fs/usb3/engdump/here ]; then
	device=/fs/usb3
elif [ -f /fs/sd0/engdump/here ]; then
	device=/fs/sd0
elif [ -f /fs/sd1/engdump/here ]; then
	device=/fs/sd1
else
	echo Will not dump...
fi

if [ x$device == x ]; then
	echo Folder not present or not here
else

mount -u $device
folder=$device/engdump/logData_state_$timestamp

echo start persisting sys info to $folder...

echo creating $folder
mkdir $folder

echo copying /dev/shmem/*.ass to $folder/ass
mkdir $folder/ass
if cp -tf /dev/shmem/*.ass $folder/ass
then
	rm -f /dev/shmem/*.ass
fi

echo copying /dev/shmem/*.bt to $folder/bt
mkdir $folder/bt
if cp -tf /dev/shmem/*.bt $folder/bt
then
	rm -f /dev/shmem/*.bt
fi
if [ -f /HBpersistence/memusage ]; then
	/HBpersistence/memusage --full
        echo WARNING! SCREENSHOT WITH MEMUSAGE - NO WARRANTY IF SYSTEM CRASHES
fi

#no longer required as slog is included in gnlog. Also believed to cause problems.
#echo saving sloginfo to $folder/sloginfo.txt
#sloginfo -t > $folder/sloginfo.txt

echo saving showmem into $folder/mem.txt
showmem -P -S> $folder/mem.txt
pidin info >> $folder/mem.txt
ls -l /dev/shmem/ >> $folder/mem.txt

echo saving pidin arg into $folder/pidin.txt
pidin arg > $folder/pidin.txt
pidin >> $folder/pidin.txt

#echo taking kerneltrace...
mkdir $folder/trace
#tracelogger -k2 -n0 -M -S300K -w
#cp /dev/shmem/tracebuffer.kev $folder/trace/trc$timestamp.kev
#rm /dev/shmem/tracebuffer.kev
motif -p MMI3GRoot >$folder/trace/threadnames.txt
motif -p MMI3GApplication >>$folder/trace/threadnames.txt

echo taking layer-shots
mkdir $folder/screens
cat /dev/layermanager >> $folder/screens/lm_status.txt
# needed for tracking layermanager-problems
pidin -p layermanager >> $folder/screens/lm_status.txt
pidin -p io-display >> $folder/screens/lm_status.txt
#Take screenshots of displayed screen (s0)
#echo s-shot 0 $folder/screens/s0.png >/dev/layermanager
#echo d-shot 16 $folder/screens/d16.png >/dev/layermanager
#echo d-shot 19 $folder/screens/d19.png >/dev/layermanager

echo moving cores
mkdir $folder/core
mv /core/* $folder/core

echo moving Elektrobit-dumps
mkdir $folder/errlog
mv /errlog/* $folder/errlog

echo done persisting sysinfo
fi

ÿÿ