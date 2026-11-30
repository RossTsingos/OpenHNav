#!/bin/ksh
# ----------------------------------------------------------------------
#   Project    : Harman Car Multimedia System
#   (c) copyright 2008
#   Harman/becker Automotive Systems GmbH
#   All rights reserved
#
#   File      : Mount all efs's in RW mode
#   Author    : Guido Seufert
#
# ----------------------------------------------------------------------

mount -u /mnt/efs-persist
mount -u /mnt/efs-extended
