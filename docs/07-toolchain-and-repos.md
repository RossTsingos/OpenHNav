# Development Toolchain & Open-Source Repository Assessment

## 1. Scope statement — read this first

`dspl1236/MMI3G-Toolkit` **has** now been fetched and reviewed, in two forms:
the local copy `~/Downloads/MMI3G-Toolkit-2026-11-29/` (11.8 MB, built
2026-11-29 04:57 UTC, "manifest 2026-11-28, main") and the upstream repository,
cloned to `analysis/repos/mmi3g-toolkit-upstream/`. §4a below records what it
contains and what it was worth.

The remaining repositories in the brief — `50bvd/mmi3g-green-menu-activator`,
`dspl1236/PCM-Forge`, `Speedeerq/Audi-MMI-3G-Coding-Adaptation-Datasets`,
`Mr-MIBonk/M.I.B._More-Incredible-Bash`, `f-io/LIVI`, `bluez/bluez`,
`mikebrady/shairport-sync` — **have not yet been assessed**, and the "DrGER2"
reference in the brief remains unresolved (no repository of that name was
located). No claim is made about their availability, functionality or
compatibility with this firmware.

Two caveats carry over from the brief's own warning that *"previous research has
not established that all referenced modules support this exact HNav firmware"*:

- Everything in the upstream `research/` tree that concerns engineering screens
  and persistence addresses was derived from **HN+ K0942**, not HNav K0257_5.
  It is comparative material. Where this project has checked an HN+ claim
  against our own firmware, the two have already diverged once — see
  [`docs/08`](08-efs-system-analysis.md) §2.
- The toolkit's 45 shell scripts (~290 KB) have **now been audited** — see §3a.
  The project rule ("read third-party code before granting it root on the MMI")
  is satisfied for the shell layer. It is **not** satisfied for the eight
  `gemmi/` binaries and `bin/mmi_splash` / `bin/showScreen`, which are compiled
  SH-4 ELF and would need disassembly; §3a.5 explains why they do not matter for
  this project anyway.

### 1a. What the toolkit was actually worth

The single most valuable external asset found so far is
`research/F3S_FORMAT.md` (352 lines). It documents the QNX F3S structures
(`unit_info_s`, `unit_logi_s`, `boot_info_s`, variable dirents, `stat_s`), the
`iwlyfmbp` QNX-deflate container, the `inflator` resource manager, the
`/tmp/disableReclaim` write interlock, and it explicitly covers the
**MU9308 / variant 41, 20 MB, uncompressed** case — ours.

Its structures were verified byte-for-byte against our own image header before
being trusted, and they held. `tools/f3s.py` is an independent implementation
built on that reference, credited in its docstring and in
[`docs/08`](08-efs-system-analysis.md) §7. Closing the last extraction gap
is directly attributable to this document.

Upstream's two F3S tools were read in full (read-only; no firmware code
executed) before being used as a guide:

| Upstream tool | Verdict on our image |
|---|---|
| `tools/walk_f3s_efs.py` | **Does not work here** — recovers only 3 dirents (`/mnt/efs-system`, `bin`, `mmecli`), because it walks the dirent chain assuming contiguity and ours is not contiguous. |
| `tools/extract_f3s_efs.py` | **Correct strategy** — scan for every `stat_s`, walk back to the dirent header. Also handles `iwlyfmbp`-wrapped content and false positives inside large compressed blobs, which our uncompressed image does not need. |

The other high-value items are `research/PER3_ADDRESS_MAP.md` (247 lines) and
`research/GEM_COMPLETE_MAP.md` (1624 lines, 183 screens) — both from HN+, so
useful as a map of *what to look for* rather than as a description of our unit —
plus `research/firmware-extracted/` (HN+ `lsd.sh` and 184 `.esd` screens, which
made the comparison in `docs/08` §2–3 possible) and `research/live-system-dump/`
(a running HN+ unit: mount table, `df`, the live `PSSBSSProcess` command line,
`/fs/avrcp0 type iofsmediabt`).

MIT licensed. Attribution is given wherever its material is used.

### 1b. A methodology rule, learned twice

Upstream's `research/firmware-extracted/` holds HN+ files with **the same names
as ours** — `lsd.sh`, 184 `.esd` screens. Having both corpora on one disk makes
`find . -name lsd.sh` return two files that look interchangeable and are not.
This has now produced a near-miss twice:

1. `AudioManagementInputGainOffset.esd` / `AudioManagementVolumeRanger.esd` have
   their contents **transposed** between builds, which nearly became a reported
   finding that HN+ "added" 14 input-gain sliders including `MU BT Device`
   (`docs/10` §8.2). It is present on ours, under a different screen.
2. A grep across both trees interleaved HN+'s `lsd.sh` with ours and appeared to
   show our firmware configuring `onlineservices.url`, a myAudi properties file
   and an IMSI. **It does not** — those are HN+ lines, and checking resolved the
   question in the *opposite* direction, adding three confirmations that online
   services are absent from our build (`docs/03` capability #10).

**Rule: never grep a pattern across both corpora in one command.** Name the file
and its tree explicitly, and when a finding concerns a difference between builds,
print the per-file counts side by side rather than a merged match list. Both
near-misses were caught by reading output carefully rather than by any tooling
safeguard, which is not a reliable control.

## 2. Host tooling — current state

Audited on this machine (macOS 27.2.1, arm64):

| Tool | Status |
|---|---|
| `python3`, `file`, `xxd`, `shasum`, `bsdtar` | present |
| `unrar` / `unar` / `7z` | **absent** |
| `binwalk` | **absent** |
| Ghidra | **absent** |
| radare2 / rizin | **absent** |
| QEMU (`qemu-system-sh4`) | **absent** |
| QNX Momentics / SH-4 cross-toolchain | **absent** |

Everything in `docs/01` and `docs/02` was obtained with Python written for
this project plus the system `file`/`xxd`/`shasum`. That was sufficient to
reach the A2DP conclusion, which is worth noting: **the decisive evidence was
in plain-text configuration, not in machine code.** Resist the pull toward
heavyweight RE tooling before exhausting the config surface.

### Tools written here

| Tool | Purpose | State |
|---|---|---|
| `tools/qnx_ifs.py` | QNX6 IFS parser/lister/extractor | working; `ifs-root` 387/387 and `ifs-emg` 201/201 entries |
| `tools/lzo1x.py` | pure-Python LZO1X + QNX block container | working; byte-exact against `imagefs_size` |
| `tools/ucl_nrv2b.py` | pure-Python UCL/NRV2B (`_8` and `_le32` bit readers) | working; `ifs-emg` byte-exact, all 177 blocks fully consumed |
| `tools/fwstrings.py` | ASCII/UTF-16LE strings + recursive regex search | working |

Lesson recorded from writing `ucl_nrv2b.py`: the first version was reconstructed
from memory of the UCL algorithm and silently conflated NRV2B with NRV2D/2E.
It decoded 23 correct bytes and then desynchronised — *plausible* output
followed by failure, which is precisely the failure mode that puts wrong
findings into documents. It was fixed against the actual UCL reference sources
(`n2b_d.c`, `getbit.h`). **Fetch the reference, don't reconstruct the
algorithm**, and build in a structural check: here, the block container's
176 × 65536 + 31,268 = `imagefs_size` identity made correctness unambiguous.

### Install priority

1. **`unar`** (`brew install unar`) — needed to re-extract T/AS/CC from the
   `.rar` originals instead of relying on the `~/.Trash` copies. Handles the
   Cyrillic filename correctly.
2. **Ghidra** — SH-4 (`SuperH4:LE:32`) support is built in. Required for any
   claim about `PSSBSSProcess` or `MMI3GApplication` *behaviour*; today all
   binary claims in this repo are strings/symbol evidence only, and are
   labelled as such.
3. **`binwalk`** — for `SystemFPGA.hbbin` and the `BTHS` blobs.
4. **QNX 6.x SH-4 toolchain** — the hard dependency, and the gate on
   capability #11 (native custom apps). QNX 6.3/6.4 SDP with the SH-4 target
   is no longer distributed by BlackBerry. Without it, Option A is limited to
   configuration and Java; with it, new native services become possible.
   Treat acquisition as a research task with an uncertain outcome; **do not
   make the roadmap depend on it.**
5. `qemu-system-sh4` — useful for `procnto` experiments, but QEMU's SH-4
   machines will not model the Xilinx `0x9308` audio fabric or the NVIDIA
   display, so its value here is limited to userspace sanity checks.

### Tool to write next

An **F3S reader** for `efs-system.efs` (magic `QSSL_F3S`), now the only
remaining extraction gap. Lower stakes than `ucl_nrv2b.py` was: `efs-system`
holds application data and resources rather than the recovery path, and the
A2DP route does not depend on it.

### Hardware to acquire (new, from `docs/04`)

- **A USB-Ethernet adapter with an ASIX chipset** — `0x0b95:0x7720` (AX88772),
  `0x0b95:0x1720` (AX88172), `0x0846:0x1040` or `0x2001:0x3c05`. `devn-asix.so`
  is the **only** network driver in the emergency image, and `/etc/umass-enum.cfg`
  auto-configures these four IDs as `en5`. One adapter serves three purposes:
  emergency network recovery, capability #8, and the Option-C link.
- **A 3.3 V USB-serial adapter** for SCIF1, 115200 8N1 with RTS/CTS.

## 3. MMI3G-Toolkit (local copy) — assessment

```
~/Downloads/MMI3G-Toolkit-2026-11-29/
  bin/        mmi_splash, showScreen
  engdefs/    20 × .esd  (engineering screen definitions)
  gemmi/      gemmi_proxy, gemmi_proxy_v6, gemmi_proxy_v7, gemmi_final,
              gemmi_server.sh, gemmi_control.sh, run_gemmi.sh,
              gemmi_models_res.zip
  lib/        scripts/    (33 shell scripts)    wifi-sta/
  run.sh (20.8 KB)   uninstall.sh (5.1 KB)   copie_scr.sh   toolkit-card.txt
```

Declared modules: `system-info`, `wifi-sta`, `google-earth`,
`gauges-dashboard`, `gem-activator`, `dtc-checker`, `long-coding`,
`nav-unblocker`, `quick-health`, `can-scanner`, `gemmi-dump`, `jvm-extract`.

### Directly relevant to OpenHNav

| Asset | Relevance |
|---|---|
| `engdefs/*.esd` (20 files: `ToolkitMain`, `CodingMain`, `CodingCarConfig`, `GaugesDashboard`, `ScannerEngine*`, `ToolkitDTC`, `ToolkitSWDL`, …) | **Engineering-screen definitions — the practical route to custom OEM-style UI (capability #12).** Proof that third parties author MMI screens in this format. |
| `scripts/coding_dump.sh`, `coding_changelog.sh`, `coding_install.sh` | capture/restore factory long-coding — **required by the recovery checklist** |
| `scripts/jvm_extract.sh` | J9/`lsd.jxe` extraction — gateway to capability #11 |
| `scripts/ge_probe.sh`, `ge_deploy*.sh`, `ge_restore.sh` | green-engineering deploy/restore pattern, incl. an on-car variant |
| `scripts/gem_enable.sh` / `gem_disable.sh` / `gem_status.sh` | green menu control (already enabled on this car) |
| `scripts/nav_status.sh`, `nav_unblocker.sh`, `nav_restore.sh` | **relevant to the blank nav-DB-version issue since K0206** |
| `scripts/proclist.sh`, `syslog.sh`, `scan_shmem.sh`, `scan_log.sh`, `fullreport.sh`, `sysinfo_dump.sh` | runtime introspection — how to verify the A2DP PoC rungs on-car |
| `wifi-sta/` | capability #7; BSD-3 licensed |
| `scripts/ifconfig.sh`, `netstatus.sh`, `routetable.sh`, `dnscheck.sh` | capability #8 verification |

### Caveats — not yet discharged

- **No module has been verified against `HNav_EU_K0257_5_D1`.** The toolkit is
  generic MMI3G; some modules target MMI3G+ specifically. §3a.4 now has a
  *verified* instance of this: the `gem-activator` module's mechanism does not
  exist in our firmware.
- No toolkit module addresses A2DP. The A2DP route found here
  (`startUsrPssBss.sh`) is independent of the toolkit.

### Recommended use

Use the toolkit for **introspection, coding capture and recovery** (its
strongest, lowest-risk functions) and as the **reference pattern for `.esd`
authoring**. Do not use it as the A2DP mechanism. Do not run `run.sh` — §3a.2.

## 3a. Third-party script audit (project rule: read before root execution)

45 shell scripts, ~290 KB, read and mechanically audited. The headline is
mixed and the split is clean: **the shared library and most module scripts are
careful; the top-level installer is not.**

### 3a.1 What the toolkit never does — the reassuring part

Audited across all 45 scripts for raw-flash and partition operations:
`dd of=`, `mmi3g-flashctl`, `mkefs`, `mkifs`, `devf-*`, `mkdosfs`, destructive
`fdisk`. **Zero hits for every one.** The only `fdisk` uses are
`fdisk /dev/hd0 info` / `show` (read-only), the only `dd` is
`dd if=<logfile> bs=200 count=1` (reading a log head), and every `rm -rf`
targets the toolkit's own lock files, its own install directories, or the Google
Earth tile caches under `/mnt/img-cache/gemmi/` — never a system path.

Nothing in this toolkit can brick a unit by writing flash directly. That is a
real finding and it materially lowers the risk of using its *introspection*
modules. It never writes below `0x00780000`, so our own hard rule on `ipl` /
`fpga` / `ifs-emg` is not at risk from it.

### 3a.2 `run.sh` — do not run it

`run.sh` is the entry point the toolkit's own card instructions tell you to
execute. It is the one script in the set that is careless, and these are counts,
not impressions:

| Property | `run.sh` | What it should be |
|---|---|---|
| `mount -uw /mnt/efs-system` | **8** | — |
| `mount -ur` (back to read-only) | **0** | 8 |
| `sync` | **0** | ≥1 |
| `/tmp/disableReclaim` hold | **0** | 1 |
| Bytes written into flash `efs-system` | **~191 KB** (195,537) | — |

So it leaves the flash filesystem **mounted read-write at exit**. On a unit
whose power is removed by turning off the car — which is the normal case — that
is an unnecessary corruption exposure on the partition holding the HMI's screen
definitions and scripts. It also writes ~191 KB into a 20 MB F3S volume that
`docs/08` measured at **96% full**, with no reclaim interlock held, while
`mmi3g-flashctl` runs F3S garbage collection against it every 5 minutes.

The sharpest part: **`run.sh` sources the library that would fix all of this and
then calls none of it.** Line 13 is
`. "${SDPATH}/scripts/common/platform.sh"`, and `platform.sh` provides
`mmi_reclaim_hold` (with an EXIT trap that releases the flag even if the script
dies), `MMI_VARIANT_ID`, `MMI_VARIANT` and `MMI_TRAIN`. Grepping `run.sh` for
`MMI_VARIANT`, `MMI_TRAIN`, `mmi_reclaim_hold` and `mmi_at_exit` returns
**zero hits for all four**. The platform detection and the write interlock both
exist, in a file the installer has already sourced, and the installer ignores
them.

Two lesser problems, both cosmetic but both misleading:

- It installs `.esd` files to `${EFSDIR}/engdefs` = **`/mnt/efs-system/engdefs`**
  — the flash partition — where our own route uses writable
  `/HBpersistence/engdefs` (`docs/08` §4.1). Same screens, no flash write,
  reverts with `rm`. Ours is strictly better and it is the one the firmware's
  own JVM property points at.
- Its closing message is `Open GEM (CAR + BACK) to access new screens`. That is
  the **MMI 3G+** combination. Ours is **CAR + SETUP**, per the toolkit's own
  `gem_enable.sh` comments.

**Verdict: do not execute `run.sh`.** Nothing it does is needed. Copy the
individual module scripts that are useful, or lift their technique.

### 3a.3 Correction to an earlier reading of mine

An earlier pass over `run.sh` alone concluded the toolkit had "no compatibility
gating whatsoever", on the basis that its only platform test is
`/etc/pci-3g_9411.cfg` (line 28). **That was wrong and is withdrawn.** Line 28
selects a splash image and is cosmetic, but `scripts/common/platform.sh` carries
full variant detection that explicitly includes our hardware:

```sh
elif [ -f /etc/pci-3g_9308.cfg ]; then
    MMI_VARIANT_ID="9308"            #  ->  MMI_VARIANT="MMI3G_HIGH"
```

with `9411|9436|9478` mapping to `MMI3GP`, and RNS-850 distinguished by the
`_VW_` infix in the train name. It also documents why `run.sh` can only *echo*
`sw_trainname.txt` rather than test it: *"sw_trainname.txt is only populated on
3G+."* Our unit will report no train name there, which is expected, not a fault.

The accurate criticism is narrower and stands: the gating exists in the library
and **`run.sh` does not use it**.

`platform.sh` is also honest about its own provenance, in a comment worth
quoting because it is exactly the brief's concern:

```
# What a real unit has (probed on an A6 MMI 3G+, K0942_3, 2026-11-27):
```

Upstream's live validation was done on **3G+ / K0942** — the same platform as
all its `research/` material, and not ours. `platform.sh` is the best-written
file in the toolkit and should be read before writing any on-unit script here;
it is still not evidence about HNav.

### 3a.4 The `gem-activator` module — verified non-applicable

`scripts/gem_enable.sh` is well-behaved (it `sync`s, it remounts read-only, and
its only persistent change is one empty marker file). But its mechanism does not
apply to us. Its own comment states the claim:

```
# Creates /HBpersistence/DBGModeActive — the same file marker
# checked by both Audi MMI3GApplication and Porsche PCM3Root.
# Confirmed working on Cayenne 958 PCM 3.1 (dspl1236).
```

Checked directly against our extracted firmware — `ifs-root` (309 files),
`ifs-emg` (165 files) and `efs-system` (1766 files):

| Token | Hits in our firmware |
|---|---|
| `DBGModeActive` | **0** |
| `PagSWAct` | **0** |
| `/HBpersistence/DeveloperMode` | 2 — `MMI3GEmergencyApp` only |

**`DBGModeActive` does not appear anywhere in our firmware.** Neither does
`PagSWAct`. The marker is a Porsche PCM3 / 3G+ mechanism, and the author's note
says as much — it was confirmed on a Cayenne 958, a different platform. This is
the brief's warning (*"previous research has not established that all referenced
modules support this exact HNav firmware"*) instantiated with evidence:
**independently verified, and it does not.**

Creating that file on our unit should be harmless — nothing reads it — but it
will not do anything either. The green menu is already enabled on this car, so
nothing is lost.

Two near-misses to flag, because a careless substring search makes them look
like confirmations. Counting `DeveloperMode` and `DBGMode` as substrings returns
3 hits in `lsd.jxe` and 2 in `usr/bin/SSSProcess`. Both are **false positives**:

- `lsd.jxe` → `developerModeChoice`, `navDeveloperModeChoice`,
  `adrDeveloperModeChoice` — HMI *widget identifiers*, not a filesystem path.
- `SSSProcess` → `SAIP_ResetDbgModes`, `SAIP_SetDebugModes` — SAIP audio debug
  mode calls, unrelated to any marker file.

So [`docs/04`](04-emergency-image-analysis.md)'s statement that
`/HBpersistence/DeveloperMode` is referenced by the emergency app **and nothing
else in the entire firmware** survives the check, now on the stronger basis of
an exact-path search rather than a token search. The Phase-2 plan to create that
file first still holds.

### 3a.5 The compiled binaries — unreviewed, and irrelevant

Not audited, because they are SH-4 ELF and we have no disassembler installed
(§2): `gemmi/gemmi_proxy`, `gemmi_proxy_v6`, `gemmi_proxy_v7`, `gemmi_final`,
`mapStylesWrite`, `libembeddedearth_oncar.so`, `libmessaging.so`,
`libthirdparty_icu_3_5.so`, plus `bin/mmi_splash` and `bin/showScreen`.

They do not need auditing, because they are not usable here.
`libembeddedearth_oncar.so` identifies the whole `gemmi/` tree as **Google
Earth** support, and `docs/10` §7 established that `GoogleEarth` — along with
`OnlineTraffic`, `NavTrafficOnline`, `NavPSD` and four `Tvtpeg*` screens — is an
**HN+-only** engineering screen with no counterpart on our build. There is
nothing on this firmware for the Google Earth proxy to attach to, exactly as
with the `wifi-sta` module (`docs/03` capability #7).

**Rule going forward: no compiled third-party binary gets executed on the MMI,
bench or car, until it is disassembled.** None is currently needed, so this
costs nothing.

### 3a.6 Flash-hygiene scorecard

Useful both as a safety filter and as a model for our own scripts. `rw`/`ro` are
`mount -uw` / `mount -u -r` counts; `recl` is `/tmp/disableReclaim` handling.

| Script | rw | ro | sync | recl | Verdict |
|---|---|---|---|---|---|
| `scripts/common/platform.sh` | 0 | 0 | 0 | **4** | Best file in the toolkit — read it |
| `scripts/coding_install.sh` | 1 | 1 | 1 | 2 | Correct; the model to copy |
| `scripts/nav_restore.sh` | 1 | 0 | 1 | 2 | Holds reclaim, no ro remount |
| `scripts/nav_unblocker.sh` | 1 | 0 | 1 | 2 | Holds reclaim, no ro remount |
| `scripts/scanner_install.sh` | 1 | 0 | 1 | 2 | Holds reclaim, no ro remount |
| `uninstall.sh` | 1 | 1 | 1 | 0 | Balanced; no reclaim hold |
| `scripts/gem_enable.sh` | 2 | 1 | 0 | 0 | One unbalanced remount, no sync |
| `scripts/gem_disable.sh` | 1 | 0 | 0 | 0 | Unbalanced |
| `scripts/wifi_sta_run.sh` | 2 | 0 | 0 | 0 | Unbalanced; module N/A here anyway |
| `wifi-sta/sta-install.sh` | 2 | 0 | 0 | 0 | Unbalanced; module N/A here anyway |
| **`run.sh`** | **8** | **0** | **0** | **0** | **Do not run** |

The read-only introspection scripts (`proclist.sh`, `syslog.sh`,
`scan_shmem.sh`, `scan_log.sh`, `diskinfo.sh`, `netstatus.sh`, `snapshot.sh`,
`fullreport.sh`, `sysinfo_dump.sh`, `coding_dump.sh`, `jvm_extract.sh`,
`coding_changelog.sh`) perform **no `mount -uw` at all**. These are the modules
§3 recommends, and the audit supports that recommendation: they are safe to run
as-is.

> Worth noting for our own work: our factory-harness route needs none of them
> for a first capture. An empty `engdump/here` on a USB stick triggers the
> firmware's own `persistSysInfo.sh` (`docs/10` §5.2) — no third-party code on
> the unit at all. Prefer it for the Phase-2 baseline, and use the toolkit's
> scripts for targeted follow-ups.

## 4. Comparative upstream projects — review status

Status key: **reviewed** = files read and checked against our firmware; **partial** = one subsystem read; **cloned** = on disk, unread; **not cloned**.

| Project | Status | Finding |
|---|---|---|
| `50bvd/mmi3g-green-menu-activator` | **reviewed** (`docs/13`) | The mechanism is real on our unit: `proc_scriptlauncher` + `copie_scr.sh` are in our firmware, and the key-4100 flag is corroborated by our factory `sqlite.xml`. Its README is **wrong for HNav**: `/mnt/efs-persist` *is* `/HBpersistence`. It ships 6 unverified SH-4 binaries. **Don't run as-is; use VCDS 5F for the green menu.** |
| `PCM-Forge` | partial | `ALGORITHM_CRACKED.md` covers **Porsche PCM 3.1 activation codes and is not applicable** (I wrongly linked it to `copie_scr.sh` earlier). The other 32 research docs are unread. |
| `M.I.B._More-Incredible-Bash` | partial (`docs/11` §4) | SWDL layer only. Its route depends on forbidden skip flags. |
| `MMI3G-Toolkit` | reviewed (§1–3a) | `builder/encoder.py` cipher independently re-implemented and verified (`tools/copie_scr.py`) |
| `DrGER2/MMI3G-GEM-Enable` | not cloned | Reference resolved (credited by 50bvd) |
| `Speedeerq/…Coding-Adaptation-Datasets` | cloned | Now a dependency of `docs/12` Route C, not a standalone route |
| `LIVI`, `bluez`, `shairport-sync` | cloned / not cloned | Option C only; no bearing on the PoC |

Original planning table (from the brief), kept for reference:

| Project | Expected role |
|---|---|
| `bluez` | Reference A2DP/AVRCP semantics while debugging the QNX stack; the Linux stack on an Option-C SBC |
| `shairport-sync` | AirPlay audio on the SBC — capability #6, cheapest Option-C win |
| `LIVI` | Linux IVI patterns for Option C |
| `M.I.B. More-Incredible-Bash` | MIB-targeted, **not HNav-compatible** (brief already notes this); value is architectural — how a community toolkit structures on-unit scripting |
| `MMI3G-Toolkit`, `PCM-Forge` (dspl1236) | upstream of the local copy; check for newer modules and for anything Bluetooth-related |
| `DrGER2` | MMI3G reverse-engineering notes |
| `Speedeerq/Audi-MMI-3G-Coding-Adaptation-Datasets` | **long-coding/adaptation datasets — directly relevant to PoC rung 8** (whether a coding bit gates the Bluetooth-audio menu entry). Highest-priority repo to review. |
| `50bvd/mmi3g-green-menu-activator` | green menu already enabled; low priority |

## 5. Proposed toolchain, by phase

**Phase 1 — offline firmware analysis (current).**
Python + `qnx_ifs.py` / `lzo1x.py` / `fwstrings.py` + `ucl_nrv2b.py` (to write)
+ `unar`. No native toolchain needed.

**Phase 2 — static binary analysis.**
Ghidra with `SuperH4:LE:32`. Target `PSSBSSProcess` first, specifically the
`Bluetooth.Services` token parser and `A2DP_GcfInit`, to replace the §5/§1
hypotheses in `docs/02` with facts.

**Phase 3 — on-unit work (bench).**
No cross-compiler required: ksh scripts, text configs, `/HBpersistence`
hooks, toolkit introspection scripts. This is where the A2DP PoC lives.

**Phase 4 — custom applications.**
Java/J9 route via `lsd.jxe` + `.esd` screens — no SH-4 toolchain needed.
Native route needs QNX 6.x SH-4 SDP — acquire opportunistically, don't block on it.

**Phase 5 — Option C coprocessor.**
Ordinary Linux ARM64 development; ASIX USB-Ethernet adapter; `shairport-sync`,
`bluez`, MQTT/REST. Isolated from CAN by construction.
