BEGIN TRANSACTION;

PRAGMA auto_vacuum = 1;

-- The QDB information for this database
CREATE TABLE _qdb_info_ (
   version INTEGER NOT NULL
);
INSERT INTO _qdb_info_(version) VALUES(8);


-- *******************************************************************************
-- *******************************************************************************
--                       @table Folders
-- The <fname>folders</fname> table stores the path of files found on mediastores and can be used
-- to hierarchically find or browse folders.
--
-- @field folderid    The folder ID for the folder.
-- @field msid        The mediastore to which the folder belongs.
-- @field parentid    The parent folder for this folder.  Set to 0 if there is no
--					  parent folder.
-- @field foldername  The name of the folder (for example, <fname>Rolling Stones</fname>).
-- @field basepath    The full path of the folder  (for example,
--                    <fname>Music/Rolling Stones</fname>).
-- @field synced      If this field is set to 1, the folder has been synchronized
--					  during the first synchronization pass.
-- @field last_sync   Reserved for the time (in nanoseconds from the reference) of
--                    the last synchronization attempt on the mediastore.
-- @field inode       Optional. The inode for the associated file.
-- @field seen        A flag to indicate if the folder was seen or not seen
--					  during synchronization.
-- @filecount		  The number of files in the folder.
-- @foldercount		  The number of subfolders in the folder.
-- @foldersize		  The size of the folder, in bytes.
-- @signature		  For internal use only.
-- *******************************************************************************
-- *******************************************************************************
CREATE TABLE folders (
   folderid          INTEGER PRIMARY KEY AUTOINCREMENT,
   msid              INTEGER REFERENCES mediastores,
   parentid          INTEGER DEFAULT 0 NOT NULL,
   synced            INTEGER DEFAULT 0 NOT NULL,
   seen              INTEGER DEFAULT 1 NOT NULL,
   filecount         INTEGER DEFAULT 0 NOT NULL,
   foldercount       INTEGER DEFAULT 0 NOT NULL,
   foldersize        INTEGER DEFAULT 0 NOT NULL,
   last_sync         INTEGER DEFAULT 0 NOT NULL,
   inode             INTEGER DEFAULT 0 NOT NULL,
   foldername        TEXT NOT NULL,
   basepath          TEXT NOT NULL,
   signature         TEXT
);

-- *******************************************************************************
-- *******************************************************************************
--                       @table Library
--  The <fname>library</fname> table defines the media library used by the MME.
--  Each entry in this table is a media track, which you can use to build track
--  sessions and playlists.
--  <p>
--  The <fname>library</fname> is managed by the MME, so you don't need to customize
--  it.
--
--  @field fid              The file ID (<var>fid</var>) for the media track.
--  @field msid             The mediastore that this track is stored on.
--  @field folderid         The path in the mediastore where the track is located.
--  @field filename         The file name of the media track.
--  @field ftype            The type of the media track, which corresponds to the
--		<const>FTYPE_*</const> types defined in <fname sh>mme/meinterface.h</fname>:
--								* 0 = unknown
--								* 1 = audio
--								* 2 = video
--								* 3 = audio and video
--								* 4 = photo
--  @field accurate         Indicates if the metadata for the track is known to be
--							accurate.
--  @field last_sync        The time (in nanoseconds from the reference) of the
--                          last metadata synchronization attempt for the track.
--  @field copyright        The copyright year of the track.
--  @field seen             Indicates that the track has been identified on the mediastore.
--  @field artist_id        The ID of the track artist.
--  @field title            The track title.
--  @field album_id         The ID of the track album.
--  @field genre_id         The ID of the track genre.
--  @field year             The year of the track.
--  @field size             The size of the track, in bytes.
--  @field category_id      The ID of the track category.
--  @field composer_id      The ID of the track composer.
--  @field discnum          The disc number of the content.  This field is useful for box sets.
--  @field titlenum         The title/group number of the CDDA/DVDV/DVDA.
--  @field tracknum         The track/chapter number of the CDDA/DVDV/DVDA.
--  @field description      An arbitrary text description of the track.
--  @field date_added       The date the track entry was added to the <fname>library</fname>
--							table.
--  @field date_modified    The date the track entry was modified in the <fname>library</fname>
--							table.
--  @field bitrate          The track bitrate.
--  @field audio_index      The audio index of the track on the DVD.
--  @field format           The format of the track, as defined by the
--							<xref xid="api/mme_format.html"><const>MME_FORMAT_*</const></xref> values.
--  @field num_channels     The number of audio channels on the track.
--  @field language_id      The ID of the track language.
--  @field samplerate       The sampling rate, in hertz, of the audio stream.
--  @field conductor_id     The ID of the track conductor.
--  @field soloist_id       The ID of the track soloist.
--  @field ensemble_id      The ID of the track ensemble.
--  @field opus_id          The ID of the track opus.
--  @field protected        Indicates if there is DRM on the track
--  @field inode            Optional. The inode for the associated file.
-- *******************************************************************************
-- *******************************************************************************
CREATE TABLE library (
      fid              INTEGER PRIMARY KEY AUTOINCREMENT,
      msid             INTEGER DEFAULT 0 NOT NULL REFERENCES mediastores,
      folderid         INTEGER DEFAULT 0 NOT NULL REFERENCES folders,
      ftype            INTEGER DEFAULT 0 NOT NULL,
      accurate         INTEGER DEFAULT 0 NOT NULL,
      last_sync        INTEGER DEFAULT 0 NOT NULL,
      copyright        INTEGER DEFAULT 0 NOT NULL,
      seen             INTEGER DEFAULT 1 NOT NULL,
      artist_id        INTEGER DEFAULT 1 NOT NULL REFERENCES library_artists,
      album_id         INTEGER DEFAULT 1 NOT NULL REFERENCES library_albums,
      genre_id         INTEGER DEFAULT 1 NOT NULL REFERENCES library_genres,
      year             INTEGER DEFAULT 0 NOT NULL,
      size             INTEGER DEFAULT 0 NOT NULL,
      category_id      INTEGER DEFAULT 1 NOT NULL REFERENCES library_categories,
      composer_id      INTEGER DEFAULT 1 NOT NULL REFERENCES library_composers,
      discnum          INTEGER DEFAULT 0 NOT NULL,
      titlenum         INTEGER DEFAULT 0 NOT NULL,
      tracknum         INTEGER DEFAULT 0 NOT NULL,
      date_added       INTEGER DEFAULT 0 NOT NULL,
      date_modified    INTEGER DEFAULT 0 NOT NULL,
      bitrate          INTEGER DEFAULT 0 NOT NULL,
      audio_index      INTEGER DEFAULT 0 NOT NULL,
      format           INTEGER DEFAULT 0 NOT NULL,
      num_channels     INTEGER DEFAULT 0 NOT NULL,
      language_id      INTEGER DEFAULT 1 NOT NULL REFERENCES library_languages,
      samplerate       INTEGER DEFAULT 0 NOT NULL,
      conductor_id     INTEGER DEFAULT 1 NOT NULL REFERENCES library_conductors,
      soloist_id       INTEGER DEFAULT 1 NOT NULL REFERENCES library_soloists,
      ensemble_id      INTEGER DEFAULT 1 NOT NULL REFERENCES library_ensembles,
      opus_id          INTEGER DEFAULT 1 NOT NULL REFERENCES library_opus,
      protected        INTEGER DEFAULT 0 NOT NULL,
      inode            INTEGER DEFAULT 0 NOT NULL,
      description      TEXT DEFAULT '' NOT NULL,
      title            TEXT DEFAULT NULL,
      filename         TEXT DEFAULT '' NOT NULL
      );

CREATE TABLE library_genres (
      genre_id         INTEGER PRIMARY KEY AUTOINCREMENT,
      genre            TEXT UNIQUE
      );
CREATE TABLE library_artists (
      artist_id        INTEGER PRIMARY KEY AUTOINCREMENT,
      artist           TEXT UNIQUE
      );
CREATE TABLE library_albums (
      album_id         INTEGER PRIMARY KEY AUTOINCREMENT,
      album            TEXT UNIQUE
      );
CREATE TABLE library_composers (
      composer_id         INTEGER PRIMARY KEY AUTOINCREMENT,
      composer            TEXT UNIQUE
      );
CREATE TABLE library_conductors (
      conductor_id         INTEGER PRIMARY KEY AUTOINCREMENT,
      conductor            TEXT UNIQUE
      );
CREATE TABLE library_soloists (
      soloist_id         INTEGER PRIMARY KEY AUTOINCREMENT,
      soloist            TEXT UNIQUE
      );
CREATE TABLE library_ensembles (
      ensemble_id         INTEGER PRIMARY KEY AUTOINCREMENT,
      ensemble            TEXT UNIQUE
      );
CREATE TABLE library_opus (
      opus_id         INTEGER PRIMARY KEY AUTOINCREMENT,
      opus            TEXT UNIQUE
      );
CREATE TABLE library_categories (
      category_id         INTEGER PRIMARY KEY AUTOINCREMENT,
      category            TEXT UNIQUE
      );
CREATE TABLE library_languages (
      language_id         INTEGER PRIMARY KEY AUTOINCREMENT,
      language            TEXT UNIQUE
      );

-- *******************************************************************************
-- *******************************************************************************
--                         @table playlistdata
-- The <fname>playlistdata</fname> table is available for storing any linear created
-- playlists.  They can be selected using the <quote>statement</quote> from the
-- <fname>playlists</fname> table.
--
-- @field plid          The ID of the playlist to which this track belongs.
-- @field fid           The track file ID (<var>fid</var>).
-- @field oid           An order identifier.  This can be used to assign an arbitrary
--		order to the playlist using the SQL <const>ORDER BY</const> clause.
-- *******************************************************************************
-- *******************************************************************************
CREATE TABLE playlistdata (
      oid           INTEGER PRIMARY KEY AUTOINCREMENT,
      plid          INTEGER NOT NULL REFERENCES playlists,
      fid           INTEGER NOT NULL REFERENCES library,
      msid          INTEGER NOT NULL REFERENCES mediastores
      );

-- *******************************************************************************
-- *******************************************************************************
--                                 INDEXES
--
-- Below are examples of indexes. You should remove indexes that you do not use,
-- and add indexes that you do use. Performance can be greatly increased when
-- reading from tables if the columns that are being used for <const>WHERE</const>
-- and <const>ORDER BY</const> have indexes.  <const>PRIMARY KEY</const> columns
-- do not need an index created on them.
-- *******************************************************************************
-- *******************************************************************************
CREATE INDEX library_index_title ON library(title);
CREATE INDEX library_index_msid ON library(msid);
CREATE INDEX library_index_filename ON library(filename);
CREATE INDEX library_index_artist_id ON library(artist_id);
CREATE INDEX library_index_album_id ON library(album_id);
CREATE INDEX library_index_genre_id ON library(genre_id);
CREATE INDEX library_index_last_sync ON library(last_sync);
CREATE INDEX library_artists_index ON library_artists(artist);
CREATE INDEX library_genres_index ON library_genres(genre);
CREATE INDEX library_albums_index ON library_albums(album);

CREATE INDEX playlistdata_plid_fid_index ON playlistdata(plid, fid);
CREATE INDEX playlistdata_msid_fid_index ON playlistdata(msid, fid);

CREATE INDEX folders_index_msid ON folders(msid);
CREATE INDEX folders_index_parentid ON folders(parentid);
CREATE INDEX folders_index_foldername ON folders(foldername);
CREATE INDEX folders_index_basepath ON folders(basepath);

CREATE INDEX library_index_artistAlbumGenre ON library(artist_id,album_id,genre_id);

COMMIT;
