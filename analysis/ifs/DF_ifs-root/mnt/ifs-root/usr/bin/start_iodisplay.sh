#!/bin/sh
# ----------------------------------------------------------------------
#   script for starting io-display and checking, if device (/dev/io-display) is 
#   available. If not, call shutdown
# 
#   Date: 080926
#   Author: Simon Kretschmer, comlet GmbH
# ----------------------------------------------------------------------

/usr/sbin/io-display -dvid=$1,did=$2

sleep 3

if [[ ! -e /dev/io-display ]]
then
   echo ERROR: io-display not running after 3 seconds - second try
   /usr/sbin/io-display -dvid=$1,did=$2
   echo waiting 3 seconds for io-display
   sleep 3
   if [[ -e /dev/io-display ]]
   then
	  echo INFO: io-display running after second try
	else
	  echo echo ERROR: io-display not running after 6 seconds - calling shutdown...
	  shutdown
	fi
fi
