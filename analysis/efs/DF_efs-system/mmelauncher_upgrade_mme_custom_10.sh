#!/bin/ksh

# Database upgrade script for AUDI-MMI-3G mme_custom

# adds a new coloum to w_copyfolders (ftype)

EXIT_OK=0
EXIT_ERROR=1

DBNAME=mme_custom
SRCVERSION=9
DSTVERSION=10

# ------------------------------------------------------------------------------------
# helper function
# ------------------------------------------------------------------------------------
createDelTables() {
         echo -n "."
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_copyfiles" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delfiles" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delplaylists" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delartists" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delalbums" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delgenres" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delcomposers" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delpictures" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delroot" > /dev/null

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_copyfiles (fid integer primary key, flag integer, size integer, folderid integer, ftype integer)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_delfiles (fid integer primary key,flag integer)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n ".";
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_delplaylists (fid integer primary key,flag integer)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_delartists (fid integer primary key,flag integer)" > /dev/null 
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_delalbums (fid integer primary key,flag integer)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_delgenres (fid integer primary key,flag integer)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_delcomposers (fid integer primary key,flag integer)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_delpictures (fid integer primary key,flag integer)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_delroot (fid integer primary key,flag integer)" > /dev/null 
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi
}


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
   createDelTables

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
ÿÿ