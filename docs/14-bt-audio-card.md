# Bluetooth-audio SD card (v0.1.0)

Built by `tools/build_bt_card.py` from `cards/bt-audio/`, tested by
`tests/test_bt_card.sh` (35 checks, passing under ksh93 and mksh; the unit runs
pdksh). The user chose to run this on the car without a bench unit, having
already run MMI3G-Toolkit SD cards on it successfully. That proves the
`copie_scr.sh` autorun and the remounting of `/mnt/efs-system` read-write on
this exact unit.

## What it changes

| # | Change | Where | Undo |
|---|---|---|---|
| Gate 1 | `pss.cfg` copy with `,A2DP_SINK,AVRCP_CONTROLLER` appended to the active `Bluetooth.Services` line (`docs/05` §2.3), started through the factory hook `startUsrPssBss.sh` (`docs/02` §7) | `/HBpersistence` only | uninstall card, or delete the hook |
| Gate 2 | One line before `j9` in `lsd.sh`: `[ -f /HBpersistence/OpenHNav/bt_media_on ] && VMOPTIONS="$VMOPTIONS -Dmedia.config.bt=installed"` (`docs/12` §6 Route A) | `/mnt/efs-system/lsd/lsd.sh` | uninstall card; deleting the flag file alone disables it |

## Safety design
- Refuses to run on anything but a 9308 unit (`/etc/pci-3g_9308.cfg`).
- Gate 1 installs only if the live `pss.cfg` matches the factory cksum
  (`4068508684 19395`). It never overwrites a `startUsrPssBss.sh` that isn't ours.
- Hook watchdog: if the patched `PSSBSSProcess` is gone after 30 s, it starts
  the stock config, so telephony keeps working.
- `lsd.sh` is edited line by line using ksh built-ins (the unit has no `sed`).
  Before it's installed, the result must be exactly 1 line longer, contain one
  `j9 ` line, and pass `ksh -n`. It's written beside the original and renamed
  into place, keeping the file mode (QNX `cp` preserves permissions). Any
  existing `wifi-sta` block is kept.
- The flag is set only if both gates installed without error.
- A read-only snapshot goes to the card first; the original `lsd.sh` is kept at
  `/HBpersistence/OpenHNav/lsd.sh.orig`.
- Only firmware-resident tools run. No third-party binaries.

## Not verified until it runs on the car
1. That `-D` *overrides* `atip.properties` (`docs/12` §6, the one weak point).
   If it doesn't, gate 2 has no effect and nothing breaks.
2. That `PSSBSSProcess` publishes working A2DP/AVRCP with these tokens
   (`docs/05` rungs 3–7).
3. That the SD autorun still works if the HMI fails to start. It's a separate
   process (#48 vs `lsd.sh` #63) with no dependency between them, but this
   hasn't been tested.

## Car results

| Date | Version | Result |
|---|---|---|
| 2026-11-30 | 0.2.0 | Gate 1 in. Gate 2 refused safely: QNX `grep` rejects `grep -c ''`, so line counts came back empty. `mkdir -p` failed on the SD card |
| 2026-11-30 | 0.2.1 | `RESULT: OK`. **Gate 2 confirmed: a Bluetooth source appears in Media**, so `-Dmedia.config.bt=installed` does override `atip.properties`. **Gate 1 problem:** no `PSSBSSProcess` running at snapshot time, and Telephone stuck on "Please wait…". Timestamps (`bdaddr.txt` 00:02, `bss.ddb` 00:10, snapshot 00:17) show the patched stack started and ran into pairing, then exited *after* the 30 s one-shot watchdog, so nothing restarted it |
| — | 0.3.0 | Whole-run watchdog (5 s poll) restarts stock on any exit. Failure count, with stock-only safe mode after 3. Collects `sloginfo`, cores, errlog and the hook log. Recognises and replaces the v0.2 hook. Tests run with only the tools present in the firmware on PATH (no `tr`/`tail`/`sed`/`head`/`wc`). 54 checks |

Open question for 0.3.0 to answer: *why* the patched `PSSBSSProcess` exits.
The `sloginfo` from the boot in which it died is the primary evidence.
