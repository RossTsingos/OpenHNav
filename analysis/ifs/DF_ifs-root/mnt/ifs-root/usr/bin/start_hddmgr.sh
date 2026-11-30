#!/bin/fesh
waitfor /dev/hd0 10
/usr/bin/srv-hddmgr -c /usr/bin/hddmgr.cfg -v0 -s1 &
exit 0
