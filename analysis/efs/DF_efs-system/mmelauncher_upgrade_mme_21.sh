#!/bin/ksh

# Database upgrade script for AUDI-MMI-3G mme

EXIT_OK=0
EXIT_ERROR=1

DBNAME=mme
SRCVERSION=20
DSTVERSION=21

# ------------------------------------------------------------------------------------
# helper function - perform the upgrade
# ------------------------------------------------------------------------------------
doUpgrade() {
         # the table mme::slots got a new index ("important for trkcache query"): 
         
         echo -n "."
         qdbc -d$DBNAME "CREATE INDEX IF NOT EXISTS slots_msid_index ON slots(msid)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi
}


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

   doUpgrade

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
ÿ