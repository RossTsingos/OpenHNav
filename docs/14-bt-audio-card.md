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

| 2026-11-30 | 0.3.0 | **Cause found.** The `sloginfo` shows `run fault pid 167999 tid 29 signal 11 code 1 ip 0x81ea190 .../PSSBSSProcess` at 00:00:32, **6 s after start, before any phone is involved**. That is why the Bluetooth settings are greyed out on every boot (the user's correction: pairing was never possible). The core (`dumper -m`) shows a NULL `next` pointer while walking a list whose head is in static data, i.e. a component that was never set up. The stock restart from the v0.2 watchdog (00:56) was not running at 00:14, so **a mid-boot restart does not bring Bluetooth back**; recovery has to happen on the next start |
| — | 0.4.0 | Config-level fix attempts, **one per MMI start**, with automatic stock after all three fail (see below). 57 checks |
| 2026-11-30 | 0.4.0 | **v1 (Harman's development line 320) is stable**: running past 120 s on 4 consecutive starts, 71 `PSSBSSProcess` threads. **Pairing works; Handsfree and Audio player both connect; the iPhone streams to "Audi MMI 5299" (AVRCP metadata visible on the phone).** Remaining gap: Media still shows the Bluetooth entry as "No device connected". The `sloginfo` ring buffer covers only ~30 s, because the HMI logs `BluetoothDefaultListener#updateTrustedDevices` about 60 times a second, so it carries no connect-time evidence |
| — | 0.5.0 | Tests v2 (v1 + `MediaRm1` copy-paste fix: the player's `Type = MEDIA_TYPE_BT_PLAYER` / `StreamingDevice = 0` were being written to `MediaRm2`) first; on a crash, falls back to the car-proven v1, then to stock. 56 checks |
| 2026-11-30 | 0.5.0 | **v2 also stable** (past 120 s, 71 threads); streaming still works. Media still shows "No device connected", and **Setup > Bluetooth > phone > Audio player > connect hangs on "Connecting. Please wait..."**. So the `MediaRm1` fix is harmless but not the missing link. Diagnosis: the phone-to-stack side works, the stack-to-HMI side does not. Telephony reaches the HMI through `*_MOST` / `*MOCCADevice` components registered in `pss.cfg`; media has only the two static "FBlock Dummy" `BSS_SEND_DATA` lines and no such component |
| — | 0.6.0 | **Capture run.** v3 = v2 + Harman's own file-trace settings (`pss.cfg` lines 17-28: `LogMode 2`, `ReceiveEnable 1`, `LogFileSize 100000`, `LogFileCount 5`, `MonitoringEnable 1`), written to the RAM disk `/fs/tmpfs/pss_trace`. The card collects the trace files. Order: v3, v2, v1, stock. 59 checks |
| 2026-11-30 | 0.6.0 | v3 ran stably, but **0 trace files** were written. Cause, found in `libscp_core.so`: `LogMode:[LogToFile, LogToCom, LogToBoth]`. Production uses `LogMode = 1` with a file name, so 1 = LogToFile; the value 2 copied from Harman's commented-out block means LogToCom (serial console). Trace files are named `%s_%d` |
| — | 0.6.1 | v3 keeps `LogMode = 1` (file) and adds `ReceiveEnable 1`, `LogFileSize 100000`, `LogFileCount 5`, `LogFileName /fs/tmpfs/pss_trace`, `MonitoringEnable 1`. The snapshot also lists `/fs/tmpfs` and `/tmp`. 59 checks |
| 2026-11-30 | 0.6.1 | **Trace captured** (5 files, `pss_trace_0N.log`, readable GCF text). **Root cause of the HMI hang:** an endless HMI ↔ stack loop. `BluetoothMOCCADevice` calls `BSS_GAP_ConnectionHistoryGet`; the reply lists 9 entries for the phone (`98:E8:59:AF:95:C5`), several with **corrupted addresses** (`…C5tA2DP_SOURCE`, `…C5@A2DP_SOURCE`: service text running into an unterminated 17-character address); the HMI then calls `BSS_GAP_ConnectionHistoryEntryRemove address='' service='A2DP_SOURCE'`, which fails (`CH_deleteDevice() for service list failed`). Repeat: 393 removes in ~16 s. This is the `updateTrustedDevices` storm, and it is why "Connecting. Please wait…" never completes. `bss.ddb` (`BSSService.DeviceListFilename = /addr_ul/bss.ddb`; `lnAll` links `/HBpersistence` → `/addr_ul`) grew from 474 to 874 bytes once A2DP worked |
| — | 0.7.0 | One-shot **device-list reset**: the card requests it (and deletes `RESET_BT_HISTORY` from itself); the hook moves `bss.ddb`/`bss.bak` into `OpenHNav/bss_removed/` **before** the stack starts. The card copies the device list off first (gitignored: it holds pairing keys). Trace raised to 5 × 1 MB. Tells apart stale corruption from earlier crashing runs and a bug that recurs on every A2DP connection. 67 checks |
| 2026-11-30 | 0.7.0 | **Reset worked; the history loop is gone** (3 `ConnectionHistoryGet` instead of hundreds), so the corruption was stale, left by the earlier crashing runs. **Full connect sequence captured.** At 95 s the iPhone opens AVRCP itself; with `Media1.ControllerAutoConnect = 0` the stack rejects it, and the reject fails: `BSS_AVRCP_Reject … role=CONTROLLER ;` → `callAvrcpRejectCb(): error when parsing localChannelRole` (note the trailing space). On "Audio player → connect" (155 s): `BSS_A2DP_Connect/Configure/Start OK`, `MediaPlayer_Open OK`, **`MEDIAPLAYER_EV_CONNECTIONSTATE CONNECTED`**; then `BSS_AVRCP_Accept` waits 30 s → `REASON_UNKNOWN`, and `BSS_AVRCP_Connect` → **`NO_RESOURCES`** (`MaxControllerConnections = 1`, held by the half-rejected channel). The HMI then fails the whole service connect and tears down the working A2DP (`LOCAL_TERMINATION`) |
| — | 0.8.0 | v4 = traced v3 + `Media1.ControllerAutoConnect = 1` (accept the phone's AVRCP instead of running the broken reject path) + `BSS_AVRCP.MaxControllerConnections = 2` (spare slot). Order: v4, v2, v1, stock. `RESET_BT_HISTORY` is no longer shipped. Traces and `sloginfo` are gitignored (phonebook data). 69 checks |
| 2026-11-30 | 0.8.0 | Still "No device connected"; the user also saw an "Enter PIN: null" pairing dialog when connecting the audio player, and suspected handsfree and the media player were competing. **The trace confirms it, and shows the history loop is back** (5,516 failed `address=''` removes). The history was corrupt at 158 s of this session, while the v0.7.0 session had kept it clean for ~10 min after the reset. **`bss.ddb` format** (header `DDB v4.0`): history records are 50 bytes (18-byte address field = 17 characters + NUL, then a 32-byte service field), behind an 8-byte list header (`00 12 00 10` + count). In the corrupted record the address terminator is overwritten (`0x74` 't', earlier also `0x40` '@'), giving `…C5tA2DP_SOURCE`. So the firmware corrupts A2DP history records **in-session** on reconnect/update, not at load. Bytes 24–39 (16 bytes, the link key) changed between the two copies, so the phone was re-paired (the "PIN: null" dialog). The 4-byte tail is a checksum of unknown algorithm (no CRC-32 variant matches), so a hand-repaired file risks rejection. At 196.7 s the HMI also rejects the phone's `HFPGW` connection, and `BSS_HFP_Reject` fails |
| — | 0.8.1 | **Clean-session test of the AVRCP fix**: ships `RESET_BT_HISTORY` again, so the whole test runs in the first session after a reset, before the firmware corrupts its history. The snapshot logs the number of corrupt records (`grep` for an address followed by a letter or '@'), which also tests `grep` on a binary file on the unit. 70 checks |
| 2026-11-30 | 0.8.1 | **The clean-session test fails too.** Even in the first session after a reset, `bss.ddb` held 5 history records within 49 s of start, **two of them already corrupted** (address terminator `0x74`), and the HMI remove loop restarted (2,647 failed removes). With `ControllerAutoConnect = 1`, the phone's profiles connect automatically, so the firmware updates its A2DP history sooner and corrupts it sooner. A2DP's own connect then failed (`REASON_UNKNOWN`) inside the loop. The unit's `grep` reported 0 corrupt records, so it cannot detect them in the binary file. **Conclusion: the remaining blocker is a firmware defect in the A2DP connection-history code (`PSSBSSProcess`, `ifs-root`); no configuration setting reaches it** |
| — | 0.9.0 | **Clean uninstall.** The firmware's corrupt A2DP history records would keep the HMI loop running even on the factory configuration, so UNINSTALL now installs a one-shot cleanup hook (`cleanupUsrPssBss.sh`): at the next start it moves `bss.ddb`/`bss.bak` aside (kept), deletes itself and starts the factory configuration. Install recognises the cleanup hook as ours. 76 checks |

| — | 0.10.0 | **Audio-only variant, at the user's request** (telephony through the car is not needed). v5 = v4 without `HFPGW` in `Bluetooth.Services`, which removes the handsfree / audio-player competition seen in the v0.8.0 trace (HMI `HFPGW` reject failing; "PIN: null" re-pair). Ships the one-shot device-list reset. Order: v5, v2, v1, stock. 77 checks. Expectation stated to the user: it removes the competition, but the A2DP history corruption may still occur |

## Status and options (2026-11-30)

Verified on the car: gate 2 (Media menu entry), a stable A2DP-capable stack
(v1/v2), pairing, handsfree, A2DP streaming with AVRCP metadata on the phone,
and `MediaPlayer` reporting CONNECTED. **Not achievable by configuration:** the
HMI's source switch-over. It is blocked by (a) A2DP connection-history records
that the stack corrupts in-session, which drive the HMI into an endless remove
loop, and (b) the HMI's own handling of AVRCP and HFP rejects.

| Option | What it takes | Assessment |
|---|---|---|
| Patch `PSSBSSProcess` (history record write) | SH-4 reverse engineering, plus rewriting the `ifs-root` flash image | Not recommended: high risk, not easily reversible, against the project's no-image-modification rule |
| Bluetooth receiver into the AMI/AUX input | Off-the-shelf part; the "External audio input" source is already active on this car | **Recommended** for working Bluetooth audio now; factory-supported path; Option C in the brief |
| Option C coprocessor (Linux SBC) | USB-Ethernet + AMI audio | The long-term route for AirPlay, CarPlay and similar |

### v0.4.0 variants (evidence from `pss.cfg`)

`MediaService` defines both `MediaPlayer` (sink, `AudioSink1`) and
`MediaHeadphone` (source, `AudioSource1`), and the FBlock lines (`2F` A2DP,
`2C` AVRCP) register both. v0.1–0.3 enabled only the sink/controller roles.
Harman's own development line 320 enables all six audio tokens. Separately,
the `MediaRm1` block sets `MediaRm2.Type`/`MediaRm2.StreamingDevice` (factory
copy-paste bug, lines 439/441), so `MediaRm1` never gets a type or streaming
device.

| Start | File | Change from factory |
|---|---|---|
| 1 | `pss_v1.cfg` | Line 320 (Harman's development list) on, line 322 off |
| 2 | `pss_v2.cfg` | v1 + `MediaRm1` lines 439/441 corrected |
| 3 | `pss_v3.cfg` | Production line + `A2DP_SINK,A2DP_SOURCE,AVRCP_TARGET,AVRCP_CONTROLLER,A2DP,AVRCP` + `MediaRm1` fix |
| 4+ | stock | Factory `/mnt/sss/general/pss.cfg` until the card is run again |

These are hypotheses ranked by evidence, not verified fixes. If all three
crash, the next step is to identify the crashing component offline rather
than guessing further.
