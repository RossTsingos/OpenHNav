OpenHNav Bluetooth audio card  -  Audi MMI 3G High (HNav, 9308) only
=====================================================================

INSTALL card (folder OpenHNav-BT-install)
  1. FAT32 SD card, 32 GB or smaller. Copy EVERYTHING in this folder to the
     ROOT of the card (copie_scr.sh must be at the top level). No other
     copie_scr.sh / toolkit files on the card.
  2. Ignition on, MMI fully booted (wait ~3 min), battery charger or engine
     running. Insert the card in SD slot 1; nothing in slot 2.
  3. Status screens show progress: WORKING, then DONE or NOT COMPLETED.
     Press any key to dismiss the final screen, then remove the card.
  4. On a computer, open openhnav/log.txt. The last block must say RESULT: OK.
  5. Restart the MMI: hold MENU + rotary knob + top-right soft key.
  6. v0.8.1 - CLEAN-SESSION TEST of the AVRCP fix. The card asks for a
     one-time Bluetooth device-list reset (RESET_BT_HISTORY; the card deletes
     it from itself after the first run). After installing:
       a. restart the MMI;
       b. on the phone: Settings > Bluetooth > "Audi MMI ..." > Forget;
       c. pair again from the MMI (Setup > Bluetooth);
       d. play music; MMI > Media > select the Bluetooth entry - does it show
          the phone, and does sound come from the car speakers?
       e. if not: Setup > Bluetooth > phone > Audio player > connect;
       f. without restarting: insert this card again, wait for DONE.
     Do all of this in ONE session: the firmware corrupts its own A2DP history
     records on a later reconnect, which is what the test avoids.

UNINSTALL card (folder OpenHNav-BT-uninstall: the same plus an empty
file named UNINSTALL). Same steps. It removes the OpenHNav line from lsd.sh
and replaces the OpenHNav Bluetooth hook with a ONE-SHOT CLEANUP: at the next
MMI start the Bluetooth device list is moved aside (this firmware corrupts its
own A2DP history records, which would otherwise keep the Bluetooth menus
busy), the cleanup deletes itself, and the factory Bluetooth start is used
from then on. After that restart, pair the phone again for calls.

If the MMI screen does not come back after the restart, insert the UNINSTALL
card, wait 2 minutes (the screen may not show anything), remove it and
restart the MMI again.

Keep the openhnav/ folder from every run: it holds the log and a backup
snapshot (live pss.cfg, lsd.sh, process list) taken before any change.
