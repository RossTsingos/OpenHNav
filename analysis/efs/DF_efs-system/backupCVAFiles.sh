#!/bin/fesh
echo "Starting to backup CVA files"
CVA_DIRNAME=$(getTime)
echo "Moving CVA files to mnt/nav/$CVA_DIRNAME"
cd /mnt/nav
mkdir $CVA_DIRNAME
cd $CVA_DIRNAME
mv /HBpersistence/*.CVA .
echo "finished - please reboot"
