#!/bin/ksh
# ----------------------------------------------------------------------
#   Project    : Harman Car Multimedia System
#   (c) copyright 2006
#   Harman/becker Automotive Systems GmbH
#   All rights reserved
#
#   File      : Startup devf-generic script (driver for EFS)
#   Author    : Guido Seufert
#
# ----------------------------------------------------------------------

# flash driver (for EFS)
/usr/sbin/devf-generic -r -b9 -t4 -p400,32 -s0x0,128m $1 $2 $3 $4
