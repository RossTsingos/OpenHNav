#!/bin/ksh

# Database upgrade script for AUDI-MMI-3G mme_custom

# adds a new columns to w_delfiles; w_delartists, w_delgenres, w_delalbums, w_composers, w_delroot - not used anymore

EXIT_OK=0
EXIT_ERROR=1

DBNAME=mme_custom
SRCVERSION=12
DSTVERSION=13

# ------------------------------------------------------------------------------------
# helper function
# ------------------------------------------------------------------------------------
recreateDelTables() {
         echo -n "."
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delfiles" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delartists" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delalbums" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delgenres" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delcomposers" > /dev/null
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_delroot" > /dev/null

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_delfiles (fid INTEGER primary key, genreId INTEGER REFERENCES library_genres, artistId INTEGER REFERENCES library_artists, albumId INTEGER REFERENCES library_albums, composerId INTEGER REFERENCES library_composers, ftype INTEGER, flag INTEGER)" > /dev/null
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
   recreateDelTables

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
