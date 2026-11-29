# Proof of Concept — Native Bluetooth A2DP on MMI 3G High

Target: `HNav_EU_K0257_5_D1` (`8R0906961DF`), 2010 Audi S4 B8, AU spec.

Basis for this plan is `docs/02-bluetooth-subsystem-analysis.md`. The one-line
summary: A2DP/AVRCP are built, configured and started — only their SDP records
are withheld. We re-publish them without touching a single firmware image.

**This plan has not been executed. Nothing below is a reported result.**
It is designed for a bench unit first, per the project's engineering
requirements.

---

## 0. Preconditions — do not skip

1. A **spare bench head unit**. Do not develop on the car. §6 of
   `docs/06-recovery-strategy.md` explains why: the one genuinely
   unrecoverable state on this platform is a bad `ifs-root` with no working
   recovery path, and you only learn your recovery path works by needing it.
2. A verified recovery image set and a tested recovery procedure
   (`docs/06-recovery-strategy.md`), proven **before** the first modification.
3. Rescue the comparative corpus out of `~/.Trash` (see inventory §1).
4. Electronically confirm the amplifier variant (Standard vs B&O) via the
   green engineering menu, because audio routing differs. Open item from the
   project brief.
5. **Root access to the unit — now answered, see
   [`docs/11`](11-swdl-root-entry.md).** This item previously said "the
   MMI3G-Toolkit modules are the practical route", which was not an answer:
   all 45 of those scripts have since been audited
   ([`docs/07`](07-toolchain-and-repos.md) §3a) without establishing how any of
   them is *launched*. The real mechanism is the factory SWDL hook —
   `metainfo2.txt` declares `scriptPre`/`scriptPost` for **`[MU9308]`, our own
   main unit**, and the updater runs them as root under `/bin/ksh` off the
   update medium. The integrity check is a plain **CRC-32** (verified: both
   factory scripts' CRCs recompute exactly), so a modified script's CRC can be
   made *correct* rather than skipped — this route needs **no compatibility
   bypass** and so is permitted under the project rules, unlike the MIB
   community's `skipCheckSignatureAndVariant` approach
   ([`docs/11`](11-swdl-root-entry.md) §4.1).

   In practice prefer the three cheaper hooks that need no update medium at
   all: `/HBpersistence/startUsrPssBss.sh` (this PoC's own mechanism), the
   `.esd` `script` widget (`sys 1 0x0100`, unsigned root shell) and the `.esd`
   `job` widget ([`docs/10`](10-engineering-screen-map.md) §4.2, §4.4). SWDL is
   the **bootstrap** — how the first file reaches `/HBpersistence` if nothing
   else works, and the recovery path if the HMI stops starting.

   **Read every third-party script before running it as root** — project
   requirement, and these are community scripts.

5a. **Decide the `media.config.bt` route before starting, because it changes
   what rung 8 means.** The HMI has a second, independent Bluetooth-audio gate
   ([`docs/12`](12-hmi-variant-and-eol-config.md) §3). You may either (i)
   proceed without touching it, in which case rungs 1–7 are the whole test and
   rung 8 is *expected* to fail — which is a perfectly good PoC result and
   writes nothing extra; or (ii) add `-Dmedia.config.bt=installed` to `lsd.sh`,
   which is one line but is a write to `efs-system` flash. **Recommended: do
   (i) first.** Reaching rung 7 with audible audio proves the hard part; the
   menu entry is then a separate, smaller experiment with its own revert.
6. **`echo dummy > /HBpersistence/DeveloperMode`**, before anything else.
   This does nothing in normal operation — the path is referenced by
   `MMI3GEmergencyApp` and by no other file in the firmware — but without it a
   fallback into the emergency image shuts the unit down on a countdown instead
   of giving you a shell. See [`docs/04`](04-emergency-image-analysis.md) §4.
   It is the cheapest insurance in the whole programme; take it first.

---

## 1. Why the chosen mechanism is the right one

Three routes exist. They are not equivalent.

| Route | Mechanism | Reversibility | Verdict |
|---|---|---|---|
| **A** | `/HBpersistence/startUsrPssBss.sh` override hook + private `pss.cfg` copy | `rm` one file, reboot | **Chosen** |
| B | Remount `sss` rw, edit factory `pss.cfg` in place | restore from backup; **survives a DF re-flash** — see below | fallback only |
| C | Patch `ifs-root.ifs`, recompute 71 CRC32 fields, re-flash | full re-flash to undo | **rejected** |

Two corrections to the earlier reasoning, both from
[`docs/09`](09-bluetooth-hardware-path.md) §5:

- Route B targets the **`efs-extended`** partition, not `efs-system`.
  `/mnt/sss/general` is a pass-through mount of `/mnt/efs-extended/sss/general`
  (`mmi3g-srv-starter.cfg:799`), and `/HBpersistence/sss` is the same directory
  again.
- Route B is **less reversible than it looks.** No `efs-extended.efs` ships in
  the DF package — the `sss` tree arrives as plain files — so re-flashing this
  same firmware would **not** restore a modified `pss.cfg`. "Reinstall the
  firmware" is not a recovery path for Route B. This strengthens the case for
  Route A considerably.

Route A is the mechanism **Harman shipped for this purpose**. `PSSBSSProcess.sh`
tests for the override file and defers to it.

It is also confirmed **unoccupied**: `efs_symlinks.cfg` maps
`/mnt/efs-persist,/,/HBpersistence`, and the only file-level `efs-system` →
`/HBpersistence` mapping in the whole table is `CVALUE000203b3.CVA`. So nothing
ships at `/HBpersistence/startUsrPssBss.sh`, production takes the `else` branch,
and creating that file cannot collide with a factory one. (A copy of
`startUsrPssBss.sh` *does* exist inside `efs-system`, but it is inert — see
[`docs/08`](08-efs-system-analysis.md) §5.)

Using Route A:

- modifies no firmware image and no factory file
- bypasses no compatibility or integrity check (project requirement)
- leaves all 71 `ifs-root` CRC32 records intact, so a later official update
  still validates
- is removable in one command

Route C is explicitly rejected: it would require defeating the updater's
integrity records, which the project forbids.

---

## 1a-pre. Rung −1 — read-only reconnaissance, before any file is written

Added after [`docs/10`](10-engineering-screen-map.md). Four things can be
learned from the dashboard and a USB stick, **writing nothing to the unit and
changing no behaviour**. Do all of them first; two of them could change the
plan below.

**1. Identify the Bluetooth controller.** The `VersionBt` screen already on our
firmware (`AAA7VersionBt.esd`, `table content per 1 0x000F0023`, "BT HW SW
info", 3 rows) reads the controller's hardware and software version.
[`docs/09`](09-bluetooth-hardware-path.md) leaves the chipset unidentified; this
settles it from the menu. If it turns out to be a controller with no A2DP/SBC
support in its own firmware, the whole plan changes — so this is the single
highest-information free read available.

**2. Baseline the Bluetooth state.** `Telephony` (`0x000F0000` BT connection
state, `0x000F0002` connected devices, `0x000F0022` handsfree activity),
`BTConnectedDevices` (`0x000F0024`), `Bths` (`0x0000100A`/`0x0000100B`), and the
`Environment` screen's `0x00050038` Bluetooth device address — which should also
be recorded for recovery (`docs/06` §3.2).

**3. Take a factory state dump.** Put an empty `engdump/here` on a USB stick;
`persistSysInfo.sh` dumps `pidin`, `showmem`, `/dev/shmem/*.bt`,
`/dev/shmem/*.ass`, cores, errlogs and a PNG screenshot to it (`docs/06` §3.2a).
This also pre-answers a rung-0 question: **whether any `/dev/shmem/*.bt` files
exist before HCI tracing is enabled.** If none do now and some appear after, `.bt`
is the BSS trace sink and rung 0's retrieval path is confirmed.

**4. Probe whether `0x000F0026` is backed.** `docs/10` §2 establishes the
`0x000F` page is live on our build up to `0x000F0024`; HN+'s A2DP toggle is at
`0x000F0026`. Deploy a custom screen into `/HBpersistence/engdefs` binding
**`keyValue`** widgets — *not* `choice`, so there is no settable control and no
write path — across `0x000F0025`–`0x000F002A`, plus the known-live
`0x000F0000`–`0x000F0024` as a control group:

```
screen OpenHNavProbe Main

keyValue
   value   int per 1 0x000F0000
   label   "ctrl 0000 (known live)"
   poll    1000
keyValue
   value   int per 1 0x000F0026
   label   "probe 0026 (HN+ A2DP)"
   poll    1000
...
```

A backed item returns a value; an unbacked one returns an error or invalid
marker, and the control group shows what each looks like on this HMI. Costs one
text file in writable persistence, reverts with `rm`, and reads nothing it
could damage. **Caveat from `docs/10` §2.1:** item IDs are *not* stable across
builds — "handsfree activity" is `0x000F0022` here and `0x0006003B` on HN+ — so
a negative result means "not at this ID", not "feature absent".

Two further addresses are worth including in the same sweep, both HN+-only and
both cheap to add: `per 1 0x0003001a` (`DB_VERSION_INFO`, the open nav-database
regression in `docs/03`) and `per 1 0x00050040` ("kind lsd", bearing on
capability #11 — read its value and range only).

If `/HBpersistence/engdefs` is currently a symlink into flash, repoint it at a
real directory on the persist partition first; `docs/08` §4.1 covers that, and
it is itself reversible.

---

## 1a. Rung 0 — prove the hook and the instruments before changing behaviour

**Do this first.** It was added after finding that Harman ships a ready-made
observability config in our own firmware ([`docs/09`](09-bluetooth-hardware-path.md)
§4), which makes a zero-risk dry run possible.

`pss_hci.cfg` sits in the same directory as `pss.cfg`
(`3/sss/general/0/default/`, sha256 `7097986e…b805c`). Diffing the two shows it
enables `BSS_Debug debug_mode=BSS_HCI_DEBUG_ON`, `MonitorService.LogMode = 3`,
`ReceiveEnable = 1` and `MonitoringEnable = 1` — and **leaves the A2DP services
line commented out**. It changes what the stack reports, never what it does.

```sh
cat > /HBpersistence/startUsrPssBss.sh <<'EOF'
#!/bin/ksh
# OpenHNav rung 0: factory HCI tracing, no functional change.
/usr/bin/PSSBSSProcess -f /HBpersistence/sss/general/pss_hci.cfg &
EOF
chmod a+x /HBpersistence/startUsrPssBss.sh
# reboot, then confirm:
pidin -F "%a %n %A" | grep PSSBSS
ls -l /tmp/logfile
```

This is near-identical to the factory developer script in `efs-system`
(`docs/08` §5), which is itself evidence that the path is supported.

What rung 0 buys, before anything is at risk:

1. **Proves the override hook fires** — the single assumption the whole plan
   rests on — using a config Harman wrote.
2. **Captures a known-good baseline HCI trace** of the stock stack. Without a
   baseline, a post-change trace is hard to interpret.
3. **Validates `MediaBt.esd`** (§3a) as an instrument while the system is still
   unmodified.
4. **Exercises the revert procedure** (`rm` + reboot) with nothing to lose.

Expect audio glitching while tracing is on. The production config says why:

```
# 16.10.08 AParmakovic
# Disable Monitoring at startup. Aktivation will be done after startup.
# Problem occured while playing DVD Tracks with audio breaks during PSSBSSProcess startup.
# To many GCF-Traces decrease performance.
```

It is a diagnostic mode, not a mode to leave enabled. Revert before proceeding.

---

## 2. The change

### 2.0 Write safety — wrap every `/HBpersistence` write

`/HBpersistence` is managed by `mmi3g-flashctl`, started from
`/etc/mmi3g-srv-starter.cfg:1137` with arguments confirmed in our own config:

```
-f /HBpersistence -r 4096 -t 2048 -p 100 -c 16 -s 300
```

It performs background **reclaim** (flash garbage collection). A reclaim that
interleaves with a multi-file write is the documented way to corrupt
persistence, and the interlock is a sentinel file:

```sh
touch /tmp/disableReclaim
trap 'rm -f /tmp/disableReclaim' EXIT INT TERM
# ... all writes to /HBpersistence here ...
sync
rm -f /tmp/disableReclaim
```

Use this around every procedure below, including rung 0 and the revert. The
`trap` matters: leaving the sentinel in place indefinitely suppresses reclaim and
will eventually exhaust the partition, which the HN+ live dump shows running at
96% full.

### 2.1 Stage a private copy of the config

```sh
# on the unit
mkdir -p /HBpersistence/openhnav
cp /mnt/sss/general/pss.cfg /HBpersistence/openhnav/pss.a2dp.cfg
cp /mnt/sss/general/pss.cfg /HBpersistence/openhnav/pss.cfg.factory   # pristine reference
```

Keep `pss.cfg.factory` forever. Its SHA-256 must be
`1905fe90d01f80572b2e667f9d27ac1fde91f411f406a265cbdb2a5c014d24fa`.

### 2.2 Edit exactly two lines

In `/HBpersistence/openhnav/pss.a2dp.cfg`:

- **line 320** — remove the leading `#`
- **line 322** — add a leading `#`

Result:

```
318| #-- BT - service
319| # SDP Record A2DP und DUN,...
320| Bluetooth.Services=RFCOMM,BTHS,FBUS_RFCOMM,FBUS_L2CAP,HFPGW,IrMC,OPP,SDAP,SIMAP,SPPCRD,SPPDUN,A2DP_SINK,A2DP_SOURCE,AVRCP_TARGET,AVRCP_CONTROLLER,A2DP,AVRCP,HSP
321| # SDP SOP
322| #Bluetooth.Services=RFCOMM,BTHS,FBUS_RFCOMM,FBUS_L2CAP,HFPGW,IrMC,SDAP,SIMAP,SPPCRD,SPPCRD_TERM,HSP
```

Two cautions on line 320, both arguing for a staged approach (§2.3):

- It **adds** `OPP` and `SPPDUN` and **drops** `SPPCRD_TERM` relative to
  production. Those deltas are unrelated to audio and are extra risk.
- It is the *engineering* list, not a curated production list.

### 2.3 Preferred first attempt — minimal delta

Rather than swapping wholesale, take the **production** list and append only
the four audio tokens. This changes exactly what we intend to change:

```
Bluetooth.Services=RFCOMM,BTHS,FBUS_RFCOMM,FBUS_L2CAP,HFPGW,IrMC,SDAP,SIMAP,SPPCRD,SPPCRD_TERM,HSP,A2DP_SINK,AVRCP_CONTROLLER
```

Rationale for the specific four-to-two reduction:

- `A2DP_SINK` — the car is the sink; the phone is the source. Required.
- `AVRCP_CONTROLLER` — the car controls the phone's playback. Required for
  transport keys and metadata.
- `A2DP_SOURCE` / `AVRCP_TARGET` — only needed to stream *out* to a Bluetooth
  headphone (`MediaHeadphone` / `MEDIA_TYPE_BT_HEADPHONE`). Not wanted, and
  advertising a source role can confuse phones into picking the wrong
  direction. Omit on attempt 1.
- The bare `A2DP` / `AVRCP` tokens in line 320 are **HYPOTHESIS: aliases** for
  the role pairs. Omit until their meaning is known; add only if attempt 1
  fails to produce an SDP record.

Line 322 stays active and unmodified in this variant; only tokens are
appended. Keep line 320 commented.

### 2.4 Install the launcher hook

```sh
cat > /HBpersistence/startUsrPssBss.sh <<'EOF'
#!/bin/ksh
# OpenHNav: launch the Bluetooth/telephony stack against a private config
# that re-publishes the A2DP sink and AVRCP controller SDP records.
# Remove this file to restore stock behaviour.

CFG=/HBpersistence/openhnav/pss.a2dp.cfg

if test -a $CFG ; then
    /usr/bin/PSSBSSProcess -f $CFG &
else
    # fail safe: never leave the car without telephony
    /usr/bin/PSSBSSProcess -f /mnt/sss/general/pss.cfg &
fi
EOF
chmod a+x /HBpersistence/startUsrPssBss.sh
```

The fallback branch matters. `PSSBSSProcess` owns HFP as well as A2DP — if the
private config is missing or malformed, hands-free telephony dies. Process 49
is registered `OnTerminate=KEEP_INTERFACE`, so a crash will not necessarily be
retried into a working state.

### 2.5 Reboot and observe

```sh
# confirm the right config is live
pidin -F "%a %n %A" | grep PSSBSS
```

Expect the argument list to show `-f /HBpersistence/openhnav/pss.a2dp.cfg`.

---

## 3. Verification ladder

Work strictly in order. Each rung isolates one failure domain. Record the
result of each in `notes/`.

| # | Check | How | Means |
|---|---|---|---|
| −1 | Controller identified; state baselined; `0x000F0026` probed | §1a-pre | read-only; nothing written to the unit |
| 0 | Hook fires; baseline trace captured | §1a | the mechanism works, with no functional change |
| 1 | Process alive with our config | `pidin` as above | hook fired |
| 2 | HFP still works | place a call | **no regression — abort if this fails** |
| 3 | A2DP resource managers exist | `ls /dev/bt/a2dpdev/ /dev/bt/avrcpdev/` | stack instantiated the profiles |
| 4 | SDP record published | **green menu → `MediaBluetooth` → "SPD record (hex)"** (§3a); and the phone's BT settings showing an audio/media service | the actual change took effect |
| 5 | Phone connects A2DP | pair/connect from the phone | AVDTP signalling works |
| 6 | Codec negotiated | `pss_hci.cfg` HCI trace, already proven at rung 0 | SBC config accepted; check the sample rate landed on 44100 |
| 7 | **Audio audible** | play music | FPGA `BT-Tr` DMA + `BtAsrcSel` path carries stereo 44.1 kHz |
| 7a | Level correct | `VolumeRangers` → **"MU BT Device"** input-gain offset slider (`per 1 0x000b002a`) | a per-source gain trim for a Bluetooth device source already exists — see below |
| 8 | Menu entry appears | MMI → Media | HMI surfaced the Bluetooth audio source. **Expected to FAIL on the minimal change, by design** — blocked by `media.config.bt=notinstalled` ([`docs/12`](12-hmi-variant-and-eol-config.md) §3). Treat as a separate follow-up experiment, not a PoC failure |
| 9 | AVRCP transport + metadata | skip/play/pause, track title | `AVRCP_CONTROLLER` functional |

### 3a. Rung 4 has a free instrument — use it

`efs-system:MediaBt.esd` is **byte-identical on HNav and HN+** and already
present on our firmware:

```
screen	MediaBluetooth Media
   keyValue
   	value		int per 4 0x00020000
      format          8 hex
   	label 	"SPD record (hex)"
```

It displays the current SDP record as 8 hex digits ("SPD" is near-certainly a
typo for SDP), and `lsd.jxe` has a matching `updateCurrentSDPRecord` method.
Read it at rung 0 and again after the change: a differing value is direct
evidence the SDP record moved, needing **no external Bluetooth sniffer and no
modification**. Details in [`docs/08`](08-efs-system-analysis.md) §3.

> **But confirm it is reachable first.** [`docs/10`](10-engineering-screen-map.md)
> §3 found that `Media.esd` declares its parent as lowercase `main` while the
> root screen declares itself `Main`, and no `main` screen exists. If the HMI's
> parent lookup is case-sensitive, `MediaBluetooth` is orphaned and this
> instrument is unavailable. Check for a Media entry in the green menu during
> rung −1. **Fallback if absent:** the screen definition is plain text in
> writable persistence, so re-declaring the same widget under a parent that is
> known reachable (e.g. `Main`) restores the readout — cheap, reversible, and
> the same mechanism as the §1a-pre probe.

### 3b. Rung 7a — the Bluetooth gain trim already exists

Our firmware ships a **per-source input-gain offset for a Bluetooth device**:
`slider per 1 0x000b002a`, labelled `MU BT Device`, in the set alongside `MW`,
`FM`, `MUCD`, `CDC`, `DAB`, `MU AUX`, `MU DVD` and others.

One trap: on our build this set lives in **`AudioManagementVolumeRanger.esd`**,
not in `AudioManagementInputGainOffset.esd` — the two screens' contents are
transposed relative to HN+, so the file name is misleading (`docs/10` §8.2).
Look for it under the `VolumeRangers` screen.

If rung 7 produces audio that is present but wrong in level, this is the
intended adjustment and it needs no modification at all.

### Expected failure points, and what each would mean

- **Fails at 4** — token names wrong or `Services` parsed differently than
  assumed. Try the full line 320. Then try adding bare `A2DP`,`AVRCP`.
- **Fails at 6 with a frequency error** — `SRC_Config1_frequencies` lacks
  `48000`. Add `48000` to line 409 and retry. This is the most likely
  single-line follow-up fix.
- **Fails at 7 (connects, no sound)** — audio routing, not Bluetooth. The
  `BSS_A2DP.AudioSink1` first field is a device identifier (`0`); the FPGA map
  in `/etc/mmi3g-srv-starter.cfg` and `BtAsrcSel` are the levers.

  This rung is **materially less risky than first assessed**
  ([`docs/09`](09-bluetooth-hardware-path.md) §3). The hardware path is not
  speculative: `PSSBSSProcess` links `libpal_audio.so`, the FPGA has a dedicated
  `BT-Tr` DMA channel at base `0x140000` plus `MicINRefBTNad` for echo
  cancellation, and `BtAsrcSel` — a hardware **asynchronous sample-rate
  converter** in the Bluetooth path — is present on our FPGA generation (9 of the
  14 register-map blocks have it; only pre-2006 FPGAs lack it). That channel is
  in production use today for hands-free call audio.

  The open question is now narrow and specific: whether `BT-Tr` and its FPGA
  routing carry **stereo 44.1 kHz**, or are provisioned only for the mono
  narrowband audio HFP needs. A hardware resampler sitting in that path argues
  it was not designed as telephony-only. Measure it; don't assume either way.

  One standing negative: our `PSSBSSProcess` has no `AudioMatrixService`
  component (HN+ does), so any routing change must be achieved through the
  services we do have.
- **Succeeds at 7, fails at 8** — audio streams but no menu entry. **This is
  now the *expected* outcome of the minimal change, and the cause is known.**

  `resources/atip.properties`, compiled into `lsd.jxe`, line 229:

  ```properties
  # No BlueTooth media for SOP1
  # allowed values: notinstalled, installed
  # if defined as empty string, the setting is read from car coding
  media.config.bt=notinstalled
  ```

  The HMI is told, at the configuration level, that Bluetooth media is not
  installed on this unit — and because the value is `notinstalled` rather than
  the empty string, it does **not** fall through to the vehicle's
  `EOLFLAG_MEDIA_DEVICES_BLUETOOTH` coding flag. Both the property name and the
  `installed`/`notinstalled` comparison literals exist as code constants in the
  ROM class pool (`de.audi.atip.sysapp.SysConstManager`,
  `de.audi.tghu.media.app.MediaContent`), so this is live code, not a dead key.
  Full evidence and the four candidate fixes:
  [`docs/12`](12-hmi-variant-and-eol-config.md) §3, §6.

  **So do not spend time at rung 8 re-examining `pss.cfg`, the `.esd` files or
  the coding bit.** Setting the coding flag by any means cannot work while the
  property stands ([`docs/12`](12-hmi-variant-and-eol-config.md) §3.2). The fix
  is `-Dmedia.config.bt=installed` in `lsd.sh` — one line, but a write to
  `efs-system`, and it rests on one unverified assumption (that `-D` overrides
  the properties file for this key; there are five precedents but none is
  decisive). Treat rung 8 as a **separate experiment after rung 7 succeeds**,
  not as part of this PoC.

  The two older observations below remain relevant to *how the UI will behave
  once the gate is open*, and are kept for that reason:

  *Against:* the HN+ engineering menu has an `[RW]` choice **"A2DP Activation"**
  bound to `per 1 0x000F0026`, and our `Bluetooth.esd` **does not have it** —
  376 bytes vs 449, with the 73-byte delta being exactly that block
  ([`docs/08`](08-efs-system-analysis.md) §2). There is no toggle to flip.

  *For:* the HMI genuinely models phone→car Bluetooth audio. `lsd.jxe` contains
  `MT_BT` and `MT_RCP` ("remote player"), an `audiostream/AudioStreamContent`
  path, `ConnectAudioSourceCommand` / `isAudioSourceConnected` /
  `supportsDiscoveredDeviceAudioSource` / `supportsDiscoveredDeviceAvrcpTarget`,
  dedicated audio-accessory device filters and search buttons, and fully
  localised user-facing strings ("Find new BT audio device", "Neues
  BT-Audiogerät suchen"). The native `MMI3GApplication` carries
  `STORAGETYPE_A2DP`, `SC_A2DP` and `ST_AVRCP_CONTROLLER`.

  So the UI exists; only the engineering toggle was removed. Because `.esd`
  files are plain text and our own `lsd.sh` reads them from
  `/HBpersistence/engdefs` (verified), the HN+ block can be **added back
  cheaply and reversibly** — but a `.esd` is only a *view*, and whether
  `per 1 0x000F0026` is backed by anything in our build is **unknown**. An
  attempt to settle it by searching `MMI3GApplication` for that address was
  **inconclusive** and is recorded as a failed test, not as weak support.
  Long-coding (`Speedeerq` datasets, `coding_dump.sh`) remains the other lead.
- **Fails at 9 (metadata/browsing)** — distinguish the two halves. The HN+ live
  unit mounts `/dev/blk/file-4-iofsmediabt-…` on `/fs/avrcp0` with filesystem
  type `iofsmediabt`; **`iofsmediabt` appears nowhere in our firmware**, and
  there is no `iofs-mediabt.so` among our six `iofs*` drivers. So AVRCP
  *browsing* (filesystem-backed track-list enumeration) is likely unavailable on
  HNav. Transport control and current-track metadata go through the `MT_RCP`
  "remote player" path and should not depend on it. Expect play/pause/skip and a
  track title; do not expect a browsable library.
- **Fails at 2 at any point** — revert immediately (§4).

---

## 4. Revert

```sh
rm /HBpersistence/startUsrPssBss.sh
# reboot
```

Stock `PSSBSSProcess.sh` then takes the `else` branch against the untouched
factory `/mnt/sss/general/pss.cfg`. `/HBpersistence/openhnav/` can be left in
place harmlessly or removed.

Confirm the factory file was never altered:

```sh
# must still be 1905fe90d01f80572b2e667f9d27ac1fde91f411f406a265cbdb2a5c014d24fa
```

---

## 5. Risk register

| Risk | Severity | Mitigation |
|---|---|---|
| Malformed config kills `PSSBSSProcess` → no hands-free telephony | High | fallback branch in §2.4; bench unit first; rung 2 of the ladder |
| `OPP`/`SPPDUN` side effects from wholesale line-320 swap | Medium | minimal-delta variant §2.3 |
| A2DP source role confuses phone pairing | Medium | omit `A2DP_SOURCE`/`AVRCP_TARGET` on attempt 1 |
| FPGA BT audio channel is mono/8 kHz in practice | Medium | bench-test rung 7; no software fix if the DMA channel is narrow — would become the strongest argument for Option C |
| Future official firmware update overwrites `sss` | Low | hook lives in `/HBpersistence`, not `sss`; re-verify after any update |
| Writing to `/HBpersistence` corrupts persistence | Low | back up `/HBpersistence` first; `oadb.dbf`, `PDL.dat`, `bss.ddb`, `addressbook.db` are the files the factory scripts themselves preserve, and `docs/06` §3.2b now has the full 34-path inventory |
| Stale `BTPriorityList.txt` confuses device/profile selection at rungs 5–7 | Medium | capture it in the pre-PoC backup so a baseline exists; read it as diagnostic data, not damage (`docs/06` §3.2b) |
| Running unreviewed toolkit scripts as root | **Discharged for shell** | all 45 scripts audited — `docs/07` §3a. No raw-flash writes anywhere in the toolkit; read-only introspection modules are safe. **Do not run `run.sh`** (§3a.2). Compiled binaries remain unreviewed and are not needed (§3a.5) |
| No root access, so none of this can be applied | **Discharged** | factory SWDL `scriptPre`/`scriptPost` is declared for `[MU9308]` with a computable CRC-32 — `docs/11`. Three cheaper hooks need no medium at all (§0.5) |
| Time lost at rung 8 chasing the wrong cause | **Pre-empted** | cause identified offline: `media.config.bt=notinstalled` in `atip.properties` — `docs/12` §3. Rung 8 is a separate experiment, not part of this PoC (§0.5a) |
| `-Dmedia.config.bt=installed` does not override the properties file | Medium | **the one unverified assumption in the rung-8 fix.** Five `lsd.sh` precedents support it but none is decisive (`docs/12` §6.1). Fallback is patching the stored, uncompressed `atip.properties` inside a copy of `lsd.jxe` (§6.2) — which depends on the unresolved JXE-loader question (§5.2) |
| Editing `lsd.sh` fills the 96 %-full `efs-system` volume | Medium | one-line edit only; observe the flash-reclaim discipline (`docs/06` §3.2a); `efs-system.efs` **does** ship in the DF package, so a stock re-flash restores it |

---

## 6. If it works

Follow-on work unlocked by the same mechanism, in order of value:

1. **AAC over A2DP.** The negotiator already understands MPEG/MPEG2 layer and
   object-type parameters. `BSS_A2DP.AdditionalDecoders` is the documented
   (commented) extension point and `/lib/dll/mmedia/mp4_parser.so` exists.
   Would materially improve quality over SBC for iPhone.
2. **48 kHz** in `SRC_Config1_frequencies`.
3. **Raise the SBC bitpool** via `InternalSbcDecoderFeatures = 0xFFFF02F0` —
   decode the bitfield first; do not guess at it.
4. **AVRCP 1.3+ metadata** — check what `BSS_AVRCP` supports beyond
   `MaxControllerConnections`.

Each is a one-line config change behind the same reversible hook, which is
what makes this the right first proof of concept for the whole project.
