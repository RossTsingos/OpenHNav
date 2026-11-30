#!/bin/ksh
# ----------------------------------------------------------------------
#   Project    : Harman Car Multimedia System
#   (c) copyright 2006
#   Harman/becker Automotive Systems GmbH
#   All rights reserved
#
#   File      : Start drivers needed for INIC update
#   Author    : Guido Seufert
#
# ----------------------------------------------------------------------

echo running > /HBpersistence/SWDL/INIC/skriptInfo.txt

if [[ ! -r /dev/i2c1 ]]; then
    echo starting dev-i2c-hbfpga
   # ATTENTION!!! Depends on HW: 9308
   /usr/bin/dev-i2c-hbfpga -D 0x9308 -A 0x480000 -B 0 -I 5 -V 0x10EE --b 400000 --u 1 &
   waitfor /dev/i2c1
fi

if [[ ! -r /dev/i2c1 ]]; then
   echo could not start dev-i2c-hbfpga
else
   if [[ ! -r /dev/inic/flasher ]]; then
      echo starting dev-inic-flasher
      /usr/bin/dev-inic-flasher -l libi2c-hbfpga.so.1 -d dev=/dev/i2c1,inic_irq_sw=1 &
   fi
fi

rm /HBpersistence/SWDL/INIC/skriptInfo.txt
