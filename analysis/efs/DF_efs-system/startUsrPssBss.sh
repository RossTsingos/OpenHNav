#!/bin/fesh
# ----------------------------------------------------------------------
#   Project    : Harman Car Multimedia System
#   (c) copyright 2005
#   Harman/becker Automotive Systems GmbH
#   All rights reserved
#
#   File      : Startup script
#   Author    : Holger Baier
#
#
#
#
#
# ----------------------------------------------------------------------

echo "[>>> Starting StartUsrPssBss.sh ... <<<]"

#starting PSSBSSProcess later ()
#/usr/bin/PSSBSSProcess -f /HBpersistence/sss/general/pss.cfg -d DDS &

/usr/bin/PSSBSSProcess -f /HBpersistence/sss/general/pss_hci.cfg &


ÿÿÿ