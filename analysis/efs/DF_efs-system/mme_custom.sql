BEGIN;

PRAGMA auto_vacuum = 1;


--
-- This file is owned by the integrator.  It can be customized in any way, and written or read in any way.
-- The MME itself does not use anything in the file.  It is maintained purely by having the triggers create
-- and delete rows as the master tables have theirs inserted and deleted.
--
-- As there is no dependency from the MME on this file and it's contents, triggers can be created to handle
-- updates also.
--

-- *******************************************************************************
-- *******************************************************************************
--                       @table _qdb_info_
-- The QDB information for this database
-- *******************************************************************************
-- *******************************************************************************
CREATE TABLE _qdb_info_ (
   version INTEGER NOT NULL
);
INSERT INTO _qdb_info_(version) VALUES(18);


-- *******************************************************************************
-- *******************************************************************************
--                       @table mediastores_custom
-- This table is an optional extension to the mediastores table.  There should be
-- an msid column so that it can be joined with the library table where msid=msid.
--
-- Triggers should exist so that when a row is added to the mediastores table it is
-- added to this table.  If it is removed from the mediastores table it is removed
-- from this table.
-- *******************************************************************************
-- *******************************************************************************
CREATE TABLE mediastores_custom (
    msid            INTEGER PRIMARY KEY
);


-- *******************************************************************************
-- *******************************************************************************
--                       @table library_custom
-- This table is an optional extension to the library table.  There should be a
-- fid column so that it can be joined with the library table fid=fid adding these
-- columns to the main library table.
--
-- Some examples of columns that could be added are rating and skip_count.  Any
-- user columns however can be added.
--
-- Triggers should exist so that when a row is added to the library table it is
-- added to this table.  If it is removed from the library table it is removed
-- from this table.
-- *******************************************************************************
-- *******************************************************************************
CREATE TABLE library_custom (
    fid             INTEGER PRIMARY KEY
--  rating          INTEGER,
--  skip_count      INTEGER,
);

-- *******************************************************************************
-- *******************************************************************************
--                       @table playlistdata_custom
-- This example table is here to support application created playlists.  It has
-- the same fields as the playlistdata table.
--   
-- See the syntax of the playlistdata table for documentation on this table and
-- how it can be used.
-- *******************************************************************************
-- *******************************************************************************
CREATE TABLE playlistdata_custom(
      plid          INTEGER NOT NULL REFERENCES playlists,
      fid           INTEGER NOT NULL REFERENCES library,
      msid          INTEGER NOT NULL REFERENCES mediastores,
      oid           INTEGER PRIMARY KEY AUTOINCREMENT -- Order identifier
);

CREATE TABLE trkcache_custom (
    fid             INTEGER PRIMARY KEY,
    ftype           INTEGER NOT NULL,
    msid            INTEGER NOT NULL,
    basepath        TEXT NOT NULL,
    filename        TEXT NOT NULL,
    last_sync       INTEGER NOT NULL
);

CREATE INDEX trkcache_custom_index ON trkcache_custom(ftype,basepath,filename);


CREATE TABLE timestamp_custom (
       nr           INTEGER PRIMARY KEY AUTOINCREMENT,
       maxtimestamp INTEGER 
);

-- *******************************************************************************
-- *******************************************************************************
--                      @table timestamp_custom
-- *******************************************************************************
-- *******************************************************************************
INSERT INTO timestamp_custom (nr,maxtimestamp) VALUES (1, -1);
INSERT INTO timestamp_custom (nr,maxtimestamp) VALUES (2, -1);

-- *******************************************************************************
-- *******************************************************************************
--                       @table w_dblViewTemp
-- *******************************************************************************
-- *******************************************************************************
CREATE TABLE w_dblViewTemp (
id INTEGER PRIMARY KEY AUTOINCREMENT,
level INTEGER DEFAULT 0,
contentType INTEGER DEFAULT -1,
dispString TEXT
);

INSERT INTO w_dblViewTemp(level,dispString) VALUES ( -1, '');
INSERT INTO w_dblViewTemp(level,dispString) VALUES ( -2, 'filterCriteria.playlists');
INSERT INTO w_dblViewTemp(level,dispString) VALUES (  0, 'filterCriteria.artists');
INSERT INTO w_dblViewTemp(level,dispString) VALUES (  0, 'filterCriteria.albums');
INSERT INTO w_dblViewTemp(level,dispString) VALUES (  0, 'filterCriteria.songs');
INSERT INTO w_dblViewTemp(level,dispString) VALUES (  0, 'filterCriteria.genres');
INSERT INTO w_dblViewTemp(level,dispString) VALUES ( -2, 'filterCriteria.composers');
INSERT INTO w_dblViewTemp(level,dispString) VALUES ( -2, 'filterCriteria.videos');
INSERT INTO w_dblViewTemp(level,dispString) VALUES ( -2, 'filterCriteria.pictures');
INSERT INTO w_dblViewTemp(level,dispString) VALUES ( -2, 'filterCriteria.voicememos');
INSERT INTO w_dblViewTemp(level,dispString) VALUES (  1, 'filterCriteria.albums');
INSERT INTO w_dblViewTemp(level,dispString) VALUES (  2, 'filterCriteria.tracks');
INSERT INTO w_dblViewTemp(level,dispString) VALUES (  1, 'filterCriteria.artists');
INSERT INTO w_dblViewTemp(level,dispString) VALUES (  1, 'filterCriteria.genres');
INSERT INTO w_dblViewTemp(level,dispString) VALUES (  2, 'filterCriteria.albums');
INSERT INTO w_dblViewTemp(level,dispString) VALUES (  3, 'filterCriteria.tracks');


-- *******************************************************************************
-- *******************************************************************************
--                       @table several snapshot tables
-- *******************************************************************************
-- *******************************************************************************
CREATE TABLE w_availableArtistsView (
id INTEGER PRIMARY KEY AUTOINCREMENT,
artistId INTEGER REFERENCES library_artists,
albumId INTEGER REFERENCES library_albums,
mId INTEGER,
offset INTEGER,
pos INTEGER DEFAULT 0
);

CREATE INDEX w_availableArtistsIndex ON w_availableArtistsView(artistId);

CREATE TRIGGER w_availableArtistsTrigger AFTER INSERT ON w_availableArtistsView 
       BEGIN
       UPDATE w_availableArtistsView SET pos=ifnull((select ifnull(
       CASE WHEN offset != new.offset THEN 1 ELSE
       CASE WHEN artistId != NEW.artistId THEN pos+1 ELSE pos END END ,1) from w_availableArtistsView where id=NEW.id-1),1) WHERE id=NEW.id;
       END;     


CREATE TABLE w_availableAlbumsView (
id INTEGER PRIMARY KEY AUTOINCREMENT,
albumId INTEGER REFERENCES library_albums,
mId INTEGER,
offset INTEGER
);

CREATE TABLE w_availableGenresView (
id INTEGER PRIMARY KEY AUTOINCREMENT,
genreId INTEGER REFERENCES library_genres,
artistId INTEGER REFERENCES library_artists,
albumId INTEGER REFERENCES library_albums,
mId INTEGER,
offset INTEGER,
pos1 INTEGER DEFAULT 0,
pos2 INTEGER DEFAULT 0
);

CREATE INDEX w_availableGenresIndex ON w_availableGenresView(genreId);
CREATE INDEX w_availableGenresIndex2 ON w_availableGenresView(artistId);

CREATE TRIGGER w_availableGenresTrigger1 AFTER INSERT ON w_availableGenresView 
       BEGIN
       UPDATE w_availableGenresView SET pos1=ifnull((select ifnull(
       CASE WHEN offset != new.offset THEN 1 ELSE
       CASE WHEN genreId != NEW.genreId THEN pos1+1 ELSE pos1 END END ,1) from w_availableGenresView where id=NEW.id-1),1) WHERE id=NEW.id;
       END;     

CREATE TRIGGER w_availableGenresTrigger2 AFTER INSERT ON w_availableGenresView 
       BEGIN
       UPDATE w_availableGenresView SET pos2=ifnull((select ifnull(
       CASE WHEN offset != new.offset THEN 1 ELSE
       CASE WHEN genreId != NEW.genreId THEN 1 ELSE
       CASE WHEN artistId != NEW.artistId THEN pos2+1 ELSE pos2 END END END ,1) from w_availableGenresView where id=NEW.id-1),1) WHERE id=NEW.id;
       END;     

CREATE TABLE w_availablePlaylistsView (
id INTEGER PRIMARY KEY AUTOINCREMENT,
refId INTEGER REFERENCES library_playlists,
mId INTEGER,
offset INTEGER
);

CREATE TABLE w_availableSongsView (
id INTEGER PRIMARY KEY AUTOINCREMENT,
refId INTEGER REFERENCES fid,
offset INTEGER
);

CREATE TABLE w_availableComposersView (
id INTEGER PRIMARY KEY AUTOINCREMENT,
composerId INTEGER REFERENCES library_composers,
albumId INTEGER REFERENCES library_albums,
mId INTEGER,
offset INTEGER
);

CREATE TABLE w_availableMoviesView (
id INTEGER PRIMARY KEY AUTOINCREMENT,
refId INTEGER REFERENCES fid,
offset INTEGER
);

CREATE TABLE w_availablePicturesView (
id INTEGER PRIMARY KEY AUTOINCREMENT,
refId INTEGER REFERENCES fid,
offset INTEGER
);

CREATE TABLE w_availableVoicememosView (
id INTEGER PRIMARY KEY AUTOINCREMENT,
refId INTEGER REFERENCES fid,
offset INTEGER
);

CREATE TABLE w_availableArtistAlbumTracksView (
sFid INTEGER,
tNum INTEGER
);
CREATE INDEX w_availableArtistAlbumTracksViewIndex ON w_availableArtistAlbumTracksView(sFid);

CREATE TABLE w_availableAlbumTracksView (
sFid INTEGER,
tNum INTEGER
);
CREATE INDEX w_availableAlbumTracksViewIndex ON w_availableAlbumTracksView(sFid);

CREATE TABLE w_availableGenreArtistAlbumTracksView (
sFid INTEGER,
tNum INTEGER
);
CREATE INDEX w_availableGenreArtistAlbumTracksViewIndex ON w_availableGenreArtistAlbumTracksView(sFid);

CREATE TABLE w_copyfiles (
fid integer primary key, 
flag integer, 
size integer, 
folderid integer,
ftype integer
);

CREATE TABLE w_copyfolders (
fid integer primary key, 
flag integer, 
parentid integer,
ftype integer
);

CREATE TABLE w_delfiles (
fid INTEGER primary key, 
genreId INTEGER REFERENCES library_genres, 
artistId INTEGER REFERENCES library_artists, 
albumId INTEGER REFERENCES library_albums, 
composerId INTEGER REFERENCES library_composers, 
ftype INTEGER, 
flag INTEGER
);

CREATE TABLE w_delplaylists (
fid integer primary key,
flag integer
);

CREATE TABLE w_delpictures (
fid integer primary key,
flag integer
);

COMMIT;
ÿÿ