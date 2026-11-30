-- vim: ts=3

BEGIN TRANSACTION;
PRAGMA auto_vacuum=1;

-- The QDB information for this database
CREATE TABLE _qdb_info_ (
   version INTEGER NOT NULL
);
INSERT INTO _qdb_info_(version) VALUES(5);


-- *******************************************************************************
-- *******************************************************************************
--	@table browse
-- The <fname>browse</fname> table defines the browsing interface for devices that 
-- are browsed. This table is in its own database, which is in a memory DB. It should
-- be placed in <fname>/dev/shmem</fname> and will be <cmd>ATTACH</cmd>ed to the 
-- MME database upon a browsing start.
-- <note>
-- The MME performs all the writes to this table; client applications should
-- have read-only access, and can join this table to other tables
-- in the MME database.
-- </note>
--
-- @field  bid          The browse ID.
-- @field  msid         The mediastore ID of the device being browsed.
-- @field  parent       The ID of the parent.
-- @field  btype        The type of browsing permitted.  This corresponds to the
--		<const>MME_BTYPE_*</const> types defined in <fname sh>mme/interface.h</fname>,
--		and is an integer combination of these values:
--			* 0 = file
--			* 1 = folder
--			* 4 = writeable
--			* 8 = not readable
-- @field  name         The title or name if the type is file; may be null if the
--						type is not a file.
-- @field  filesysname  The file system name, which can be either a directory name
--						or a file name.
-- *******************************************************************************
-- *******************************************************************************
CREATE TABLE browse(
   bid          INTEGER PRIMARY KEY AUTOINCREMENT,
   msid         INTEGER NOT NULL REFERENCES mediastores,
   parent       INTEGER NOT NULL,
   btype        INTEGER NOT NULL,
   name         TEXT,
   filesysname  TEXT NOT NULL
   );
CREATE INDEX browse_index_name ON browse (name);
CREATE INDEX browse_index_filesysname ON browse (filesysname);
CREATE INDEX browse_index_parent_filesysname ON browse (parent, filesysname);


-- *******************************************************************************
-- *******************************************************************************
--                       @table Now Playing
--	The <fname>nowplaying</fname> table holds information about the currently playing
--  or last played track for a control context. This information is maintained by 
--  the MME: your client application can query it this table, but shouldn't write to
--  it. You can query this table when your client receives a 
--  <const>MME_EVENT_TRACKCHANGE</const> event indicating that a new track is 
--	playing.  The information may be limited by the metadata available, so some fields 
--	may not contain data for every track.
-- 	<note>The MME doesn't clear this table after a track stops playing, so if there's
--	no playing track, it contains information about the last played track.</note>
--
--  @field  ccid           The ID for the control context where the track is currently playing. 	
--  @field  playing        Reserved for future use.		
--  @field  fid            The file ID (<var>fid</var>) for the track (0 if unknown).
--  @field  msid           The ID of the mediastore with the track.
--  @field  ftype          The track's file type.  See the <fname>ftype</fname> field in the 
--		                   <xref xid="#library"><fname>library</fname> table</xref>.
--  @field  copyright      The track's copyright.
--  @field  year           The track's year. 
--  @field  bitrate        The track's bitrate, in bytes per second.
--  @field  samplerate     The track's samplerate, in hertz.
--  @field  num_channels   The track's number of channels:  1=mono, 2=stereo.
--  @field  size           The track's size, in bytes.
--  @field  discnum        The track's disc number.
--  @field  tracknum       If the track is part of a collection (i.e. an album), the track's
--						   number in the collection.
--	@copied_fid			   The file ID for the copied file, placed in the 
--						   <fname>library_extra</fname> table by media copy and ripping
--						   operations. 
--  @field  filename       The filename of the track (empty string if unknown).
--  @field  artist         The track's artist.
--  @field  title          The track's title.
--  @album  album		   The track's album.
--  @field  genre          The track's genre.
--  @field  composer       The track's composer.
--  @field  conductor      The track's conductor.
--  @field  soloist        The track's soloist.
--  @field  ensemble       The track's ensemble.
--  @field  opus           The track's opus.
--  @field  category       The track's category.
--  @field  description    The track's description.

-- *******************************************************************************
-- *******************************************************************************
CREATE TABLE nowplaying (
      ccid           INTEGER PRIMARY KEY REFERENCES controlcontexts,
      playing        INTEGER DEFAULT 0 NOT NULL,
      fid            INTEGER DEFAULT 0 NOT NULL REFERENCES library,
      msid           INTEGER DEFAULT 0 NOT NULL REFERENCES mediastores,
      ftype          INTEGER DEFAULT 0 NOT NULL,
      copyright      INTEGER DEFAULT 0 NOT NULL,
      year           INTEGER DEFAULT 0 NOT NULL,
      bitrate        INTEGER DEFAULT 0 NOT NULL,
      samplerate     INTEGER DEFAULT 0 NOT NULL,
      num_channels   INTEGER DEFAULT 0 NOT NULL,
      size           INTEGER DEFAULT 0 NOT NULL,
      discnum        INTEGER DEFAULT 0 NOT NULL,
      tracknum       INTEGER DEFAULT 0 NOT NULL,
      copied_fid     INTEGER DEFAULT 0 NOT NULL,
      filename       TEXT DEFAULT '' NOT NULL,
      artist         TEXT DEFAULT '',
      title          TEXT DEFAULT '',
      album          TEXT DEFAULT '',
      genre          TEXT DEFAULT '',
      composer       TEXT DEFAULT '',
      conductor      TEXT DEFAULT '',
      soloist        TEXT DEFAULT '',
      ensemble       TEXT DEFAULT '',
      opus           TEXT DEFAULT '',
      category       TEXT DEFAULT '',
      description    TEXT DEFAULT ''
      );

COMMIT;
ÿÿÿ