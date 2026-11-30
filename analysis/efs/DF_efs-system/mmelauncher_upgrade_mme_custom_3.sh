#!/bin/ksh

# Database upgrade script for AUDI-MMI-3G mme_custom

# version 3 was introduced because some targets were flashed with an early
# edition of version were the "w_" tables were not generated properly
# hence, force an upgrade to version 3, and recreate the tables again

EXIT_OK=0
EXIT_ERROR=1

DBNAME=mme_custom
SRCVERSION=2
DSTVERSION=3

# ------------------------------------------------------------------------------------
# helper function - recreate "w_ tables"
# ------------------------------------------------------------------------------------
recreateWtables() {
         echo -n "."
         qdbc -d$DBNAME "DROP TABLE IF EXISTS w_dblViewTemp" > /dev/null

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_dblViewTemp (id INTEGER PRIMARY KEY AUTOINCREMENT,level INTEGER DEFAULT 0,contentType INTEGER DEFAULT -1,dispString TEXT)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi

         echo -n "."
         qdbc -d$DBNAME "INSERT INTO w_dblViewTemp(level,dispString) VALUES ( -1, '');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  0, 'filterCriteria.playlists');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  0, 'filterCriteria.artists');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  0, 'filterCriteria.albums');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  0, 'filterCriteria.songs');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  0, 'filterCriteria.genres');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES ( -2, 'filterCriteria.composers');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  0, 'filterCriteria.videos');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES ( -2, 'filterCriteria.pictures');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES ( -2, 'filterCriteria.voicememos');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  1, 'filterCriteria.albums');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  2, 'filterCriteria.tracks');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  1, 'filterCriteria.artists');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  1, 'filterCriteria.genres');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  2, 'filterCriteria.albums');
                            INSERT INTO w_dblViewTemp(level,dispString) VALUES (  3, 'filterCriteria.tracks')" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi         

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_availableArtistsView (id INTEGER PRIMARY KEY AUTOINCREMENT,artistId INTEGER REFERENCES library_artists,albumId INTEGER REFERENCES library_albums,mId INTEGER,offset INTEGER)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi         

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_availableAlbumsView (id INTEGER PRIMARY KEY AUTOINCREMENT,albumId INTEGER REFERENCES library_albums,mId INTEGER,offset INTEGER)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi         

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_availableGenresView (id INTEGER PRIMARY KEY AUTOINCREMENT,genreId INTEGER REFERENCES library_genres,artistId INTEGER REFERENCES library_artists,albumId INTEGER REFERENCES library_albums,mId INTEGER,offset INTEGER)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi         

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_availablePlaylistsView (id INTEGER PRIMARY KEY AUTOINCREMENT,refId INTEGER REFERENCES library_playlists,mId INTEGER,offset INTEGER)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi         

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_availableSongsView (id INTEGER PRIMARY KEY AUTOINCREMENT,refId INTEGER REFERENCES fid,offset INTEGER)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi         

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_availableComposersView (id INTEGER PRIMARY KEY AUTOINCREMENT,composerId INTEGER REFERENCES library_composers,albumId INTEGER REFERENCES library_albums,mId INTEGER,offset INTEGER)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi         

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_availableMoviesView (id INTEGER PRIMARY KEY AUTOINCREMENT,refId INTEGER REFERENCES fid,offset INTEGER)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi         

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_availablePicturesView (id INTEGER PRIMARY KEY AUTOINCREMENT,refId INTEGER REFERENCES fid,offset INTEGER)" > /dev/null
         if [[ $? -ne 0 ]] ; then
            upgradeFailed=1
            return
         fi         

         echo -n "."
         qdbc -d$DBNAME "CREATE TABLE IF NOT EXISTS w_availableVoicememosView (id INTEGER PRIMARY KEY AUTOINCREMENT,refId INTEGER REFERENCES fid,offset INTEGER)" > /dev/null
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
   recreateWtables      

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