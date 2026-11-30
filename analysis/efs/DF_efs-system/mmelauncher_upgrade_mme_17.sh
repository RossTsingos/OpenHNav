#!/bin/ksh

# Database upgrade script for AUDI-MMI-3G mme

EXIT_OK=0
EXIT_ERROR=1

DBNAME=mme
SRCVERSION=16
DSTVERSION=17

# ------------------------------------------------------------------------------------
# perform database upgrades for the 'mme' database
# ------------------------------------------------------------------------------------
echo -n "Upgrading $DBNAME ($SRCVERSION->$DSTVERSION)..."

# Check version of mme
result=`qdbc -d$DBNAME "SELECT version FROM _qdb_info_"`
if [[ $? -eq 0 ]] ; then
   IFS="|"
   set -- $result > /dev/null
   if [[ $2 != "" ]] ; then
      dbCurrentVersion=$2
   else
      dbCurrentVersion=0
   fi
else
   dbCurrentVersion=0
fi

if [[ $dbCurrentVersion -ne $SRCVERSION ]] ; then
   echo -n "ERROR! Expected version $SRCVERSION - "
   upgradeFailed=1
else

# ////////////////////////// UPGRADE START ////////////////////////////////
   # set the version number
   qdbc -d$DBNAME "UPDATE _qdb_info_ SET version=$DSTVERSION" > /dev/null  
   if [[ $? -ne 0 ]] ; then
      upgradeFailed=1
   fi
# ////////////////////////// UPGRADE END //////////////////////////////////

fi
      
if [[ $upgradeFailed -eq 0 ]] ; then
   echo "Done!"
   exit $EXIT_OK
else 
   echo "Upgrade failed!"
   exit $EXIT_ERROR
fi
