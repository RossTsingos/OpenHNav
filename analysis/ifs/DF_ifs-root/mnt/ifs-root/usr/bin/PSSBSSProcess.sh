#!/bin/ksh

if test -a /HBpersistence/startUsrPssBss.sh ; then 
    /HBpersistence/startUsrPssBss.sh
else
    /usr/bin/PSSBSSProcess -f /mnt/sss/general/pss.cfg &
fi

