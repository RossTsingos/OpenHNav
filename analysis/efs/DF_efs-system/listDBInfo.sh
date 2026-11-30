#!/bin/ksh
echo "List navigation database information (2008/02/08)"
echo 

logbasename=navDatabaseInfo
logextension=txt
logfile=/tmp/$logbasename.$logextension

echo "Database info $(date +'%m/%d/%y.%H:%M:%S')" >$logfile
echo >>$logfile

if [ -f "/fs/cd0/acios_db.ini" ]; then
  echo Version of acios_db on DVD-Drive: >>$logfile
  cat /fs/cd0/acios_db.ini >>$logfile
else
  echo no valid acios_db found on DVD-drive >>$logfile
fi
echo -------------------------------------- >>$logfile

if [ -f "/mnt/nav/acios_db.ini" ]; then
  echo Version of acios_db on HDD: >>$logfile
  cat /mnt/nav/acios_db.ini >>$logfile
else
  echo no valid acios_db found on HDD >>$logfile
fi
echo -------------------------------------- >>$logfile

if [ -f "/fs/sd0/acios_db.ini" ]; then
  echo Version of acios_db on SD0: >>$logfile
  cat /fs/sd0/acios_db.ini >>$logfile
else
  echo no valid acios_db found on SD0 >>$logfile
fi
echo -------------------------------------- >>$logfile

if [ -f "/HBpersistence/navi/db/acios_db.ini" ]; then
  echo Version of active acios_db: >>$logfile
  cat /HBpersistence/navi/db/acios_db.ini >>$logfile
else
  echo no valid acios_db found in HBpersistence >>$logfile
fi
echo -------------------------------------- >>$logfile

echo currently used configuration: >>$logfile
database=`ls -l /database`
echo ${database##*->} >>$logfile
echo -------------------------------------- >>$logfile

echo currently used mapstyle: >>$logfile
if [ -e /tmp/mapstyle.log ] ; then
   mapstyle=`cat /tmp/mapstyle.log`
else
   echo "no info found. Link points to:" >>$logfile
   mapstyle=`ls -l /database/MMI3G_MapArchive.xar`
fi
echo ${mapstyle##*->} >>$logfile

echo -------------------------------------- >>$logfile

echo mapstyle versions: >>$logfile
for region in 01 02 04 08 09 10 ; do
   if [ -e /mnt/nav/map/styles/$region ] ; then
      for file in /mnt/nav/map/styles/$region/*.SWDL.version.txt ; do
         stylename=${file%%\.*}
         stylename=${stylename##*/}
         echo  $stylename: `cat $file` >>$logfile
      done
   fi
done
echo -------------------------------------- >>$logfile

cat $logfile

if [ -e "/mnt/nav/db" ]; then
  echo content of /mnt/nav/db: >>$logfile
  ls -alR /mnt/nav/db >>$logfile
  echo >>$logfile
  du -k /mnt/nav/db/* >>$logfile
fi

if [ -e "/mnt/nav/map" ]; then
  echo content of /mnt/nav/map: >>$logfile
  ls -alR /mnt/nav/map >>$logfile
  echo
  du -k /mnt/nav/map/* >>$logfile
fi

if [ -e "/fs/sd0" ]; then
   count=0
   typeset -Z4 count
   while [[ $count -lt 100 ]]; do
      savename="/fs/sd0/${logbasename}_${count}.${logextension}"
      if [ ! -e "$savename" ]; then
         mount -u /fs/sd0
         cp $logfile $savename
         echo
         echo "information saved as $savename"
         echo "on SDCard in Slot 1"
         break;
      fi
      (( count += 1 ))
   done
else
   if [ -e "/fs/sd1" ]; then
      count=0
      typeset -Z4 count
      while [[ $count -lt 100 ]]; do
         savename="/fs/sd1/${logbasename}_${count}.${logextension}"
         if [ ! -e "$savename" ]; then
            mount -u /fs/sd1
            cp $logfile $savename
            echo
            echo "information saved as $savename"
            echo "on SDCard in Slot 2"
            break;
         fi
         (( count += 1 ))
      done
   fi
fi
ÿÿÿ