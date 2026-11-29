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
  6. The card installs three Bluetooth configurations (v1, v2, v3) and uses
     ONE PER MMI START. After each restart, wait 1 minute, then open
     Setup > Bluetooth:
       - settings usable (not greyed out): this variant works. On the phone,
         "Forget" the car, pair again, then MMI > Media > Bluetooth.
       - still greyed out / Telephone "Please wait...": that variant crashed.
         Restart the MMI again to try the next one.
     After 3 failed variants the MMI uses the factory Bluetooth setup again
     on its own, so the phone works as before. Then bring back the card.

UNINSTALL card (folder OpenHNav-BT-uninstall: the same plus an empty
file named UNINSTALL). Same steps. Puts back the stock Bluetooth start and
removes the one OpenHNav line from lsd.sh.

If the MMI screen does not come back after the restart, insert the UNINSTALL
card, wait 2 minutes (the screen may not show anything), remove it and
restart the MMI again.

Keep the openhnav/ folder from every run: it holds the log and a backup
snapshot (live pss.cfg, lsd.sh, process list) taken before any change.
