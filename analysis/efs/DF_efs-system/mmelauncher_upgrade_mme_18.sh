#!/bin/ksh

# Database upgrade script for AUDI-MMI-3G mme

EXIT_OK=0
EXIT_ERROR=1

DBNAME=mme
SRCVERSION=17
DSTVERSION=18

# ------------------------------------------------------------------------------------
# helper function - perform the upgrade
# ------------------------------------------------------------------------------------
doUpgrade() {

         # delete field "totaltracks" in table "trksessions"
         # (sqlite does not support deletion of a column, must copy entire table first)
         echo -n "."
         qdbc -d$DBNAME "DROP TABLE IF EXISTS trksessions_backup" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE trksessions_backup (
            trksessionid INTEGER PRIMARY KEY AUTOINCREMENT,
            track_offset INTEGER DEFAULT 0 NOT NULL,
            saved_offset INTEGER DEFAULT 0 NOT NULL,
            savedposition INTEGER DEFAULT 0 NOT NULL,
            mode INTEGER DEFAULT 0 NOT NULL,
            random INTEGER NOT NULL DEFAULT 0,
            repeat INTEGER NOT NULL DEFAULT 0,
            tvcomplete INTEGER NOT NULL DEFAULT 0,
            statement TEXT NOT NULL)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "INSERT INTO trksessions_backup (trksessionid,track_offset,saved_offset,savedposition,mode,random,repeat,statement)
            SELECT trksessionid,track_offset,saved_offset,savedposition,mode,random,repeat,statement FROM trksessions" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         # delete table trksessions, and create it new, filling it with the data from the backup
         echo -n "."
         qdbc -d$DBNAME "DROP TABLE IF EXISTS trksessions" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE trksessions (
            trksessionid INTEGER PRIMARY KEY AUTOINCREMENT,
            track_offset INTEGER DEFAULT 0 NOT NULL,
            saved_offset INTEGER DEFAULT 0 NOT NULL,
            savedposition INTEGER DEFAULT 0 NOT NULL,
            mode INTEGER DEFAULT 0 NOT NULL,
            random INTEGER NOT NULL DEFAULT 0,
            repeat INTEGER NOT NULL DEFAULT 0,
            tvcomplete INTEGER NOT NULL DEFAULT 0,
            statement TEXT NOT NULL)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "INSERT INTO trksessions (trksessionid,track_offset,saved_offset,savedposition,mode,random,repeat,statement)
            SELECT trksessionid,track_offset,saved_offset,savedposition,mode,random,repeat,statement FROM trksessions_backup" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         # delete the backup table
         echo -n "."
         qdbc -d$DBNAME "DROP TABLE IF EXISTS trksessions_backup" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         # create new table trksessionview
         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE trksessionview(
	          sequentialid INTEGER PRIMARY KEY,
          	fid          INTEGER NOT NULL,
	          trksessionid INTEGER NOT NULL,
	          randomid     INTEGER)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "CREATE INDEX trksessionview_index_random ON trksessionview(trksessionid, randomid)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "CREATE INDEX trksessionview_index_seq    ON trksessionview(trksessionid, sequentialid)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         # delete obsolete table "playview"
         echo -n "."
         qdbc -d$DBNAME "DROP TABLE IF EXISTS playview" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         # delete obsolete table "previously_played"
         echo -n "."
         qdbc -d$DBNAME "DROP TABLE IF EXISTS previously_played" > /dev/null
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
   qdbc -d$DBNAME "UPDATE _qdb_info_ SET version=18" > /dev/null  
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