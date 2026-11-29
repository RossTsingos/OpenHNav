# Engineering Screen Map (GEM) — Our Firmware, and HN+ Compared

The green engineering menu for **our** `HNav_EU_K0257_5_D1` (`8R0906961DF`)
build, recovered from the 155 `.esd` files in `efs-system` and compared
screen-by-screen against the 184-screen HN+ `K0942` corpus.

This closes the task [`docs/08`](08-efs-system-analysis.md) §1a left open: *"A
full screen-by-screen comparison has not been done — that is the next piece of
work on this image, and it is the direct route to a GEM map for our firmware
rather than for HN+."*

Parsed with `tools/esd.py` (ours).

| | Ours (HNav) | HN+ K0942 |
|---|---|---|
| `.esd` screens | **155** | 184 |
| Widgets | **659** | 875 |
| Distinct persistence items | **604** | 792 |
| Screen ids reachable from a root | **151 / 151** | — |

Widget bindings by domain:

| Domain | Ours | HN+ | What it appears to be |
|---|---|---|---|
| `per 0` | 2 | 2 | — |
| `per 1` | **444** | 578 | application / unit items (dominant) |
| `per 2` | 9 | 9 | — |
| `per 3` | 118 | 172 | CAN / vehicle coding |
| `per 4` | 6 | 11 | — |
| `per 5` | 18 | 18 | — |
| `per 7` | 20 | 20 | — |
| `per 8` | **0** | 1 | HN+ only (`Datasets_VAS` import) |
| `sys 1` | 17 | 39 | **system commands, not persistence** — §4 |

---

## 1. Three parser bugs found and fixed — earlier address lists were incomplete

Recorded because they invalidated intermediate results quoted earlier in this
project, and because anyone re-running `tools/esd.py` on an older checkout will
get different numbers.

1. **`table` widgets bind with `content per <d> 0x...`, not `value per ...`.**
   The parser only matched `value`, so **every table binding was missing** —
   including `per 1 0x000F0023` "BT HW SW info", which is directly material to
   §2. Widget count rose 656 → 659 on our corpus once fixed.
2. **`screen "Version"` inside an `export` block was matched as a screen
   *declaration*.** It is a *reference*. This clobbered `AAAVersion.esd`'s
   screen id with `"EepromFlags"`, detaching 8 version screens. The regex now
   requires an unquoted id and accepts only the first declaration per file.
3. **`tree` showed only 15 of 151 screens.** Cause was a firmware fact, not a
   parser fault — see §3.

`export` and the `sys` binding form were also absent from the widget grammar
entirely.

---

## 2. The `0x000F` Bluetooth page is live on our build

This is the substantive result, and it revises [`docs/08`](08-efs-system-analysis.md)
§2, which recorded that *"whether `per 1 0x000F0026` is backed by anything in
our build remains unknown"*.

Every `0x000Fxxxx` binding in both corpora:

| Item | Ours | HN+ | Widget | Screen | Label |
|---|---|---|---|---|---|
| `0x000F0000` | ✅ | ✅ | keyValue | `Telephony` | BT connection state |
| `0x000F0002` | ✅ | ✅ | keyValue | `Telephony` | number of connected devices |
| `0x000F0022` | ✅ | ❌ | keyValue | `Telephony` | handsfree activity |
| `0x000F0023` | ✅ | ✅ | table | `VersionBt` | BT HW SW info |
| `0x000F0024` | ✅ | ✅ | table | `BTConnectedDevices` | connected devices |
| `0x000F0026` | ❌ | ✅ | choice | `Bluetooth` | **A2DP Activation** |

**Established.** The `0x000F` page is the Bluetooth subsystem's persistence
page; it is implemented and in active use on our firmware, bound by five
distinct items across three screens. Our build populates it **up to
`0x000F0024`** — one unused slot below HN+'s A2DP toggle at `0x000F0026`.

**Still not established.** That `0x000F0026` *specifically* is backed on our
build. The page being live raises the prior considerably but does not settle it.

### 2.1 A caution that cuts the other way: item IDs are not stable across builds

"handsfree activity" is `per 1 0x000F0022` on our firmware and
**`per 1 0x0006003B` on HN+** — the same logical value, a different item ID, in
a different domain page. Harman renumbered it.

This is a genuine constraint on the whole comparative method, and it weakens one
tempting inference: even if HN+ exposes A2DP at `0x000F0026`, our build could
implement the same feature at a different ID, or not at all. **Addresses read
off HN+ screens must not be assumed valid on our build.** Where this document
cites an HN+-only address, treat it as a lead to probe, not a value to write.

### 2.2 The probe this enables — read-only, reversible, and now well-targeted

Because `.esd` files are plain text read from a writable directory
(`/HBpersistence/engdefs`, verified in our own `lsd.sh` — `docs/08` §4.1), the
backing question is directly testable **without writing anything**:

Deploy a custom screen binding **`keyValue`** widgets — deliberately *not*
`choice`, so there is no settable control and no write path — across
`0x000F0025`–`0x000F002A`, poll them, and read the result. A backed item
returns a value; an unbacked one returns an error or invalid marker. The same
sweep over `0x000F0000`–`0x000F0024`, whose items are known-live, gives the
control group that tells you what "backed" and "unbacked" each look like on
this HMI.

This is pure observation, costs one text file in persistence, and reverts with
`rm`. It belongs in [`docs/05`](05-poc-a2dp-plan.md) ahead of any `pss.cfg`
change.

### 2.3 Three free Bluetooth instruments already on our firmware

All present today, no modification, all read-only:

```
AAA7VersionBt.esd      table content per 1 0x000F0023  "BT HW SW info"   (3 rows)
BTConnectedDevices.esd table content per 1 0x000F0024  "connected devices"
Bths.esd               table content per 1 0x0000100A  "bths 1"          (7 rows)
                       table content per 1 0x0000100B  "bths 2"          (7 rows)
```

`VersionBt` is the valuable one: a 3-row hardware/software table for the
Bluetooth controller. [`docs/09`](09-bluetooth-hardware-path.md) records the
controller as reached over `/dev/serfpga1` with the **chipset unidentified**.
This screen should identify it from the dashboard, with no tooling, no serial
console and no disassembly — making it a Phase-2 task rather than a Phase-5 one.

`Bths` reads the separate BTHS handset ECU (`docs/02`) over two 7-row tables,
and sits in a *low* domain-1 range (`0x00001000`), not the `0x000F` page.

---

## 3. The hierarchy — and why `MediaBluetooth` may be unreachable

`Main.esd` declares `screen Main Main`: **the root is its own parent.** That is
a firmware fact, present identically on HN+. Treating a self-parent as a cycle
rather than a root is what orphaned 136 screens in the first `tree` run.

With that handled, **151 / 151 screen ids resolve** — but under *two* roots:

```
(top level)
  Main .......... 149 screens
(main)  <- parent not defined in this corpus
  Media  [1]
    MediaBluetooth  [1]
    MediaPlayer  [2]
  OnOff  [1]
```

`Media.esd` and `Onoff.esd` declare their parent as lowercase **`main`**, while
the root screen declares itself **`Main`**. No screen named `main` exists in
either corpus. Both builds are identical in this respect.

So either `de.audi.parser.ScreenParser` resolves parents case-insensitively, or
`Media`, `MediaBluetooth`, `MediaPlayer` and `OnOff` are **not reachable from
the live green menu at all** — four orphaned screens, not four root-level ones.

This matters because [`docs/08`](08-efs-system-analysis.md) §3 nominates
`MediaBt.esd` (`screen MediaBluetooth Media`, the SDP-record readout) as a
*"free, read-only instrument for the PoC"* and as the means of measuring rung 4.
If the `main`/`Main` mismatch is real rather than tolerated, that instrument is
**not actually reachable**, and rung 4 loses its cheapest measurement.

Unresolved, and resolvable two ways: navigate the green menu on the car and look
for a Media entry, or settle it in `lsd.jxe` by disassembling the parent lookup.
Until then `docs/08` §3's instrument is **provisional**. Flagged rather than
quietly relied upon.

---

## 4. `sys 1 0x0100` — root script execution from the engineering menu

The `script` widget does not bind a persistence item. It binds a *system
command*:

```
script
   value   sys 1 0x0100 "/scripts/myScript.sh"
   label   "Start Script"
```

`0x0100` is "run this script", with an absolute path as its argument. (One
other form exists: `JavaSys.esd` uses `sys 1 0x003 ""`, with an empty
argument — so `0x0100` is a command code in a small set, not a magic number.)

Our firmware has **17** such bindings. All 18 referenced paths:

| Path | Ships in `efs-system`? | Screen |
|---|---|---|
| `/scripts/myScript.sh` | **NO** | `Scripts` |
| `/scrips/pidin.sh` | **NO** (note the typo) | `Version` |
| `/scripts/showIPaddress.sh` | yes | `Config` |
| `/scripts/copyAddrDbToSd.sh` | yes | `Addressbook` |
| `/scripts/copyAddrTefToSd.sh` | yes | `Addressbook` |
| `/scripts/delAddrDb.sh` | yes | `Addressbook` |
| `/scripts/removeBoardbook.sh` | yes | `Browser` |
| `/scripts/removeMedia.sh` | yes | `Media` |
| `/scripts/removeNavDB.sh` | yes | `NavCopy` |
| `/scripts/listDBInfo.sh` | yes | `NavCopy` |
| `/scripts/delNavHDD.sh` | yes | `NavCopy` |
| `/scripts/reCheckNavDB.sh` | yes | `NavCopy` |
| `/scripts/setdatabase.cfg` | yes | `Nav Engineering` |
| `/scripts/backupCVAFiles.sh` | yes | `Nav Engineering` |
| `/scripts/removecal.sh` | yes | `Nav Engineering` |
| `/scripts/restorecal.sh` | yes | `Nav Engineering` |
| `/scripts/removeTracePersistency.sh` | yes | `TraceScope` |
| `/HBpersistence/audio` | — | — |

### 4.1 `Scripts.esd` is a factory-provided empty hook

```
screen  Scripts AEVTest
   script
      value  sys 1 0x0100 "/scripts/myScript.sh"
      label  "Start Script"
```

`myScript.sh` **does not ship** — verified absent from the whole `efs-system`
image. Harman shipped a green-menu button wired to a user script slot and left
the slot empty. `pidin.sh` is likewise absent, and its path is misspelled
`/scrips/` — which is itself informative: a typo that survived into production
implies the handler **passes the string through literally** rather than
composing a known-good path, because a composed path would have made the typo
inert and visible.

### 4.2 Why this is the strongest modification hook found so far

`/scripts` symlinks into the read-only flash `efs-system`
(`efs_symlinks.cfg`), so populating `myScript.sh` at its shipped path means
writing flash — which the project's reversibility rule disfavours.

That is unnecessary. The path lives **in the `.esd` file**, and `.esd` files are
read from writable `/HBpersistence/engdefs`. A custom screen can therefore bind:

```
script
   value  sys 1 0x0100 "/HBpersistence/myScript.sh"
   label  "OpenHNav"
```

giving **arbitrary root script execution from the dashboard, with every
component in writable persistence and zero flash writes.** No serial console, no
USB-Ethernet, no bench harness required to drive an experiment.

**Confidence: high but not verified.** Verified: the `script`/`sys 1 0x0100`
form is factory-used (17 instances); `.esd` files load from
`/HBpersistence/engdefs` (our own `lsd.sh`); `/HBpersistence` is writable; the
handler appears to take paths literally (§4.1). **Not verified:** that an
absolute path outside `/scripts` is accepted. Bench test before relying on it,
and per the project rule, anything placed at that path must be read first — it
runs as root.

### 4.3 `export` — a factory value-dump mechanism

A fourth binding form, 3 instances, all in `AAAVersion.esd`:

```
export
   label  "export version info"
   screen "Version"
   scope  "recursive"
```

It dumps a named screen's subtree of values recursively. The three exports cover
**version info**, **OnOffTimer info** and **EepromFlags info**. This is a
factory-sanctioned way to get coding and version state *off* the unit, and it is
directly useful for [`docs/06`](06-recovery-strategy.md) §3.2's requirement to
*"dump factory long-coding before touching anything"*. Destination not yet
determined — see §5.

### 4.4 The `job` widget runs Java classes off an SD card — a second code-execution hook

The `job` widget type was catalogued in `tools/esd.py` but unexplained. It is
now characterised, and it is the most interesting thing on this page after the
`script` hook.

It occurs **exactly once** in our 155 screens, with no address and no argument:

```
# Aevtest.esd
screen	AEVTest	Main

job
	label "scan for jobs"
```

Two things matter immediately. First, `AEVTest`'s parent is **`Main`** — the
menu root — so this screen is reachable, and so is its child `Scripts` (recall
`screen Scripts AEVTest` from §4.1). **The root-script hook and the job scanner
sit on the same reachable branch**, which removes the reachability doubt §3
raises about `MediaBluetooth` from both of them. Four other screens also parent
to `AEVTest`: `FakeAudio`, `Fcttest`, `Numlisttest`, `slidertest` — a factory
function-test branch.

Second, the widget takes no path because it **scans**. The backing machinery is
in `lsd.jxe`, and the string evidence is unusually complete:

| Evidence in `lsd.jxe` | Meaning |
|---|---|
| `de/audi/tghu/development/jobs/JobManifestScanJob` | the built-in job behind "scan for jobs" |
| `sdcard*/jobs/job.mf` | **the scan glob** |
| `job.mf`, `Jobmanifest: `, `Parsing Jobmanifest: ` | manifest file name and parse path |
| `Main-Class`, `K01c6=No Main-Class specified in manifest\: {0}` | entry point comes from the manifest |
| `de.audi.tghu.development.jobs.JobClassLoader`, `loaded from job loader (parentFirst)` | a dedicated class loader, with parent-first/child-first control |
| `JobRunner`, `JobThread`, `jobFinished`, `Thread: job failed with uncaught exception!` | jobs run on their own thread inside the live HMI JVM |
| `initBuildInJobs`, `jobTypeTable`, `jobClassDefinitions` | built-in vs. loaded job registry |

The glob resolves against the SD mounts, which `mmi3g-srv-starter.cfg` names
`sdcard1` and `sdcard2` (two slots — matching the HMI's
`updateSdCardLeftInserted` / `updateSdCardRightInserted`), and `lsd.jxe` carries
the literals `/mnt/sdcard1` and `/mnt/sdcard2`. So the scanner looks for:

```
/mnt/sdcard1/jobs/job.mf
/mnt/sdcard2/jobs/job.mf
```

**What this is: a factory mechanism for loading and running arbitrary Java
classes inside the production HMI JVM, from removable media, triggered by a
menu button, writing nothing to the unit at all.** For capability #11 (custom
native MMI applications) that is a better route than anything previously
identified — it beats editing `lsd.sh` inside the flash `efs-system` image
(`docs/08` §4.2), which was the only Java route known before and the risky one.
Reverting is removing the SD card.

**The gate, stated honestly: there is JAR-signing machinery in the same code
path, and whether it is enforced is NOT established.** Present in `lsd.jxe`:
`de/audi/tghu/development/jobs/SignerInfo`, `SignedContent`,
`com/ibm/oti/security/provider/PKCS7$SignerInfo`, `X509Certificate`,
`java.security.cert.Certificate`, `MessageDigest`, `-Digest-Manifest`,
`RSA Signature (`, `DSA Signature (`, `-----BEGIN CERTIFICATE-----`, and
`<no certificates>)`. That is a complete standard signed-JAR verification kit.

Three possibilities, and strings cannot distinguish them:

1. Signature required and verified against an Audi/Harman certificate — the
   route is closed to us without that key.
2. Signature parsed and recorded but not enforced (the `<no certificates>` and
   `(parentFirst)` strings hint at a permissive loader).
3. Enforced only for some job types.

**Resolving this needs either Ghidra on `lsd.jxe` or a bench test** — and the
bench test is nearly free: author a trivial unsigned job (`job.mf` with a
`Main-Class` that writes a file to `/fs/usb0`), put it on an SD card, press
"scan for jobs", and read the result. Add to the Phase-3 ladder *after* the
A2DP work; it is a capability-#11 experiment, not an A2DP one, and it must not
be allowed to displace the PoC.

> Contrast with §4.2 worth keeping in view: the **`script` widget has no signing
> at all** — `sys 1 0x0100` takes a path and runs it as root, and the path is
> ours to choose because `.esd` files load from writable
> `/HBpersistence/engdefs`. The script hook is unconditionally weaker-gated than
> the job hook. For getting *code* running, use the script hook; the job hook
> matters only because it runs *inside the JVM*, with access to the HMI's own
> object graph, which a shell script cannot reach.

A sibling glob confirms the pattern is a general factory convention rather than
a one-off: `lsd.jxe` also contains **`sdcard*/slideshow/*.png`**, matching the
`/HBpersistence/xSlideshow.hmi` path in the same binary, plus development
leftovers `/mnt/sdcard10t6/testbild.png` and `/mnt/sdcard10t6/fonttest.txt`
(image and font load tests from SD partition 6). Loading custom assets from
removable media is something this HMI was built to do — relevant to capability
#12 and a zero-risk first experiment.

---

## 5. Factory diagnostic scripts worth knowing about

Read from `efs-system` (project rule: read before root execution). Four are
materially useful.

### 5.1 `showIPaddress.sh` — confirms `en5` on the production image

```sh
ifconfig en5 | grep inet
```

One line, and it corroborates a load-bearing claim. `en5` as the ASIX
USB-Ethernet interface at 172.16.250.248/16 was established from `ifs-emg`'s
`umass-enum.cfg` ([`docs/06`](06-recovery-strategy.md) §2). This is the
**production** image using the same name, wired to a green-menu button on our
build (`Config` screen, HN+ moved it to a script list).

So capability #8's test needs no modification whatsoever: plug in an ASIX
adapter, press the button, read the address.

### 5.2 `persistSysInfo.sh` + `copyToUSB.sh` — a factory dump harness, trigger included

`persistSysInfo.sh` self-triggers on a **sentinel file on removable media** —
it probes `/fs/usb0..3/engdump/here` then `/fs/sd0,sd1/engdump/here`, and dumps
to `<device>/engdump/logData_state_<timestamp>/` only if one exists.

**Create `engdump/here` on a USB stick and the unit dumps system state to it.
No modification to the unit at all.** Between them the two scripts collect:

- `showmem -P -S`, `pidin info`, `pidin arg`, `ls -l /dev/shmem`
- `/dev/shmem/*.ass` → `ass/`
- **`/dev/shmem/*.bt` → `bt/`**
- `/HBpersistence/core/*.core`, `/HBpersistence/errlog/*`, `/HBpersistence/logData_*`
- `/HBpersistence/irc/*`, flushed either side by
  `/usr/bin/ircCtrl /dev/irc Startoperation 0x502 1` / `... 2`
- `motif -p MMI3GRoot` / `-p MMI3GApplication` thread names
- `cat /dev/layermanager`, `pidin -p layermanager`, `pidin -p io-display`

`.bt` files get their own dedicated handling in **both** scripts, parallel to
`.ass`. Given that `pss_hci.cfg` enables `BSS_HCI_DEBUG_ON` with
`MonitorService.LogMode = 3` ([`docs/08`](08-efs-system-analysis.md) §5), `.bt`
is **very likely the BSS/Bluetooth trace sink** — but "bt" could equally be
"binary trace", and nothing read so far names the writer. **Hypothesis, with a
clean test:** run the `pss_hci.cfg` override, then check whether new
`/dev/shmem/*.bt` files appear.

If it holds, PoC rung 0 closes end-to-end with factory parts only: Harman's own
`startUsrPssBss.sh` generates the HCI trace, and Harman's own dump harness
retrieves it to USB.

### 5.3 `/dev/layermanager` takes screenshots

```sh
echo s-shot 0 $folder/screens/s0.png  >/dev/layermanager   # screen 0
echo d-shot 16 $folder/screens/d16.png >/dev/layermanager  # layer 16
```

A writable device node that renders the live MMI display to PNG. Useful for
documenting every PoC rung, and for capability #12 GUI work. In `copyToUSB.sh`
the `s-shot` line is live; the `d-shot` lines are commented out.

### 5.4 `setipovermost.cfg` — IP over MOST, and why we will not use it

A complete factory **IP-over-MOST** bring-up, present in our firmware:

```sh
mount -T io-net -o lan=1,filter=/usr/lib/libmamacfilter.so,mac=000000000100,\
verbose=5,delay=1500 /usr/lib/dll/devn-mlb.so
waitfor /dev/io-net/en1
ifconfig en1 inet 10.0.0.100
```

A second IP path (`en1`, `10.0.0.100`) over the MOST ring via `devn-mlb.so` and
`libmamacfilter.so`, independent of USB-Ethernet. It also explains the otherwise
odd hardcoded `route add default 10.0.96.1` in `lsd.sh` (`docs/08` §4).

**Deliberately not an OpenHNav route.** It puts IP traffic on the vehicle bus,
against the project's rule to *"keep experimental connectivity services isolated
from safety-critical vehicle networks"*. USB-Ethernet on `en5` achieves the same
Option-C connectivity with no vehicle-bus exposure. Recorded because it is
evidence the platform's IP stack is real and factory-exercised — not as a plan.

Harman's own header warns it must run after `io-net` is up and that it **does
not work under `fesh` or `esh`** (so: `ksh`). Worth heeding generally, since
`startUsrPssBss.sh` is `#!/bin/fesh`.

---

## 6. HNav-only screens (4)

| Screen | Binding | Note |
|---|---|---|
| `EmergencyUpdate` | — | container, under `System` |
| `EmergencyUpdateAYes` | `button per 1 0x0005003A` **"force an emergency update"** | recovery-relevant |
| `EmergencyUpdateBNo` | — | the "No" leaf |
| `MME` | `button per 1 0x00100000`–`0x00100005` | runtime media-cluster control |

### 6.1 "Force an emergency update" — absent on HN+

```
screen Yes EmergencyUpdate
   button
      value  per 1 0x0005003A ""
      label  "force an emergency update"
```

A green-menu trigger for the emergency update path, behind a Yes/No
confirmation, **on our build and not HN+'s**. [`docs/06`](06-recovery-strategy.md)
lists *"`ifs-root` bad and updater won't start"* as needing serial console or
ASIX + telnet. This is a potential fourth route that needs neither — reachable
from the dashboard while the HMI still runs.

Unverified as to what it actually does: it may boot `ifs-emg`, or set a flag the
IPL reads, or demand prepared media. It is a **write** (a button, not a
keyValue), so unlike §2.2 this is not a free observation — bench unit only.
Added to `docs/06`.

### 6.2 `MME.esd` — runtime media-cluster activate/deactivate

```
screen MME Audiomanagement
   button value per 1 0x00100000 "activate AMFM"     label "Activate AMFM cluster"    poll 0
   button value per 1 0x00100001 "deactivate AMFM"   label "Deactivate AMFM cluster"  poll 0
   button value per 1 0x00100002 "activate CD"       label "Activate CDC cluster"     poll 0
   button value per 1 0x00100003 "deactivate CD"     label "Deactivate CDC cluster"   poll 0
   button value per 1 0x00100004 "activate DVD"      label "Activate DVDC cluster"    poll 0
   button value per 1 0x00100005 "deactivate DVD"    label "Deactivate DVDC cluster"  poll 0
```

Live activation and deactivation of media-engine clusters from the menu,
alongside `Audiomanagement`. Relevant to capability #16 and to how a Bluetooth
media source would have to register with `mme-becker`. Note the pattern: each
cluster is a *named string argument* to a shared address pair, which suggests
the handler dispatches on the string — so a `"activate BT"`-style argument is
conceivable. Entirely speculative; recorded as a question for the `MMI3GApplication`
disassembly, not as a plan.

---

## 7. HN+-only screens (33), grouped

Direct evidence of which HN+ feature sets have **no engineering-menu presence at
all** on HNav. Per §2.1 this is evidence about feature *presence*, not a source
of usable addresses.

| Group | Screens | Bears on |
|---|---|---|
| **Wi-Fi** | `WLAN`, `DiagnoseSetA00WLAN` | **capability #7** |
| **Online services** | `OnlineTraffic`, `NavTrafficOnline`, `NavPSD`, `GoogleEarth` | **capability #10** |
| **UMTS telephony** | `TelephonyDebugUMTS`, `TelephonyUMTSE2DTRIG` | #7, #9 |
| **TPEG / TV** | `Tvtpeg`, `TvtpegFilter`, `TvtpegSNITables`, `TvtpegTpegData` | #10 |
| **Gracenote** | `Gracenote` | #16 metadata |
| **Diagnostics** | `DiagnoseCode15Micro`, `DiagnoseCode17Telefon`, `DiagnoseCodeIntModules_1-2`, `DiagnoseCoding`, `DiagnoseDrive`, `DiagnoseKombi`, `DiagnoseSet0300Telefon`, `DiagnoseSet0400Media`, `DiagnoseSet1000Ami` | #13 |
| **MOST / cluster** | `MostCombi`, `MostCombiStats`, `CarZBusAssignment`, `CrossUnitCom`, `CarDeviceList_2`, `AAA9VersionFrontCtrl` | #13 |
| **Display / front panel** | `Display`, `Front` | #12 |
| **Misc** | `ConfigPacketCounter`, `TraceMMEVerbosity`, `origin` | — |

**Capabilities #7 (Wi-Fi) and #10 (modern navigation services) have zero
engineering-menu footprint on our firmware.** Combined with the absence of any
Wi-Fi driver in `ifs-root` ([`docs/03`](03-architecture-and-capability-matrix.md)),
this corroborates routing both to the Option-C Linux coprocessor rather than
attempting them natively. It also means MMI3G-Toolkit's `wifi-sta` module has
nothing on this build to attach to — consistent with it being marked
**unverified against this firmware** in [`docs/07`](07-toolchain-and-repos.md).

---

## 8. Shared screens whose bindings differ

Four distinct classes. Conflating them produces false findings, so they are
separated here.

### 8.1 Label rewording only — cosmetic

The largest class by volume and the least interesting. HN+ rewrote labels at
*identical* addresses: `'HUD: '` → `'Headup display: '`, `'RDK: '` → `'Tyre
pressure control (RDK): '`, `'APS: '` → `'Park distance control: '`, `'Mic1'` →
`'SDS Mic1'`, and so on across `CarDeviceList`, `CarProtocollSwitch`,
`CarFunctionList`, `CarZMenuOperation`, `Addressbook`, `SDS`. **No functional
difference.** HN+ is simply a later, better-labelled build.

### 8.2 Content transposed between two screens — no feature difference

`AudioManagementInputGainOffset.esd` and `AudioManagementVolumeRanger.esd` have
their contents **swapped** between the two builds. On ours, the *VolumeRanger*
screen holds the input-gain offsets and the *InputGainOffset* screen holds the
volume rangers; HN+ has them the right way round.

This matters for one specific claim: **`per 1 0x000b002a` "MU BT Device" — a
Bluetooth input-gain offset slider — is present on our firmware**, under
`AudioManagementVolumeRanger`. A naive read of the diff suggests HN+ added it.
It did not. Recorded because the file name is actively misleading on our build,
and because this is the gain control that matters if PoC rung 7 produces audio
that is audible but wrong in level.

The full offset set on ours: `MW`, `FM`, `MUCD`, `CDC`, `DAB`, `DVBT`, `TV`,
`SDARS`, `TIM`, `MU AUX`, `MU AUX ADAPT`, `MU DVD`, `MU MFP`, **`MU BT Device`**.
A per-source gain trim already exists for a Bluetooth device source.

### 8.3 Address relocation — same label, different item ID

The §2.1 hazard, in the wild:

| Label | Ours | HN+ |
|---|---|---|
| handsfree activity | `per 1 0x000F0022` | `per 1 0x0006003B` |
| OFF 1 delay (Sec) | `per 3 0x00140035` | `per 3 0x00140102` |
| OFF 2 delay (Sec) | `per 3 0x00140036` | `per 3 0x00140103` |
| Standby delay (Min) | `per 3 0x00140037` | `per 3 0x00140104` |
| Power down delay (Min) | `per 3 0x00140038` | `per 3 0x00140105` |

The `OnOffTimer` block relocated wholesale. Any cross-build address reuse must
be probed, never assumed.

### 8.4 Genuine additions and removals

Ours-only, and useful:

| Screen | Binding | Note |
|---|---|---|
| `Config` | `button per 1 0x00090002` ×2 — "Activate DHCP" / "Activate fixed IP" | direct persistence buttons; HN+ demoted these to shell scripts |
| `Config` | `keyValue per 1 0x00090003` "Active IP: " | reads the live address |
| `Config` | `table` "visible languages" | — |
| `NavEngineering` | `per 1 0x00030001` "Demo mode active", `0x00030002` "Language", `0x00030003` "metric system" | |
| `AMFMBandInfo` | `button per 1 0x000108`, `0x0001080e`, `0x0001080f` — Set Region Code Japan / Europe / North America | note the malformed first address |
| `CarCodingVehicle` | `button per 1 0x0005003e` "Update Splashscreen (according car line)" | |
| `System` | `slider per 1 0x00050040` "kind lsd" | HN+ instead has `0x00050045/46` "activate LSD developement" / "production" — see below |
| `DiagnoseSettings` | `slider per 3 0x00100060` "Displays" | |
| `NavCopy` | `script` "List HDD Database info" | |

HN+-only, within shared screens — leads to probe, not addresses to use:

| Screen | Binding | Bears on |
|---|---|---|
| `NavDiag` | `keyValue per 1 0x0003001a` **"DB_VERSION_INFO"** | the open nav-DB regression |
| `USB` | `choice per 1 0x00180008` "Hub + iPod/USB cable support" | #3 |
| `System` | `button per 1 0x00050045/0x00050046` "activate LSD developement" / "activate LSD production" | #11, #12 |
| `System` | `button per 1 0x00050043/0x00050044` connect / disconnect UMTS | #7 |
| `Config` | `keyValue per 1 0x00090003` "IP assignment: " + 8 network scripts | #8 |
| `NavMapEng` | `button per 1 0x00030094/95` Enable / Disable Satellite Images | #10 |
| `NavTmcEng` | `per 1 0x0003008b` TMC Sets; `per 1 0x0008000a`–`0x0008000d` TPEG | #10 |
| `AAA2VersionRU` | `per 1 0x00020014/15` HD Software Version 1/2 | — |
| `DABSettings` | `per 1 0x00110063`–`0x00110065` notification delays | — |
| `DiagnoseSettings` | `button per 8 0x00059000` "Trigger Import Dataset(/HBpersistence/Datasets_VAS)" | **the only `per 8` binding in either corpus** |
| `TraceScope` | `script per 1 0x000a0002` "Trace scope" | |
| `NavEngineering` | `per 1 0x000300ae` "distance unit"; script "Backup .CVA files" | |
| `TelephonyScripts` | `per 1 0x00060012` "State:" | |
| `NavCopy` | `script` "Delete Nav HDD partition" | |

Two worth singling out:

- **`DB_VERSION_INFO` (`per 1 0x0003001a`)** reads the navigation database
  version. [`docs/03`](03-architecture-and-capability-matrix.md) carries an open
  issue: *"nav DB version shows blank since K0206 — diagnose before any further
  firmware work."* HN+ has a dedicated readout for exactly this value and our
  build does not. Per §2.1 the address may not be valid on our build — but it is
  a well-aimed target for the §2.2 read-only probe, and the cheapest lead on that
  regression found so far.
- **"activate LSD developement"** — HN+ can switch the Java HMI (`lsd`) between
  development and production modes from the menu. Ours has a `slider` labelled
  *"kind lsd"* at `0x00050040`, plausibly the same selector with a different
  presentation. If that slider selects a development HMI mode, it bears directly
  on capability #11, which [`docs/08`](08-efs-system-analysis.md) §4.2 downgraded
  because our `lsd.sh` lacks HN+'s `BOOTCLASSPATH` injection block. **Read it on
  the car before concluding anything** — it is a slider, so reading its current
  value and range is informative and the §2.2 caution about writes applies.

---

## 9. Other Bluetooth, audio and trace bindings on our build

From `esd.py grep` over our 155 screens — the complete set, for PoC
instrumentation.

| Screen | Binding | Label |
|---|---|---|
| `Environment` | `keyValue per 1 0x00050038` | **Bluetooth device address** |
| `Telephony` | `keyValue per 1 0x000f0000` | BT connection state |
| `Telephony` | `keyValue per 1 0x000f0002` | number of connected devices |
| `Telephony` | `keyValue per 1 0x000f0022` | handsfree activity |
| `VersionBt` | `table per 1 0x000f0023` | BT HW SW info |
| `BTConnectedDevices` | `table per 1 0x000f0024` | connected devices |
| `Bths` | `table per 1 0x0000100a` / `0x0000100b` | bths 1 / bths 2 |
| `VolumeRangers` | `slider per 1 0x000b002a` | MU BT Device (input gain offset) |
| `MediaBluetooth` | `keyValue per 4 0x00020000` | SPD record (hex) — but see §3 |
| `Bluetooth` | `choice per 4 0x00020001` | Link key restriction active |
| `SDS` | `choice per 1 0x000d002e` | BT reference |
| `SDS` | `button per 1 0x000d0032` / `0x000d0033` | Start record / Stop record |
| `InternFBlock` | `choice per 1 0x000a0100` | **Audio Trace** |
| `InternFBlock` | `choice per 1 0x000a0104` | **Media Trace** |
| `VersionAudio` | `table` | Audio management table |

`per 1 0x00050038` "Bluetooth device address" corroborates
[`docs/09`](09-bluetooth-hardware-path.md) §2 from the HMI side: the BD_ADDR
that `libpal_bt.so` reads from `/HBpersistence/bdaddr.txt` is also surfaced in
the `Environment` screen. **Read and record it before any change** — if
`/HBpersistence` is ever wiped or cross-restored, this is the value that must
come back, or every existing pairing breaks (`docs/06` §3.2).

`0x000a0100` **Audio Trace** and `0x000a0104` **Media Trace** are runtime trace
toggles for the audio and media FBlocks. With `.bt`/`.ass` harvesting (§5.2) and
the HCI baseline from `pss_hci.cfg`, the PoC has three independent
instrumentation channels before a single functional change is made.

---

## 10. What this changes elsewhere

| Document | Change |
|---|---|
| `docs/03` | #7 and #10 corroborated as Option-C-only (§7). #12/#11: "kind lsd" slider is a new lead (§8.4). |
| `docs/05` | New read-only rung ahead of rung 0: the `0x000F` probe (§2.2). `VersionBt` identifies the chipset (§2.3). `MU BT Device` gain trim for rung 7 (§8.2). Trace toggles (§9). |
| `docs/06` | `engdump/here` USB dump harness (§5.2); `export` blocks for coding dump (§4.3); "force an emergency update" as a possible fourth recovery route (§6.1); record `per 1 0x00050038` BD_ADDR before changes (§9). |
| `docs/08` | §2's "unknown" is now "page is live, item unconfirmed" (§2). §3's `MediaBt.esd` instrument is **provisional** pending the `main`/`Main` question (§3). |
| `docs/09` | Chipset identification moves from disassembly to a dashboard read (§2.3). |
