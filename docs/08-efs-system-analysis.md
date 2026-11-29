# efs-system Analysis — F3S Extraction and Engineering Screens

Image: `MU9308/efs-system/41/default/efs-system.efs` from `HNav_EU_K0257_5_D1`
(`8R0906961DF`).

| Property | Value |
|---|---|
| Size | 20,971,520 bytes (exactly 80 × 256 KB) |
| SHA-256 | `cc84c15faaeb55cc89ff49003036dd537a215a290406745bfb79826af335d1ca` |
| Format | QNX F3S rev 3.0, little-endian (`endian 'L'`) |
| `unit_pow2` | 18 → 262,144 bytes/unit |
| `unit_total` / `unit_spare` | 80 / 1 |
| `align_pow2` | **2 → uncompressed** |
| Root extent | `(1:3)` |
| Embedded MD5 | `3523229076924ea3454f59088eeeb26c` |
| Dirent chain start | `0x40` |
| Entries recovered | **1803 — 37 directories, 1766 files** |

Extracted with `tools/f3s.py` (ours; format reference credited in §5) to
`analysis/efs/DF_efs-system/`. **This extraction was performed and verified.**

The structural self-checks all agree, which is why the extraction is reported as
a result rather than an attempt:

- `unit_total × unit_size` = 80 × 262,144 = 20,971,520 = the exact file size.
- `align_pow2 == 2` marks the uncompressed variant, independently corroborated
  by **zero** `iwlyfmbp` (QNX `deflate`) containers in the image and by the
  absence of the `inflator` resource manager from `ifs-root`. A compressed
  variant would require both.
- The first 0x60 bytes match the documented `unit_info_s` / `unit_logi_s` /
  `boot_info_s` layout field-for-field, and the first dirent decodes cleanly to
  `/mnt/efs-system` with mode `0x41fd` (directory, 0775).

**With this, no firmware image on this platform remains unreadable.** All five
are now parsed by project-local tooling: `ifs-root`, `ifs-emg` (`qnx_ifs.py` +
`lzo1x.py` + `ucl_nrv2b.py`), `efs-system` and `efs-persist` (`f3s.py`).

---

## 1. Two limitations of `tools/f3s.py` — read before using its output

Both are recorded in the tool's own docstring. Neither invalidates the file
contents; both constrain what may be inferred from them.

### 1.1 Output is flat. Paths are not recoverable.

Directory membership lives in the F3S **extent records** (`first_unit` /
`first_index`), which the reader does not follow. It is tempting to assume the
dirent stream is depth-first and attribute each file to the nearest preceding
directory. On this image that is **demonstrably wrong**: it places `lsd.sh`
under `HMITunerEvolution` rather than `lsd`, and it yields chained nonsense like
`bin/sbin`, `sbin/lsd`, `lsd/scripts`, where "parent" is really "the previous
directory in image order".

An earlier draft of the tool did exactly this. The attribution has been removed
rather than left in with a caveat, because a plausible-looking wrong path is
worse than no path. Entry names are basenames only.

### 1.2 File sizes are heuristic, and are upper bounds.

`stat_s` carries no size field — real sizes are in the extent records. The
reader takes a file's content as running from the end of its `stat_s` to the
start of the next dirent header. That range includes trailing flash padding
(`0xff`) and inter-record slack, so **every reported size is an over-estimate**.
Text files are long by a few bytes of `0xff`; binaries may be long by more.
`--strip-pad` cleans text. Never cite an extracted length as authoritative.

Where this document quotes a byte count (e.g. the 376 vs 449 byte `.esd`
comparison below) the figures are consistent between the two images and the
delta is the meaningful quantity, not the absolute.

---

## 1a. Engineering screens — 155 on HNav, 184 on HN+

```sh
python3 tools/f3s.py extract <image> <outdir> --filter .esd --strip-pad
# wrote 155 files
```

Our firmware ships **155** `.esd` engineering-screen definitions; the HN+ K0942
corpus in upstream's `research/firmware-extracted/engdefs/` has **184**. The
`Bluetooth.esd` difference in §2 is one instance of a broader feature gap rather
than a one-off.

**The full screen-by-screen comparison has now been done — see
[`docs/10`](10-engineering-screen-map.md)**, which is the GEM map for *our*
firmware: 155 screens, 659 widgets, 604 distinct persistence items, 151/151
screen ids resolved, plus the 4 HNav-only and 33 HN+-only screens grouped by
feature. It revises §2 and §3 below.

## 2. `Bluetooth.esd` — HN+ has an A2DP toggle; HNav does not

This is the clearest comparative result in the project so far, and it answers
the question PoC rung 8 was written to ask.

`efs-system:Bluetooth.esd` (ours, 376 bytes, content `@0xc03a58`) in full:

```
#############################################
#
#  Engineering Screen Dmitri
#  30.11.2006
#############################################
#######################################################
#
# SCREEN Bluetooth
#
#######################################################
screen   Bluetooth Main

choice
   value    per 4 0x00020001
   label    "Link key restriction active"
```

The HN+ `K0942` copy is 449 bytes and carries one additional block:

```
choice
   value    per 1 0x000F0026
   label    "A2DP Activation"
```

The 73-byte difference is exactly that block. **"A2DP Activation" is an HN+
engineering-menu item that was removed on HNav.**

### What this does and does not establish

**Established.** The engineering menu on our firmware has no A2DP toggle. Any
plan that assumed one could simply be found and flipped is wrong.

**Not established — and the distinction matters.** A `.esd` file is only a
*view*. It declares a widget bound to a persistence address; it does not
implement the behaviour behind it. That our file lacks the widget does not prove
the underlying persistence item `per 1 0x000F0026` is unimplemented in our
build, and conversely, adding the widget back would not create the behaviour if
the backing item does not exist.

Adding it back is nonetheless **cheap and reversible**, because `.esd` files are
plain text and our own `lsd.sh` reads them from a writable location
(§3). That makes it a low-cost experiment rather than a firmware modification.

I attempted to settle the backing question by searching `MMI3GApplication` for
the little-endian encoding of `0x000F0026`. Three hits appeared, but the
hex-dump context showed them to be `u16` table fields, and sweeping the whole
`0x000F0020`–`0x000F002F` range matched nearly every value. **Inconclusive.** It
is recorded here as a failed test, not as weak positive evidence.

### Update — the `0x000F` page *is* live on our build

[`docs/10`](10-engineering-screen-map.md) §2 supersedes the "unknown" above.
Correcting a parser bug that was dropping every `table` binding revealed that
our firmware binds **five** items in this page — `0x000F0000`, `0x000F0002`,
`0x000F0022`, `0x000F0023`, `0x000F0024` — across `Telephony`, `VersionBt` and
`BTConnectedDevices`. The page is the Bluetooth subsystem's, it is implemented,
and our build populates it to within one unused slot of HN+'s toggle.

That raises the prior substantially. It does **not** settle it, and one finding
pushes the other way: "handsfree activity" is `per 1 0x000F0022` on our build
but `per 1 0x0006003B` on HN+ — **item IDs are not stable between builds**, so
an HN+ address cannot be assumed valid here. `docs/10` §2.2 sets out the
read-only probe (`keyValue` widgets, not `choice`, swept across
`0x000F0025`–`0x000F002A` from writable persistence) that answers it without
writing anything.

---

## 3. `MediaBt.esd` — a free, read-only instrument for the PoC — **provisional**

> **Caveat added after [`docs/10`](10-engineering-screen-map.md) §3.** This
> screen declares `screen MediaBluetooth Media`, and `Media.esd` in turn
> declares its parent as lowercase **`main`** — while the root screen declares
> itself **`Main`**. No screen named `main` exists in either corpus. Either the
> parser resolves parents case-insensitively, or `Media`/`MediaBluetooth`/
> `MediaPlayer`/`OnOff` are **orphaned and unreachable from the live green
> menu**. Until that is settled on the car, treat the instrument below as
> provisional and do not let rung 4 depend on it alone.


`efs-system:MediaBt.esd` (416 bytes, content `@0xc10a14`) is **byte-identical
between HNav and HN+**:

```
screen	MediaBluetooth Media

   keyValue
   	value		int per 4 0x00020000
      format          8 hex
   	label 	"SPD record (hex)"
```

("SPD" is almost certainly a typo for SDP.) This displays the current SDP record
as an 8-digit hex value, and `lsd.jxe` contains a matching `updateCurrentSDPRecord`
method, which corroborates the reading.

Its value is that it requires **no modification at all**. It is present on our
firmware today. Reading it before and after the `pss.cfg` change in
[`docs/05`](05-poc-a2dp-plan.md) is a direct measurement of whether the SDP
record actually changed — which is precisely rung 4 of the verification ladder,
and previously the hardest rung to instrument without external tooling.

---

## 4. `lsd.sh` — our Java HMI launcher, and what it does not have

Extracted from `efs-system` (2,172 bytes reported). The lines that matter:

```sh
export LD_LIBRARY_PATH=.:/proc/boot:/lib:/lib/dll:/usr/lib:/usr/lib/dll:$JAVA_HOME/bin:/lsd
export EMP_PARAMS="xres=800,yres=480,disp=lvds,head=1,edid=/lsd/audi800x480_B2.edid"
VMOPTIONS="$VMOPTIONS -Xmca8k -Xmco8k -Xmo16384k -Xmoi0 -Xmn512k -Xmx18432k"
(sleep 120 && route add default 10.0.96.1) &
VMOPTIONS="$VMOPTIONS -Ddsi.channel=msgpassing -Ddsi.maxPacketLength=16384"
## definition directory for green engineering screens:
VMOPTIONS="$VMOPTIONS -Dde.audi.tghu.engineering.base_dir=/HBpersistence/engdefs"
VMOPTIONS="$VMOPTIONS -DImageRoot=/lsd/images"
j9 $VMOPTIONS -jxe:/lsd/lsd.jxe
```

Hardware and runtime facts confirmed from our own firmware, not inferred:

- **Display is 800×480 over LVDS**, EDID `audi800x480_B2.edid`.
- **Java heap is 18 MB** (`-Xmx18432k`), vs 13 MB on HN+. More headroom than
  expected for custom Java applications.
- A hardcoded `route add default 10.0.96.1` fires 120 s after boot.

### 4.1 Capability #12 (custom OEM-style GUI) — mechanism confirmed

`-Dde.audi.tghu.engineering.base_dir=/HBpersistence/engdefs` is **verified
present in our own launcher**. `de.audi.parser.ScreenParser` in `lsd.jxe` reads
`.esd` screen definitions from that property (defaulting to
`/mnt/flash/efs1/engdefs` when unset).

`efs_symlinks.cfg` maps `/mnt/efs-system,/engdefs,/HBpersistence/engdefs` — so
today that path is a symlink into the flash `efs-system` image, which the HN+
live dump shows running at 96% full. Replacing the symlink with a real directory
on the persist partition is a **reversible way to deploy custom engineering
screens without writing to flash at all**. This is the single most promising
confirmed extension point on the platform.

### 4.2 Capability #11 (custom native Java applications) — downgraded

HN+ `lsd.sh` extends `BOOTCLASSPATH` with `AppDevelopment.jar`, `texts.jar` and
`DSITracer.jar`, each gated on file existence — a clean, factory-provided
injection point for custom Java classes.

**Our launcher has no such block.** No `BOOTCLASSPATH` manipulation and no jar
injection. Capability #11 via Java would therefore require editing `lsd.sh`
*inside* the `efs-system` F3S image — a materially higher-risk change than
dropping files into a writable directory, and one that touches a flash image
rather than persistence.

Curiously, `DSITracer.jar` **is** present as a file in our `efs-system`; only
the launcher plumbing to load it is absent.

Our launcher also lacks the HN+ `DLinkReplacesPPP` mechanism, which on that
platform triggers a `mount -uw` remount of `efs-system` and `efs-persist`.

> A note on method: these four mechanisms initially returned zero hits because I
> searched `ifs-root`, where they do not live. Zero hits meant "not yet read",
> not "absent". Only extracting `efs-system` made the question answerable, and
> the answers above are from our own `lsd.sh`.

---

## 5. `startUsrPssBss.sh` — a factory developer script, and where it is *not*

`efs-system:startUsrPssBss.sh` (589 bytes stripped, mode 0777,
content `@0x006127d4`, extent `(25:133)`):

```sh
#!/bin/fesh
# ----------------------------------------------------------------------
#   Project    : Harman Car Multimedia System
#   (c) copyright 2005
#   Harman/becker Automotive Systems GmbH
#   File      : Startup script
#   Author    : Holger Baier
# ----------------------------------------------------------------------
echo "[>>> Starting StartUsrPssBss.sh ... <<<]"
#starting PSSBSSProcess later ()
#/usr/bin/PSSBSSProcess -f /HBpersistence/sss/general/pss.cfg -d DDS &
/usr/bin/PSSBSSProcess -f /HBpersistence/sss/general/pss_hci.cfg &
```

This is Harman's own developer override, shipped in production firmware. It
confirms the `-f <cfg>` mechanism that [`docs/05`](05-poc-a2dp-plan.md) relies
on, reveals an undocumented `-d DDS` flag, and — most usefully — shows the
factory's own intended use of the hook was **HCI logging**, not functional
change. See [`docs/09`](09-bluetooth-hardware-path.md) §4.

### 5.1 It does not ship at the override path. Confirmed, not guessed.

`PSSBSSProcess.sh` tests `/HBpersistence/startUsrPssBss.sh`. The question of
whether firmware already populates that path is a safety question for the PoC,
and `efs_symlinks.cfg` settles it:

```
/mnt/efs-persist,/,/HBpersistence
```

`/HBpersistence` **is** the root of `/mnt/efs-persist`, the writable persistence
partition. The only file-level `efs-system` → `/HBpersistence` mapping in the
entire table is `CVA/CVALUE000203b3.CVA`. There is no mapping for
`startUsrPssBss.sh`.

Therefore `/HBpersistence/startUsrPssBss.sh` resolves to the persist partition,
where no such file ships; `test -a` fails and **production takes the `else`
branch** against the factory `pss.cfg`. The copy we found lives in `efs-system`
and is inert — a template, not an active hook.

This supersedes an earlier, weaker answer based on the file's position in image
order, which the §1.1 limitation makes unreliable. The symlink table is direct
evidence and does not depend on extent resolution.

---

## 6. `MainUnit-version.txt` — authoritative expected image versions

```
# MainUnit
version = 0187
[expected_versions]
ipl-version = 1451 / fpga-version = 2020 / fpga-emg-version = 1642
ifs-emg-version = 30 / ifs-root-version = 1076 / efs-extended-version = 117
efs-system-version = 1076 / efs-persist-version = 325
```

This resolves an open note in [`docs/01`](01-firmware-inventory.md), which
flagged an `ifs-root-version` of 775 as looking stale. **1076 is the
authoritative value** for this release; 775 came from a less reliable source.

---

## 7. Format reference and credit

The F3S structure definitions and the scan strategy (locate every `stat_s`
record, walk back to its dirent header) come from `research/F3S_FORMAT.md` in
[dspl1236/MMI3G-Toolkit](https://github.com/dspl1236/MMI3G-Toolkit) (MIT), which
explicitly documents the MU9308 / `8R0906961CP` variant 41, 20 MB, uncompressed
case — the same variant as ours.

Those structures were verified byte-for-byte against our own image header
**before** any extraction was attempted or claimed. `tools/f3s.py` is an
independent implementation; the upstream `tools/walk_f3s_efs.py` and
`tools/extract_f3s_efs.py` were both read in full first (read-only, no execution
of firmware code) and informed the approach. Upstream's own walker recovers only
3 dirents on our image because the dirent chain is not contiguous — the
scan-based strategy is required.

See [`docs/07`](07-toolchain-and-repos.md) for the full repository assessment.
