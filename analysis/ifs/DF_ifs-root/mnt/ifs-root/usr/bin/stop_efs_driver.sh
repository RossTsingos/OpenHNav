#!/bin/ksh
# ----------------------------------------------------------------------
#   Project    : Harman Car Multimedia System
#   (c) copyright 2006
#   Harman/becker Automotive Systems GmbH
#   All rights reserved
#
#   File      : stop devf-generic script (driver for EFS)
#   Author    : Guido Seufert
#
# ----------------------------------------------------------------------

# slaying tool for checking of /mnt/efs-persist because this mountpoint won't be available anymore after flashctl -x
# this can be theoretically critical, if devf-generic is stopped, before checkPersistence checked the availability of 
# the persist mountpoint. The missing mountpoint would be the trigger to format the efs-persist partition (this will most likely
# not be possible, because devf-generic was stopped, but who knows...
slay -9 checkPersistence
# slay devf-generic
flashctl -p /dev/fs0 -x
