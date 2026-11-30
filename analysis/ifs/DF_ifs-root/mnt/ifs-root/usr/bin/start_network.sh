#!/bin/ksh
# ----------------------------------------------------------------------
#   Project    : Harman Car Multimedia System
#   (c) copyright 2006
#   Harman/becker Automotive Systems GmbH
#   All rights reserved
#
#   File      : Startup network script
#   Author    : Jürgen Schuler, Frank Plummer
#   
#  Preconditions:
#  This script must be executed after starting io-net and
#  vdev-medialaunch The mlb driver must be running before too.
#  io-net must be finished before using this script.
#  Use waitfor /dev/io-net and /dev/medialauncher to determine 
#  that the io-net has finished.
#   
#   
# ----------------------------------------------------------------------

echo "[>>> Starting start_network.sh ... <<<]"

waitfor /dev/io-net/en5
if test -a /HBpersistence/incar ; then   
    echo "incar detected - not changing static IP 172.16.250.248"
else
    echo "starting dhcp client - normal net, retry every 5 seconds if not available"
    ifconfig en5 0.0.0.0 down
    /usr/sbin/dhcp.client -unbi en5 -t 5 &
fi
/sbin/devc-pty &
/usr/sbin/inetd &

if test ! -c /dev/io-net/en1 ; then
   echo Set IP over MOST to en1
   mount -T io-net -o lan=1,filter=/usr/lib/libmamacfilter.so,mac=000000000100,verbose=5,delay=1500 /usr/lib/dll/devn-mlb.so
   waitfor /dev/io-net/en1
   ifconfig en1 inet 10.0.0.100 netmask 255.255.255.0 broadcast 10.0.0.255
   echo ... done on /dev/io-net/en1
else
   echo 
   echo Interface en1 for IP-Over-MOST still in use by another application
   echo 
fi

/usr/bin/touch /HBpersistence/SystemStarted