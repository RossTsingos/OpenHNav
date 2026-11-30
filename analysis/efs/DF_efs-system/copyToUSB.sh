#!/bin/sh

mount -u ${1}
echo start copy args = ${1}

timestamp=$(getTime)

folder=${1}/logData_$timestamp

mkdir $folder

echo saving sloginfo to $folder/sloginfo.txt
sloginfo -t > $folder/sloginfo.txt

echo saving mem infos into $folder/memory.txt
showmem -P > $folder/memory.txt
pidin info >>$folder/memory.txt
ls -l /dev/shmem >> $folder/memory.txt

echo saving pidin output into $folder/pidin.txt
pidin arg > $folder/pidin.txt
pidin >> $folder/pidin.txt

echo moving /HBpersistence/logData_* to ${1}
if cp -tR /HBpersistence/logData_* $folder
then 
  rm -rf /HBpersistence/logData_*
else
 	echo ERROR: Unable to copy old logData
fi


# ASS Files

echo moving /dev/shmem/*.ass to $folder/ass
mkdir $folder/ass
if cp -tf /dev/shmem/*.ass $folder/ass
then
	rm -f /dev/shmem/*.ass
elif cp -tf -B /dev/shmem/*.ass
then
	rm -f /dev/shmem/*.ass	
else
	if [[ -f /dev/shmem/*.ass ]]
	then
		echo ERROR: .ass files available, but unable to copy
		echo        Did not delete.
	else
	  echo Note: No .ass files in /dev/shmem
	fi
fi

# BT Files

echo moving /dev/shmem/*.bt to $folder/bt
mkdir $folder/bt
if cp -tf /dev/shmem/*.bt $folder/bt
then
	rm -f /dev/shmem/*.bt
elif cp -tf -B /dev/shmem/*.bt
then
	rm -f /dev/shmem/*.bt
else
	if [[ -f /dev/shmem/*.bt ]]
	then
		echo ERROR: .bt files available, but unable to copy
		echo        Did not delete.
	else
	  echo Note: No .bt files in /dev/shmem
	fi
fi

# CORE Files
echo moving /HBpersistence/core/*.core $folder/core
mkdir $folder/core

if  cp -tf /HBpersistence/core/*.core $folder/core 
then
  rm -f /HBpersistence/core/*;
elif cp -tf -B /HBpersistence/core/*.core $folder/core
then
 echo Warning: had to use small buffer copy
 rm -f /HBpersistence/core/*
else
	if [[ -f /HBpersistence/core/*.core ]]
	then
		echo ERROR: core files available, but unable to copy.
		echo        Did not delete.
	else
	  echo Note: No core files in /HBpersistence/core
	fi
fi

# ERRLOG

echo moving /HBpersistence/errlog/* $folder/errlog
mkdir $folder/errlog
if cp -tf /HBpersistence/errlog/* $folder/errlog
then 
 	rm -f /HBpersistence/errlog/*
elif cp -tBf /HBpersistence/errlog/* $folder/errlog
then
	echo Warning: needed to copy in safe mode.
 	rm -f /HBpersistence/errlog/*	
else
	if [[ -f /HBpersistence/errlog/* ]]
	then
		echo ERROR: Files available, but unable to copy.
		echo        Did not delete.
	else
	  echo Note: No core files in /HBpersistence/errlog
	fi
fi

# IRC 
echo copying /HBpersistence/irc/* $folder/irc
# start IRC SessionControl to flush all logfiles
/usr/bin/ircCtrl /dev/irc Startoperation 0x502  1
mkdir $folder/irc
cp -f /HBpersistence/irc/* $folder/irc
# stop IRC SessionControl
/usr/bin/ircCtrl /dev/irc Startoperation 0x502  2

# older screenshots

mkdir $folder/screens
cat /dev/layermanager >> $folder/screens/lm_status.txt
#Take screenshots of displayed screen (s0) only avoid layermanager delays (d19)
echo s-shot 0 $folder/screens/s0.png >/dev/layermanager
#echo d-shot 16 $folder/screens/d16.png >/dev/layermanager
#echo d-shot 19 $folder/screens/d19.png >/dev/layermanager

#move existing screenshots in order to copy them later
mv /HBpersistence/*.png $folder/screens/
mv /HBpersistence/*.jpg $folder/screens/

echo copy finished
ÿ