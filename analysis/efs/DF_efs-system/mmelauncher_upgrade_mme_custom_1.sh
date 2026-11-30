#!/bin/ksh

# Database upgrade script for AUDI-MMI-3G mme_custom

EXIT_OK=0
EXIT_ERROR=1

DBNAME=mme_custom
SRCVERSION=0
DSTVERSION=1

# ------------------------------------------------------------------------------------
# perform database upgrades for the 'mme_custom' database
# ------------------------------------------------------------------------------------
echo -n "Upgrading $DBNAME ($SRCVERSION->$DSTVERSION)..."

# Checking version of mme_custom requires special handling since the version field is not always present
result=`qdbc -d$DBNAME "SELECT version FROM _qdb_info_"`
if [[ $? -eq 0 ]] ; then
   IFS="|"
   set -- $result > /dev/null
   if [[ $2 != "" ]] ; then
      dbCurrentMME_CUSTOM=$2
   else
      dbCurrentMME_CUSTOM=0
   fi
else
   dbCurrentMME_CUSTOM=0
fi

if [[ $dbCurrentMME_CUSTOM -ne $SRCVERSION ]] ; then
   echo -n "ERROR! Expected version $SRCVERSION - "
   upgradeFailed=1
else

# ////////////////////////// UPGRADE START ////////////////////////////////
   qdbc -d$DBNAME "DROP TABLE IF EXISTS _qdb_info_" > /dev/null
   if [[ $? -ne 0 ]] ; then
      upgradeFailed=1
   fi

   qdbc -d$DBNAME "CREATE TABLE _qdb_info_ ( version INTEGER NOT NULL )" > /dev/null
   if [[ $? -ne 0 ]] ; then
      upgradeFailed=1
   fi

   # set the version number
   qdbc -d$DBNAME "INSERT INTO _qdb_info_(version) VALUES($DSTVERSION)" > /dev/null 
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
ÿÿÿ