BEGIN TRANSACTION;
PRAGMA auto_vacuum=1;

-- The QDB information for this database
CREATE TABLE _qdb_info_ (
   version INTEGER NOT NULL DEFAULT 1
);
INSERT INTO _qdb_info_(version) VALUES(1);



CREATE TABLE guistate(
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      type       INTEGER,
      value      INTEGER,
      textdata   TEXT
      );

CREATE TABLE menu_viewmode(
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      type       INTEGER,
      menuname   TEXT
      );

CREATE TABLE menu_root(
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      type       INTEGER,
      requires_playing       INTEGER DEFAULT 0,
      menuname   TEXT,
      textdata   TEXT
      );

CREATE TABLE menu_menu(
      id                 INTEGER PRIMARY KEY AUTOINCREMENT,
      type               INTEGER,
      requires_playlist  INTEGER,
      requires_selected  INTEGER,
      disallowed_msid    INTEGER DEFAULT 0,
      menuname           TEXT,
      textdata           TEXT
      );
CREATE TABLE menu_audiosettings(
      id                 INTEGER PRIMARY KEY AUTOINCREMENT,
      type               INTEGER,
      menuname           TEXT,
      textdata           TEXT
      );

CREATE TABLE selectedfiles(
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      fid        INTEGER
      );

CREATE TABLE playing(
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      fid        INTEGER,
      position   INTEGER
      );
-- Japanese Language:
--INSERT INTO menu_viewmode(menuname, type) VALUES('ライブラリ', 301);
--INSERT INTO menu_viewmode(menuname, type) VALUES('参照', 300);
--
--INSERT INTO menu_root(menuname,type) VALUES('すべて', 9);
--INSERT INTO menu_root(menuname,type) VALUES('再生リスト', 6);
--INSERT INTO menu_root(menuname,type) VALUES('ビデオ', 10);
--INSERT INTO menu_root(menuname,type) VALUES('Pictures', 12);
--INSERT INTO menu_root(menuname,type) VALUES('アーティスト', 1);
--INSERT INTO menu_root(menuname,type) VALUES('アルバム', 2);
--INSERT INTO menu_root(menuname,type) VALUES('ジャンル', 4);
--INSERT INTO menu_root(menuname,type) VALUES('作曲家', 3);
--INSERT INTO menu_root(menuname,type,requires_playing) 
--   VALUES('再生中', 201, 1);
--
--INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
--   VALUES("オーディオ設定", 100, 0, 0);
--INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected, disallowed_msid) 
--   VALUES("ハードドライブへコピー", 101, 0, 0, 1);
--INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
--   VALUES("再生リストを削除", 111, 1, 0);
--INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
--   VALUES("再生リストを作成", 110, 0, 0);
--INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
--   VALUES("再生リストに追加", 102, 0, 0);
--INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
--   VALUES("再生リストから削除", 103, 1, 1);
--INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
--   VALUES("すべて選択", 104, 0, 0);
--
--INSERT INTO menu_audiosettings(menuname, type) VALUES("低音", 106);
--INSERT INTO menu_audiosettings(menuname, type) VALUES("高音", 107);
--INSERT INTO menu_audiosettings(menuname, type) VALUES("フェード", 108);
--INSERT INTO menu_audiosettings(menuname, type) VALUES("バランス", 109);

-- English Language:
INSERT INTO menu_viewmode(menuname, type) VALUES('Library', 301);
INSERT INTO menu_viewmode(menuname, type) VALUES('Browse', 300);

INSERT INTO menu_root(menuname,type) VALUES('All', 9);
INSERT INTO menu_root(menuname,type) VALUES('Playlists', 6);
INSERT INTO menu_root(menuname,type) VALUES('Videos', 10);
INSERT INTO menu_root(menuname,type) VALUES('Pictures', 12);
INSERT INTO menu_root(menuname,type) VALUES('Artists', 1);
INSERT INTO menu_root(menuname,type) VALUES('Albums', 2);
INSERT INTO menu_root(menuname,type) VALUES('Genres', 4);
INSERT INTO menu_root(menuname,type) VALUES('Composers', 3);
INSERT INTO menu_root(menuname,type,requires_playing) 
   VALUES('Now Playing', 201, 1);

INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
   VALUES("Audio Settings", 100, 0, 0);
INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected, disallowed_msid) 
   VALUES("Copy To Harddrive", 101, 0, 0, 1);
INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
   VALUES("Delete Playlist", 111, 1, 0);
INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
   VALUES("Create Playlist", 110, 0, 0);
INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
   VALUES("Add to Playlist", 102, 0, 0);
INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
   VALUES("Remove from Playlist", 103, 1, 1);
INSERT INTO menu_menu(menuname,type, requires_playlist, requires_selected) 
   VALUES("Select All", 104, 0, 0);

   INSERT INTO menu_audiosettings(menuname, type) VALUES("Bass", 106);
   INSERT INTO menu_audiosettings(menuname, type) VALUES("Treble", 107);
   INSERT INTO menu_audiosettings(menuname, type) VALUES("Fade", 108);
   INSERT INTO menu_audiosettings(menuname, type) VALUES("Balance", 109);

   -- Set mediastore to the harddrive
   INSERT INTO guistate(type, value, textdata) VALUES(7,1,"/media/drive");

COMMIT;
�