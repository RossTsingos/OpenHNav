#!/bin/ksh

rep=0;
print "[>>> parkHDD <<<]" 
 
slay srv-hddmgr

while [ -e /dev/hddmgr ]
do
   sleep 1
   print "."
done

echo hdd_down > /tmp/HDDDown 
 
print "parkHDD done" 
exit 0 
ÿÿÿ