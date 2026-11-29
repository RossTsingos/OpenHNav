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
5. Shell access to the unit. The green engineering menu is already enabled on
   this car; the MMI3G-Toolkit modules present locally (`gemmi`, `scripts/`)
   are the practical route. **Read every third-party script before running it
   as root** — project requirement, and these are community scripts.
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
| B | Remount `/mnt/sss` rw, edit factory `pss.cfg` in place | restore from backup; survives reboot but not a re-flash | fallback only |
| C | Patch `ifs-root.ifs`, recompute 71 CRC32 fields, re-flash | full re-flash to undo | **rejected** |

Route A is the mechanism **Harman shipped for this purpose**. `PSSBSSProcess.sh`
tests for the override file and defers to it. Using it:

- modifies no firmware image and no factory file
- bypasses no compatibility or integrity check (project requirement)
- leaves all 71 `ifs-root` CRC32 records intact, so a later official update
  still validates
- is removable in one command

Route C is explicitly rejected: it would require defeating the updater's
integrity records, which the project forbids.

---

## 2. The change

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
| 1 | Process alive with our config | `pidin` as above | hook fired |
| 2 | HFP still works | place a call | **no regression — abort if this fails** |
| 3 | A2DP resource managers exist | `ls /dev/bt/a2dpdev/ /dev/bt/avrcpdev/` | stack instantiated the profiles |
| 4 | SDP record published | phone's BT settings show the car offering an audio/media service; or `sdptool`-equivalent from another host | the actual change took effect |
| 5 | Phone connects A2DP | pair/connect from the phone | AVDTP signalling works |
| 6 | Codec negotiated | monitor via `pss_hci.cfg` HCI debug (`BSS_HCI_DEBUG_ON`) + `MonitorService` trace | SBC config accepted; check sample rate landed on 44100 |
| 7 | **Audio audible** | play music | FPGA `BT-Tr` DMA + `BtAsrcSel` path carries stereo 44.1 kHz |
| 8 | Menu entry appears | MMI → Media | HMI surfaced `STORAGETYPE_A2DP` without a coding change |
| 9 | AVRCP transport + metadata | skip/play/pause, track title | `AVRCP_CONTROLLER` functional |

### Expected failure points, and what each would mean

- **Fails at 4** — token names wrong or `Services` parsed differently than
  assumed. Try the full line 320. Then try adding bare `A2DP`,`AVRCP`.
- **Fails at 6 with a frequency error** — `SRC_Config1_frequencies` lacks
  `48000`. Add `48000` to line 409 and retry. This is the most likely
  single-line follow-up fix.
- **Fails at 7 (connects, no sound)** — audio routing, not Bluetooth. The
  `BSS_A2DP.AudioSink1` first field is a device identifier (`0`); the FPGA map
  in `/etc/mmi3g-srv-starter.cfg` and `BtAsrcSel` are the levers. This is the
  hardest rung and the one most likely to need real investigation.
- **Succeeds at 7, fails at 8** — audio streams but no menu entry. Confirms
  the §5 hypothesis in the Bluetooth analysis: the HMI gates the source on a
  car-coding byte. Pursue via long-coding (MMI3G-Toolkit `long-coding` /
  `coding_dump.sh`) and the `SC_A2DP` service-capability bit. Audio may still
  be usable by selecting a Bluetooth source another way.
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
| Writing to `/HBpersistence` corrupts persistence | Low | back up `/HBpersistence` first; `oadb.dbf`, `PDL.dat`, `bss.ddb`, `addressbook.db` are the files the factory scripts themselves preserve |
| Running unreviewed toolkit scripts as root | Medium | read before executing — project requirement |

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
