# OpenHNav

Reverse engineering and software-first modernisation of the Audi MMI 3G High
(HNav) infotainment platform.

**Vehicle:** 2010 Audi S4 B8, pre-facelift, Australian specification
**Unit:** MMI 3G High (HNav), Harman/Becker, QNX Neutrino on Renesas SH-4
**Installed firmware:** `HNav_EU_K0257_5_D1` (`8R0906961DF`)
**Nav database:** `8R0060884D_AN 5.1.3` (Australia)

---

## Headline result of the first analysis pass

**Native Bluetooth A2DP and AVRCP are already present in the firmware running
on the car. They are disabled by a single commented-out line in a plain-text
configuration file, and can be re-enabled without modifying or re-flashing any
firmware image.**

```
# /mnt/sss/general/pss.cfg
320| #Bluetooth.Services=...,A2DP_SINK,A2DP_SOURCE,AVRCP_TARGET,AVRCP_CONTROLLER,A2DP,AVRCP,HSP   <-- disabled
322| Bluetooth.Services=RFCOMM,BTHS,FBUS_RFCOMM,FBUS_L2CAP,HFPGW,IrMC,SDAP,SIMAP,SPPCRD,SPPCRD_TERM,HSP
```

Every A2DP/AVRCP configuration block *below* that line is active: SBC codec,
audio sink/source bindings, 44.1 kHz sample-rate converter, AVRCP controller,
two media players (`MEDIA_TYPE_BT_PLAYER`, `MEDIA_TYPE_BT_HEADPHONE`) and
their MOST FBlock registrations (`0x2F` A2DP, `0x2C` AVRCP). Only SDP service
publication is withheld, so a phone is never told the car can receive audio.

The change is applied through a hook Harman shipped for the purpose —
`PSSBSSProcess.sh` runs `/HBpersistence/startUsrPssBss.sh` instead of its
default launch if that file exists. Reverting is `rm` plus a reboot.

Supporting facts:

- `pss.cfg` is **byte-identical across all four firmware releases on hand**
  (T, AS, CC, DF; sha256 `1905fe90…14d24fa`), so no update in the chain
  enables A2DP and `K0257_6`/`8R0906961DQ` almost certainly will not either.
- The Bluetooth profile stack is **host-side** on the SH-4
  (`/usr/bin/PSSBSSProcess`, 423 A2DP + 604 AVRCP strings), over HCI-UART,
  with a dedicated FPGA audio DMA channel (`BT-Tr`) and a BT sample-rate
  converter register (`BtAsrcSel`). **No Bluetooth hardware limitation exists.**
- The HMI already models A2DP as a media source (`STORAGETYPE_A2DP`,
  `SC_A2DP`, `A2DP_DEVICE_CONNECTED`).
- `BTHS` is telephony/phonebook/T9, not the audio transport — it is not the
  blocker it appears to be.

Full evidence: [`docs/02-bluetooth-subsystem-analysis.md`](docs/02-bluetooth-subsystem-analysis.md).

---

## Documents

| Document | Contents |
|---|---|
| [`docs/01-firmware-inventory.md`](docs/01-firmware-inventory.md) | Archive hashes, release IDs, flash layout, verified IFS extraction, cross-release comparison, HNav vs HN+, **extraction gaps** |
| [`docs/02-bluetooth-subsystem-analysis.md`](docs/02-bluetooth-subsystem-analysis.md) | The A2DP finding, stack location, radio hardware, HMI support, the override hook |
| [`docs/03-architecture-and-capability-matrix.md`](docs/03-architecture-and-capability-matrix.md) | Platform architecture, Option A/B/C assessment, 17-capability feasibility matrix |
| [`docs/04-emergency-image-analysis.md`](docs/04-emergency-image-analysis.md) | `ifs-emg` extracted: shell, serial console, telnet root, flash tools — and the `DeveloperMode` shutdown trap |
| [`docs/05-poc-a2dp-plan.md`](docs/05-poc-a2dp-plan.md) | Executable A2DP proof-of-concept: exact edits, 9-rung verification ladder, failure interpretation, revert, risk register |
| [`docs/06-recovery-strategy.md`](docs/06-recovery-strategy.md) | Emergency image, backup priorities, restore procedures, pre-flight checklist |
| [`docs/07-toolchain-and-repos.md`](docs/07-toolchain-and-repos.md) | Host tooling state, MMI3G-Toolkit assessment, **what has not been reviewed**, phased toolchain |

## Tools

All written for this project; pure Python 3, no third-party dependencies.

| Tool | Purpose |
|---|---|
| [`tools/qnx_ifs.py`](tools/qnx_ifs.py) | QNX6 Image Filesystem parser — `startup_header`, `image_header`, dirents; `info` / `list` / `extract` |
| [`tools/lzo1x.py`](tools/lzo1x.py) | Pure-Python LZO1X decompressor + QNX startup block-container walker (`ifs-root`) |
| [`tools/ucl_nrv2b.py`](tools/ucl_nrv2b.py) | Pure-Python UCL/NRV2B decompressor, `_8` and `_le32` bit readers (`ifs-emg`) |
| [`tools/fwstrings.py`](tools/fwstrings.py) | ASCII + UTF-16LE string extraction, recursive regex symbol search |

```sh
# reproduce the ifs-root extraction (LZO1X)
python3 tools/lzo1x.py  "<pkg>/MU9308/ifs-root/41/default/ifs-root.ifs" \
                        analysis/ifs/DF_ifs-root.imagefs 0xd108
python3 tools/qnx_ifs.py extract analysis/ifs/DF_ifs-root.imagefs \
                        analysis/ifs/DF_ifs-root
# reproduce the ifs-emg extraction (UCL/NRV2B)
python3 tools/ucl_nrv2b.py "<pkg>/MU9308/ifs-emg/41/default/ifs-emg.ifs" \
                        analysis/ifs/DF_ifs-emg.imagefs 0xd108 8
python3 tools/qnx_ifs.py extract analysis/ifs/DF_ifs-emg.imagefs \
                        analysis/ifs/DF_ifs-emg
# hunt symbols
python3 tools/fwstrings.py count "a2dp|avrcp" analysis/ifs/DF_ifs-root
```

`analysis/` holds generated output and is not committed.

## Evidence standard

Every claim in these documents is marked **VERIFIED** (observed directly in
firmware on disk) or **HYPOTHESIS** (inference). Specifically:

- `ifs-root` extraction is real: 1,311 LZO1X blocks decompressing to
  **85,860,092 bytes, byte-exact against the header's `imagefs_size`**;
  387/387 directory entries parsed; 308 files written.
- `ifs-emg` extraction is real: 177 UCL/NRV2B blocks → **11,565,604 bytes,
  byte-exact against `imagefs_size`**, every block's input fully consumed;
  201/201 entries parsed; 163 files written.
- All binary-level claims are **string and symbol evidence only.** No
  disassembly was performed — Ghidra/radare2 are not installed. Nothing here
  is sourced from decompilation.
- No firmware binary was executed on the host. All analysis was static.
- `efs-system` extraction is real: QNX F3S, 1803 entries → **37 directories and
  1766 files**. Two caveats stated at `docs/08` §1 and in the tool's docstring:
  the output is **flat** (paths are not recoverable without resolving extents)
  and file sizes are **upper bounds** (`stat_s` has no size field, so trailing
  flash padding is included). No extraction gaps remain on this platform.
- `dspl1236/MMI3G-Toolkit` **has** been fetched and reviewed (`docs/07` §1–1a).
  The other repositories in the brief have **not** been assessed yet, and
  `run.sh` / the `gemmi_*` binaries in the local toolkit are **still unread** —
  the "review before root execution" rule is not yet satisfied for them.
- Everything taken from upstream's `research/` tree derives from **HN+ K0942**,
  not our HNav K0257_5. It is comparative evidence, and it has already diverged
  from our firmware once (`docs/08` §2).

## Roadmap

### Phase 0 — secure the corpus *(do first, costs nothing)*
- [ ] Rescue T / AS / CC trees and `HN+_EU_AU3G_K0942` out of `~/.Trash` — the
      only comparative corpus, one "Empty Trash" from gone
- [ ] `brew install unar`; re-extract T/AS/CC from the `.rar` originals
      (note: `8R0906961СС.rar` uses Cyrillic `С`)
- [ ] Re-download `K0257_6` / `8R0906961DQ` — current `.rar` is **0 bytes**;
      only a partial `.part` exists

### Phase 1 — close the analysis gaps
- [x] `tools/ucl_nrv2b.py`; extract and inventory `ifs-emg` — **done**, see
      [`docs/04`](docs/04-emergency-image-analysis.md). Recovery is far stronger
      than assumed: shell, serial console, telnet root, flash tools.
- [x] `tools/f3s.py`; extract and inventory `efs-system` — **done**, see
      [`docs/08`](docs/08-efs-system-analysis.md). The HN+ engineering menu has
      an "A2DP Activation" toggle; **ours does not**. `MediaBt.esd` gives a free
      read-only SDP-record display for the PoC.
- [x] Establish whether Bluetooth audio is absent / disabled / proprietary /
      hardware-blocked — **done**, see
      [`docs/09`](docs/09-bluetooth-hardware-path.md). **Disabled by one
      commented config line.** The head unit has its own HCI-over-UART radio, a
      dedicated `BT-Tr` audio DMA channel and a hardware sample-rate converter
      (`BtAsrcSel`) present on our FPGA generation. The separate `BTHS` ECU has
      no A2DP and is not on the path.
- [ ] Inventory `efs-persist.efs` (ships in trees `1/`, `2/`, `3/`)
- [ ] Mine the extracted `efs-system`: all 184 `.esd` screens, the `/etc`
      overlay, `DSITracer.jar`, `components.cfg`, `qdb.cfg`
- [ ] Read `run.sh` and the `gemmi_*` binaries **before** any root execution
- [ ] Review `Speedeerq/Audi-MMI-3G-Coding-Adaptation-Datasets` for a
      Bluetooth-audio coding bit (PoC rung 8)
- [ ] Review the remaining repositories from the brief; resolve "DrGER2"
- [ ] Ghidra + SH-4: confirm the `Bluetooth.Services` token parser and
      `A2DP_GcfInit`, replacing the two open hypotheses in `docs/02`

### Phase 2 — recovery, proven *(before touching the car)*
- [ ] **`echo dummy > /HBpersistence/DeveloperMode`** — the single highest
      value/lowest risk action available. Without it the emergency system shuts
      the unit down on a countdown; the path is referenced by the emergency app
      and **nothing else in the firmware**, so it is inert in normal use.
      Do this *before* the A2DP PoC. See [`docs/04`](docs/04-emergency-image-analysis.md) §4.
- [ ] Buy an **ASIX**-chipset USB-Ethernet adapter — the only network driver in
      `ifs-emg`; also capability #8 and the Option-C link
- [ ] Acquire a bench HNav unit
- [ ] Locate the **SCIF1** serial header (115200 8N1, RTS/CTS) — `/dev/console`
      is `/dev/ser1`, so this is the recovery console
- [ ] Prepare and test a stock DF update medium
- [ ] Deliberately break `ifs-root` on the bench unit and exercise `ifs-emg`
- [ ] Back up `/HBpersistence`, `/mnt/sss/general/`; dump factory long-coding
- [ ] Electronically confirm amplifier variant (Standard vs B&O)

### Phase 3 — A2DP proof of concept
- [ ] Execute [`docs/05-poc-a2dp-plan.md`](docs/05-poc-a2dp-plan.md) on the bench unit
- [ ] Work the 9-rung verification ladder; record every rung in `notes/`
- [ ] Then, and only then, apply to the car

### Phase 4 — extend Option A
- [ ] AAC over A2DP (`BSS_A2DP.AdditionalDecoders` + `mp4_parser.so`)
- [ ] 48 kHz in `SRC_Config1_frequencies`; SBC bitpool tuning
- [ ] USB networking via `devn-asix.so` — prerequisite for Phase 5
- [ ] Read-only telemetry/diagnostics (`diagnosis.cfg`, `dev-irc`)
- [ ] Custom apps via J9 / `lsd.jxe`; OEM-style screens via `.esd`
- [ ] Diagnose the blank nav-DB version regression introduced at K0206

### Phase 5 — Option C hybrid coprocessor
- [ ] Linux SBC on USB-Ethernet + AMI audio, isolated from CAN
- [ ] AirPlay (`shairport-sync`), internet radio, MQTT/REST
- [ ] CarPlay / Android Auto — deferred; needs video injection into a 2009
      NVIDIA/MOST display chain, the hardest unsolved problem here

## Engineering rules (from the project brief, in force)

- Preserve all original factory functionality
- Do not bypass firmware compatibility or integrity checks
- **Never flash HN+ (`8R0906961FC`, main unit `MU9498`) onto this HNav unit**
- Never write flash below `0x00780000` (`ipl`, `fpga`, `fpga-emg`, `ifs-emg`)
- Prefer `/HBpersistence` hooks over partition edits over image patching
- Bench unit before vehicle
- Read third-party scripts before root execution
- Read-only telemetry first; keep experimental services off safety-critical buses
- Distinguish verified findings from hypotheses
- Never claim extraction or analysis that was not actually performed
