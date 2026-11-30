#!/bin/ksh
# ----------------------------------------------------------------------
#   Project    : Harman Car Multimedia System
#   (c) copyright 2006
#   Harman/becker Automotive Systems GmbH
#   All rights reserved
#
#   File      : Start drivers needed for DVD drive update
#   Author    : Karsten Klein
#
# ----------------------------------------------------------------------

/usr/bin/srv-drvflsh -A /dev/cam0/000 -U /dev/cd0 &
waitfor /dev/ddrv/cmdd
