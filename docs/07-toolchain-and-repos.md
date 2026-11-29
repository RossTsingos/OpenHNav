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
- `run.sh` (20.8 KB) and the `gemmi_*` binaries in the local toolkit are **still
  unreviewed**. The project rule is to read third-party code before granting it
  root on the MMI; that rule has not yet been satisfied for these.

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
  generic MMI3G; some modules may target MMI3G+ or other variants.
- `run.sh` is 20.8 KB of root-executed shell and the `gemmi_*` binaries are
  unreviewed. Project rule applies: **read before root execution.** This has
  not been done.
- No toolkit module addresses A2DP. The A2DP route found here
  (`startUsrPssBss.sh`) is independent of the toolkit.

### Recommended use

Use the toolkit for **introspection, coding capture and recovery** (its
strongest, lowest-risk functions) and as the **reference pattern for `.esd`
authoring**. Do not use it as the A2DP mechanism.

## 4. Comparative upstream projects — relevance (from the brief, unverified)

Recorded for planning only; none inspected this session.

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
