-- *****************
-- Optional TRIGGERS
-- *****************
---- Library Custom Triggers
--CREATE TEMP TRIGGER library_custom_insert AFTER INSERT ON library
--    BEGIN
--        INSERT INTO library_custom(fid) VALUES(NEW.fid);
--    END;
--
--CREATE TEMP TRIGGER library_custom_delete DELETE ON library
--    BEGIN
--        DELETE FROM library_custom WHERE fid=OLD.fid;
--    END;
--
---- Mediastore Custom Triggers
--CREATE TEMP TRIGGER mediastores_custom_insert AFTER INSERT ON mediastores
--    BEGIN
--        INSERT INTO mediastores_custom(msid) VALUES(NEW.msid);
--    END;
--
--CREATE TEMP TRIGGER mediastores_custom_delete DELETE ON mediastores
--    BEGIN
--        DELETE FROM mediastores_custom WHERE msid=OLD.msid;
--    END;
--
---- Playlistdata Custom Trigger
--CREATE TEMP TRIGGER playlistdata_custom_delete DELETE ON playlists
--    BEGIN
--        DELETE FROM playlistdata_custom WHERE plid=OLD.plid;
--    END;








-- *****************
-- REQUIRED TRIGGERS
-- *****************
-- Library Extra Triggers
CREATE TEMP TRIGGER library_extra_insert AFTER INSERT ON library
	BEGIN
		INSERT INTO library_extra(fid) VALUES(NEW.fid);
	END;

CREATE TEMP TRIGGER library_extra_delete DELETE ON library
	BEGIN
		DELETE FROM library_extra WHERE fid=OLD.fid;
	END;

CREATE TEMP TRIGGER trkcache_custom_insert AFTER INSERT ON library
       BEGIN
       INSERT INTO trkcache_custom(fid, msid, basepath, filename, ftype, last_sync) VALUES(NEW.fid, NEW.msid, (SELECT basepath FROM folders WHERE folderid=NEW.folderid), NEW.filename, NEW.ftype, NEW.last_sync);
       END;

CREATE TEMP TRIGGER trkcache_custom_delete DELETE ON library
       BEGIN
       DELETE FROM trkcache_custom WHERE fid=OLD.fid;
       END;

CREATE TEMP TRIGGER trkchache_custom_update AFTER UPDATE OF last_sync  ON library
       BEGIN
       UPDATE trkcache_custom SET last_sync = NEW.last_sync where fid = NEW.fid;
       END;

CREATE TEMP TRIGGER library_extra_audi_hack AFTER UPDATE OF playable ON library_extra
       WHEN OLD.playable=1 AND NEW.playable=0 AND (7 IN (SELECT slottype FROM slots WHERE path=(SELECT mountpath FROM mediastores where msid=(select msid from library WHERE fid=NEW.fid))))
       BEGIN
       UPDATE library_extra SET playable=1 WHERE fid=OLD.fid;
       END;
