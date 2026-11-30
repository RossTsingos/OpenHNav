BEGIN TRANSACTION;


-- *******************************************************************************
-- *******************************************************************************
--                    CUSTOMER CONFIGURABLE DEFAULT DATA
-- *******************************************************************************
-- *******************************************************************************


-- ===============================================================================
--      Multizone Playback Configuration
-- ===============================================================================
-- This example configures one output device in one zone, for one control context
INSERT INTO outputdevices(type, permanent, name, devicepath) VALUES(1, 1, 'defaultoutput', 'mixer:DSPOUT_TDM1_51_SAD');
--INSERT INTO outputdevices(type, permanent, name, devicepath) VALUES(1, 1, 'output_2channel', 'mixer:DSPOUT_TDM1_20_SAD');
INSERT INTO zones(zoneid, name) SELECT 1, 'defaultzone';
INSERT INTO zoneoutputs(zoneid, outputdeviceid) SELECT 1, outputdeviceid FROM outputdevices WHERE name='defaultoutput';
--INSERT INTO zoneoutputs(zoneid, outputdeviceid) SELECT 1, outputdeviceid FROM outputdevices WHERE name='output_2channel';
INSERT INTO renderers(path) VALUES('/dev/io-media');
INSERT INTO controlcontexts(zoneid, rendid, name) VALUES( 1, 1, 'default' );

-- Example shows two output devices, one attached to zone 1
--INSERT INTO outputdevices(type, permanent, name, devicepath) VALUES(1, 1, 'output1', '/dev/snd/pcmC0D0p');
--INSERT INTO outputdevices(type, permanent, name, devicepath) VALUES(1, 1, 'output2', '/dev/snd/pcmC0D1p');
--INSERT INTO zones(zoneid, name) SELECT 1, 'defaultzone';
--INSERT INTO zoneoutputs(zoneid, outputdeviceid) SELECT 1, outputdeviceid FROM outputdevices WHERE name='output1';
--INSERT INTO zoneoutputs(zoneid, outputdeviceid) SELECT 1, outputdeviceid FROM outputdevices WHERE name='output2';
--INSERT INTO renderers(path) VALUES('/dev/io-media');
--INSERT INTO controlcontexts(zoneid, rendid, name) VALUES( 1, 1, 'default' );

-- Multizone configuration example.  Two CC's, two Zones, one output device each
-- One io-media for both:
--INSERT INTO renderers(path) VALUES('/dev/io-media');

-- zone1:
--INSERT INTO outputdevices(type, permanent, name, devicepath) VALUES(1, 1, 'output1', '/dev/snd/pcmC0D1p');
--INSERT INTO zones(zoneid, name) SELECT 1, 'zone1';
--INSERT INTO zones(zoneid, outputdeviceid) SELECT 1, outputdeviceid FROM outputdevices WHERE name='output1';
--INSERT INTO renderers(path) VALUES('/dev/io-media');
--INSERT INTO controlcontexts(zoneid, rendid, name) VALUES( 1, 1, 'cc1' );

-- zone2:
--INSERT INTO outputdevices(type, permanent, name, devicepath) VALUES(1, 1, 'output2', '/dev/snd/pcmC1D1p');
--INSERT INTO zones(zoneid, name) SELECT 2, 'zone2';
--INSERT INTO zones(zoneid, outputdeviceid) SELECT 2, outputdeviceid FROM outputdevices WHERE name='output2';
--INSERT INTO controlcontexts(zoneid, rendid, name) VALUES( 2, 1, 'cc2' );


-- ===============================================================================
--      Device Monitoring
-- ===============================================================================

INSERT INTO slots(path,zoneid, name, slottype, max_lib_entries) VALUES('/mediadatabase', 1, '', 3, 3000);
INSERT INTO slots(path,zoneid, name, slottype, max_lib_entries) VALUES('/fs/usb0', 1, '', 1, 4000);
INSERT INTO slots(path,zoneid, name, slottype, max_lib_entries) VALUES('/fs/cd0', 1, '', 2, 1000);
INSERT INTO slots(path,zoneid, name, slottype) VALUES('/fs/ipod0', 1, '', 4);
INSERT INTO slots(path,zoneid, name, slottype) VALUES('/fs/pfs0', 1, '', 4);
INSERT INTO slots(path,zoneid, name, slottype) VALUES('/fs/upnp0', 1, '', 4);
--No A2DP support for SOP1
--INSERT INTO slots(path,zoneid, name, slottype) VALUES('/dev/wms/player1', 1, '', 9 );
INSERT INTO slots(path,zoneid, name, slottype, max_lib_entries) VALUES('/fs/mostdrive0/changer/slot0', 1, '', 7, 512);
INSERT INTO slots(path,zoneid, name, slottype, max_lib_entries) VALUES('/fs/mostdrive0/changer/slot1', 1, '', 7, 512);
INSERT INTO slots(path,zoneid, name, slottype, max_lib_entries) VALUES('/fs/mostdrive0/changer/slot2', 1, '', 7, 512);
INSERT INTO slots(path,zoneid, name, slottype, max_lib_entries) VALUES('/fs/mostdrive0/changer/slot3', 1, '', 7, 512);
INSERT INTO slots(path,zoneid, name, slottype, max_lib_entries) VALUES('/fs/mostdrive0/changer/slot4', 1, '', 7, 512);
INSERT INTO slots(path,zoneid, name, slottype, max_lib_entries) VALUES('/fs/mostdrive0/changer/slot5', 1, '', 7, 512);
INSERT INTO slots(path,zoneid, name, slottype, max_lib_entries) VALUES('/fs/sd0', 1, '', 8, 4000);
INSERT INTO slots(path,zoneid, name, slottype, max_lib_entries) VALUES('/fs/sd1', 1, '', 8, 4000);

-- ===============================================================================
--      LANGUAGE CONFIGURATION
-- ===============================================================================
-- English
INSERT INTO languages(
      language,
      lang_code, 
      unknown, 
      unknown_artist,
      unknown_album,
      unknown_genre,
      unknown_category,
      unknown_composer,
      synchronizing,
      unknown_language,
      unknown_conductor,
      unknown_soloist,
      unknown_ensemble,
      unknown_opus
      ) 
values(
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      ""
      );


-- French
INSERT INTO languages(
      language,
      lang_code, 
      unknown, 
      unknown_artist,
      unknown_album,
      unknown_genre,
      unknown_category,
      unknown_composer,
      synchronizing,
      unknown_language,
      unknown_conductor,
      unknown_soloist,
      unknown_ensemble,
      unknown_opus
      ) 
values(
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      ""
      );

-- German
INSERT INTO languages(
      language,
      lang_code, 
      unknown, 
      unknown_artist,
      unknown_album,
      unknown_genre,
      unknown_category,
      unknown_composer,
      synchronizing,
      unknown_language,
      unknown_conductor,
      unknown_soloist,
      unknown_ensemble,
      unknown_opus
      ) 
values(
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      ""
      );

-- Select the default language
UPDATE languages SET active=1 WHERE language_id=1;



-- ===============================================================================
--      Media copier encode format configuration
-- ===============================================================================
-- Most platforms should support these:
INSERT INTO encodeformats(name, mime) VALUES('copy', 'copy');
INSERT INTO encodeformats(name, mime, bitrate, extension) VALUES('mp3', 'mp3', 0, '.mp3'); 
INSERT INTO encodeformats(name, mime, bitrate, extension) VALUES('sbc', 'sbc', 0, '.sbc');



-- *******************************************************************************
-- *******************************************************************************
--                          REQUIRED DEFAULT DATA
--                    ** Do not customize this section **
-- *******************************************************************************
-- *******************************************************************************
-- Unknown is always 1
INSERT INTO library_genres(genre_id, genre)
   VALUES(1, (SELECT unknown_genre FROM languages WHERE active=1));
INSERT INTO library_artists(artist_id, artist)
   VALUES(1, (SELECT unknown_artist FROM languages WHERE active=1));
INSERT INTO library_albums(album_id, album)
   VALUES(1, (SELECT unknown_album FROM languages WHERE active=1));
INSERT INTO library_composers(composer_id, composer)
   VALUES(1, (SELECT unknown_composer FROM languages WHERE active=1));
INSERT INTO library_conductors(conductor_id, conductor)
   VALUES(1, (SELECT unknown_conductor FROM languages WHERE active=1));
INSERT INTO library_soloists(soloist_id, soloist)
   VALUES(1, (SELECT unknown_soloist FROM languages WHERE active=1));
INSERT INTO library_ensembles(ensemble_id, ensemble)
   VALUES(1, (SELECT unknown_ensemble FROM languages WHERE active=1));
INSERT INTO library_opus(opus_id, opus)
   VALUES(1, (SELECT unknown_opus FROM languages WHERE active=1));
INSERT INTO library_categories(category_id, category)
   VALUES(1, (SELECT unknown_category FROM languages WHERE active=1));
INSERT INTO library_languages(language_id, language)
   VALUES(1, (SELECT unknown_language FROM languages WHERE active=1));


COMMIT;
ÿÿ