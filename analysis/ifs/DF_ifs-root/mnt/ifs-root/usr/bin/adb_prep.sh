#!/bin/ksh
# ----------------------------------------------------------------------
#   Project    : Harman Car Multimedia System
#   (c) copyright 2006
#   Harman/becker Automotive Systems GmbH
#   All rights reserved
#
#   File      : adb_prep.sh
#   Author    : M. Dannel	
#
# ----------------------------------------------------------------------

# ToDo: clean script up. Persistency folders need own script ...

# following folders are required for persistency
echo "persistency preparation..."
mkdir /HBpersistence/EarlyPersistencyFiles >/dev/null 2>/dev/null
mkdir /HBpersistence/NormalPersistencyFiles >/dev/null 2>/dev/null
