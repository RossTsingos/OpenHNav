# The HMI Configuration Layer, EOL Flags, and a Second Bluetooth-Audio Gate

This document records the Java HMI's own configuration system, extracted from
inside `lsd.jxe`. It contains the most consequential correction to this
project's analysis so far:

> **`pss.cfg` is not the only thing disabling Bluetooth audio.** The HMI
> carries its own hardcoded `media.config.bt=notinstalled`, in a properties
> file compiled into `lsd.jxe`, and that setting **pre-empts the car-coding
> flag** that would otherwise control the feature. Re-enabling A2DP therefore
> requires changes at **two** layers, not one.

Nothing here contradicts [`docs/02`](02-bluetooth-subsystem-analysis.md) or
[`docs/09`](09-bluetooth-hardware-path.md) — the stack is still present, still
host-side, still backed by real hardware, and `pss.cfg` is still a genuine
gate. What changes is that the proof of concept in
[`docs/05`](05-poc-a2dp-plan.md) was incomplete, and would have produced a
confusing partial result: SDP records published, phone offering audio, and no
Bluetooth source visible in the Media menu.

---

## 1. How the finding was made reproducible

`lsd.jxe` (14.3 MB) is not only a J9 ROM image. Appended to it is an
**uncompressed ZIP** holding the HMI's configuration and text resources, plus
one member `rom.classes` (12,829,804 bytes) containing the J9 ROM class blob —
i.e. the constant pools in which every Java string literal in the HMI lives.

[`tools/jxe_resources.py`](../tools/jxe_resources.py) walks the local file
headers directly and **CRC32-verifies every entry**:

```sh
python3 tools/jxe_resources.py extract \
    analysis/ifs/DF_ifs-root/mnt/ifs-root/lsd/lsd.jxe \
    analysis/jxe/DF_lsd_resources
# -> extracted 150 entries to analysis/jxe/DF_lsd_resources (all CRC32-verified)
```

150 entries, zero rejected. This is a real extraction in the sense the project
requires: every byte written was checked against the archive's own CRC.

| Member | Bytes | What it is |
|---|---|---|
| `rom.classes` | 12,829,804 | J9 ROM classes — all Java string literals |
| `resources/atip.properties` | 5,893 | **the HMI's master configuration file** |
| `resources/sysconst/sysconst.properties` | 14,678 | **self-documenting EOL-flag reference** |
| `resources/sysconst/map.properties` | 1,969 | **EOL-flag name → numeric index** |
| `resources/sysconst/sysconst.config` | 924 | EOL-flag → properties-overlay dispatch |
| `resources/sysconst/variant.properties` | 240 | **this build's compiled-in variant** |
| `resources/sysconst/variants/*.properties` | 16 files | per-variant flag overlays |
| `resources/bundles.properties` | 3,793 | HMI bundle (application) list |
| `resources/App*/message.data`, `HMI*Evolution/strings_*.data` | — | text resources, 8 languages |

sha256 `atip.properties` = `3966d202…dcdc0c8`, `rom.classes` =
`c10faabc…72b030fc`.

## 2. The configuration architecture — VERIFIED

Four layers, resolved at HMI startup by `de.audi.atip.sysapp.SysConstManager`
(class name confirmed at `rom.classes` offset 141,718):

```
1. resources/atip.properties          base config, compiled into lsd.jxe
2. resources/sysconst/sysconst.properties   EOL-flag reference + defaults
3. resources/sysconst/variant.properties    this build's variant selection
     -> sysconst.config dispatches to variants/<name>.properties overlays
4. car coding ("realignment")         read over MOST/DSI from vehicle coding
```

Layer 4 is evidenced by `SysConstManager`'s own log strings in the constant
pool:

```
Realignment of System Constants failed! Problem with id=
Realignment of System Constants failed! Cannot access SysConst:
Unable to initialize System Constants! Reading sysconst.config failed!
Reading car coding options failed! Cannot access SysConst!
Up to date Check of System Constants failed! Problem with id=
```

### 2.1 Our build's own variant — VERIFIED

`resources/sysconst/variant.properties`:

```
#Variant High_Nav_EU
#Wed, 10 Aug 2011 11:34:57 +0200
RANGE_EOLFLAG_SUBREGION=1,2
RANGE_EOLFLAG_HU_VARIANT=5,6,7,8,9
RANGE_EOLFLAG_HFP_ACTIVATION=0,1
RANGE_EOLFLAG_NAD=0,1

EOLFLAG_HU_VARIANT=5
EOLFLAG_SUBREGION=1
EOLFLAG_HFP_ACTIVATION=1
```

and `atip.properties` ends with `variant.label=High_Nav_EU` and
`ReleaseLabel=Integration_AU_MMI3G_11320P`.

Three facts worth recording:

- **`ReleaseLabel` carries `AU`.** Independent confirmation, from inside the
  HMI application, that this is the Australian integration build — consistent
  with `region2 = "RoW"` in `metainfo2.txt`.
- **`EOLFLAG_HU_VARIANT=5` → `variants/high_nav_eu_rdw.properties`** via
  `sysconst.config`. Australia runs the *EU* head-unit variant, not a separate
  one.
- **`RANGE_EOLFLAG_HU_VARIANT=5,6,7,8,9`** — this build will only accept
  high-nav variants. The `basic_bt_*` variants (2, 3) are out of range for it,
  which is a software-level restatement of the project rule about not crossing
  hardware variants.

### 2.2 The dispatch table — VERIFIED

`resources/sysconst/sysconst.config`:

```
EOLFLAG_HU_VARIANT 1  variants/basic_eu.properties
EOLFLAG_HU_VARIANT 2  variants/basic_bt_eu.properties
EOLFLAG_HU_VARIANT 3  variants/basic_bt_nar.properties
EOLFLAG_HU_VARIANT 4  variants/basic_nav_jp.properties
EOLFLAG_HU_VARIANT 5  variants/high_nav_eu_rdw.properties      <-- ours
EOLFLAG_HU_VARIANT 6  variants/high_nav_nar.properties
EOLFLAG_HU_VARIANT 7  variants/high_nav_jp.properties
EOLFLAG_HU_VARIANT 8  variants/high_nav_cn.properties
EOLFLAG_HU_VARIANT 9  variants/high_nav_kor.properties
EOLFLAG_HU_VARIANT 10 variants/basic_nav_eu.properties
EOLFLAG_HU_VARIANT 11 variants/basic_nav_phone_eu.properties
EOLFLAG_HU_VARIANT 15 variants/high_phone_eu_rdw.properties

EOLFLAG_HFP_ACTIVATION 1 variants/hfp_active.properties
EOLFLAG_NAD            1 variants/nad_active.properties
EOLFLAG_NAVI           1 variants/nav_active.properties

# EOLFLAG_SUBREGION 1 subregions/eu.properties
# EOLFLAG_SUBREGION 2 subregions/agcc.properties
```

So **a coding flag selects a properties overlay, and overlays can set further
flags.** `hfp_active.properties` is the clearest example:

```
# this properties file is evaluated, when the HFP_ACTIVE flag is set.
# In this case enable Phone and Addressbook application
EOLFLAG_PHONE=1
EOLFLAG_ADR=1
```

Our `variant.properties` sets `EOLFLAG_HFP_ACTIVATION=1`, so Phone and
Addressbook are on — which matches the car.

Note the two `EOLFLAG_SUBREGION` lines are **commented out** while
`variant.properties` still sets `EOLFLAG_SUBREGION=1`. The flag is read, but
dispatches to nothing on this build.

**None of the 16 variant overlays sets `media.config.bt`** (verified by
recursive grep over the extracted `resources/` tree: the only hit in the entire
archive is `atip.properties:229`). There is no variant of this build in which
Bluetooth media is switched on by the overlay mechanism.

## 3. The second Bluetooth-audio gate — VERIFIED

`resources/atip.properties` lines 223–229, verbatim:

```properties
#
# No BlueTooth media for SOP1
#
# allowed values: notinstalled, installed
# if defined as empty string, the setting is read from car coding
#
media.config.bt=notinstalled
```

Read that comment carefully, because the whole finding is in it:

1. The allowed values are `notinstalled` / `installed`.
2. **Only if the value is the empty string is car coding consulted.**
3. "No BlueTooth media for SOP1" — SOP = Start of Production. This was a
   launch-time decision, and it is still here in a build stamped
   *10 Aug 2011*, four years into the platform's life.

### 3.1 It is live code, not a dead key

The project rule is to distinguish verified findings from hypotheses, and
"a config key exists" is not the same as "a config key is read". Both halves
of the mechanism exist as **code constants** in `rom.classes`, separate from
the properties text blob:

| Offset | Constant | Nearest class |
|---|---|---|
| 1,734,586 | `media.config.bt` | `de.audi.atip.sysapp.SysConstManager` |
| 978,248 | `media.config.usb` | `de.audi.tghu.media.app.MediaContent` (+63 B) |
| 978,292 | `media.config.aux` | `de.audi.tghu.media.app.MediaContent` |
| 978,266 | `notinstalled` | — the comparison literal |
| 978,280 | `installed` | — the comparison literal |
| 978,232 | `installedList` | — the resulting collection |

The `media.config.bt` constant sits in `SysConstManager`'s pool immediately
beside its media-flag readers:

```
1734440  SysConstManager#readSDSOptions(): setting EOL flag SDS present
1734504  sds.force.enabled
1734524  SysConstManager#readSDSOptions(): trying to read SDS options
1734586  media.config.bt            <-- here
1734604  readMediaAPTImportFlags
1734630  readMediaImportFlags
1734652  readAMIFlags
1734666  readPhoneFlags
```

and the matching EOL flag is a real constant too, in three forms:

```
1692560  EOLFLAG_MEDIA_DEVICES_BLUETOOTH_PRESENT
1692602  EOLFLAG_MEDIA_DEVICES_BLUETOOTH_NONE
1697040  EOLFLAG_MEDIA_DEVICES_BLUETOOTH_INDEX
```

`sds.force.enabled` on the line above `media.config.bt` is the pattern's own
precedent: **a property that forces an EOL flag on**, in a method whose log
message is literally "setting EOL flag SDS present". `media.config.bt` is the
same mechanism applied to Bluetooth media.

**Caveat, stated plainly:** J9 ROM class constant pools are laid out
contiguously per class, so adjacency is strong evidence of the owning class but
not proof. The `MediaContent` attribution (+63 bytes to the class name) is
solid; the `SysConstManager` attribution rests on its own log strings naming
the class, which is almost as good. No bytecode was disassembled. What is
**certain** is that both literals exist as code constants independent of the
properties file, which is the point that matters: the key is read.

### 3.2 Consequence: the coding bit alone cannot work

[`docs/07`](07-toolchain-and-repos.md) flagged "find a Bluetooth-audio coding
bit in the Speedeerq datasets" as the highest-priority outstanding repo task,
and [`docs/05`](05-poc-a2dp-plan.md) carries it as PoC rung 8.

**That rung cannot succeed on its own, and now we know why from our own
firmware rather than by trial on the car.** `media.config.bt` is defined as
`notinstalled`, not as the empty string, so `SysConstManager` never reads the
vehicle's `EOLFLAG_MEDIA_DEVICES_BLUETOOTH`. Setting that coding bit — by any
means, VCDS or otherwise — changes nothing while the properties value stands.

This is a genuinely useful negative result. It converts an open-ended hunt
through third-party coding datasets into a specific, ordered dependency.

### 3.3 The gate stack, as now understood

| Layer | Component | State on our build | Effect if left alone |
|---|---|---|---|
| Profile / SDP | `pss.cfg` `Bluetooth.Services` | A2DP+AVRCP tokens **commented out** | phone is never told the car can receive audio |
| HMI media model | `atip.properties` `media.config.bt` | **`notinstalled`** | no Bluetooth source in the Media menu |
| Car coding | `EOLFLAG_MEDIA_DEVICES_BLUETOOTH` (index 59) | unread, because of the layer above | — |
| Hardware | HCI UART, `BT-Tr` DMA, `BtAsrcSel` ASRC | **present and capable** | no blocker ([`docs/09`](09-bluetooth-hardware-path.md)) |

All three software layers must be addressed. The hardware layer needs nothing.

## 4. The EOL-flag table — a complete feature map of this unit

`sysconst.properties` is self-documenting: every flag with its named
enumeration values. `map.properties` gives each flag a numeric index, 1–62,
62 flags total. Together they are a complete map of what the HMI believes is
configurable about the car.

**Important reading caveat:** `sysconst.properties` holds *reference defaults*
(nearly all `=1`), not our vehicle's live values. Live values come from layers
3 and 4 of §2. Do not read `EOLFLAG_MEDIA_DEVICES_BLUETOOTH=1` in that file as
"our car has it enabled" — it means "1 denotes PRESENT".

Flags directly relevant to this project:

| Index | Flag | Values | Why it matters here |
|---|---|---|---|
| 59 | `EOLFLAG_MEDIA_DEVICES_BLUETOOTH` | 0 NONE, 1 PRESENT | **the A2DP coding bit** (§3) |
| 43 | `EOLFLAG_DEVICES_BLUETOOTH` | 0 NONE, 1 PRESENT | Bluetooth *phone* presence — distinct flag, do not confuse |
| 60 | `EOLFLAG_MEDIA_DEVICES_USB` | 0 NONE, 1 PRESENT | capability #3 |
| 2 | `EOLFLAG_AMP` | 0 NONE, **1 STANDARD, 2 BOSE** | **answers the amplifier pre-flight item by reading one flag** |
| 44 | `EOLFLAG_DEVICES_WLAN` | 0 NONE, 1 PRESENT | the flag exists even though no Wi-Fi driver does — corroborates capability #7's downgrade |
| 42 | `EOLFLAG_DEVICES_AUX` | 0/1 | the AMI/aux path Option C depends on |
| 57 | `EOLFLAG_MEDIA_FILE_IMPORT` | 0 DISABLED, 1 ENABLED | jukebox import |
| 58 | `EOLFLAG_MEDIA_RIPPING` | 0 DISABLED, 1 ENABLED | CD ripping |
| 55 | `EOLFLAG_HFP_ACTIVATION` | 0/1 | set to 1 on our build (§2.1) |
| 56 | `EOLFLAG_NAD` | 0/1 | the telematics module we do not have |
| 52 | `EOLFLAG_HU_VARIANT` | 1–15 | **5 on our build; do not change** |
| 33 | `EOLFLAG_SDS` | 0/1 | speech dialog; `sds.force.enabled` forces it |

The table also knows our car specifically: `EOLFLAG_HU_VEHICLETYPE_B8` is one
of the enumerated vehicle types (alongside `C6`, `C7`, `D3`, `D4`, `Q5`, `Q7`,
`TT`, `AU250`, `AB2`), with `EOLFLAG_HU_VEHICLE_LINE_S` among the trim lines.

### 4.1 Where the HMI reads car coding from

`SysConstManager`'s pool also names the coding addresses it reads, which is a
map of which vehicle-coding locations drive which features:

```
AMI_ACTIVATION_PATH          MEDIA_IMPORT_RIPPING_PATH
APP_DEACTIVATION_PATH        MEDIA_APT_IMPORT_RIPPING_PATH
MFL_PRESENT_PATH             hfpActivationAddress
VehicleDerivatAddress        VehicleModelLineAddress
ConfigurationLineAddress     SteeringWheelDerivatAddress
HWVersionAddress             APP_DEAKTIVATION_NAV_MASK
                             APP_DEAKTIVATION_SDS_MASK
```

`APP_DEACTIVATION_PATH` with per-application masks is notable: the HMI can be
told to deactivate whole applications from coding. Read-only interest for now,
per the project rule — but it is the mechanism to understand before any
capability-#13 work.

### 4.2 FSC — the `docs/06` hypothesis, upgraded

[`docs/06`](06-recovery-strategy.md) §3.2b recorded `/HBpersistence/FSC` as a
**HYPOTHESIS** — "if HNav gates optional features through FSC". The constant
pool now shows FSC is managed by this same subsystem:

```
1735440  includesFSC
1735454  triggerFSCReread
1735472  getFSC
1735480  setFSC
1735488  logFSC
1735502  softwareEnabling
1735528  Fw.SysApp.FSC
```

`softwareEnabling` sitting beside `getFSC`/`setFSC`/`triggerFSCReread`
substantially strengthens the hypothesis: **FSC is a software-enabling
container with a re-read trigger and a setter.** It is still a hypothesis as to
whether anything *we* want is gated by it.

> **The do-not-modify instruction stands, and is now firmer.** There is a
> `setFSC`, which means the platform can write it, which means a wrong write is
> plausible rather than theoretical. Back `/HBpersistence/FSC` up; read it;
> never write it. Nothing in the A2DP plan depends on it.

## 5. `DevJXEPath` — a developer JXE slot, and green-menu install/delete buttons

`atip.properties` lines 199–204:

```properties
#
#Developer JXE Path
#
# used in EB internal addons to red engineering menus
#
DevJXEPath=/HBextended
```

`/HBextended` is `/mnt/efs-extended` (`efs_symlinks.cfg:27`), the **writable**
partition that also carries `sss/general/pss.cfg`.

The green menu's implementation, `de.audi.tghu.redengineering.app.EngineeringApp`,
has the matching machinery — from its constant pool at 466,104–467,838:

```
installJXE                      engInstallJxeButton
deleteJXE                       engDeleteJxeButton
setUnsupportedDevelopmentBuild  engActivateGreenEngMenuButton
greenEngineeringModeChoice      engShowDeveloperMenuChoice
ProcessExecuter                 Execute command:
```

and the paths it works with:

```
467488  Copy command:
467504  cp c:\HBextended\source\lsd.jxe c:\HBextended\lsd.jxe   (PC-simulator form)
467560  /bin/cp -V
467574  /fs/sd1/lsd.jxe
467592  /fs/sd0/lsd.jxe
467610  /fs/usb0/lsd.jxe
467658  /lsd2.jxe
467670  /lsd.jxe
```

So: **the green menu has an "install JXE" button that copies a replacement
`lsd.jxe` off SD card slot 1, SD card slot 2 or a USB stick into
`/HBextended`, by shelling out to `/bin/cp -V` via `java.lang.Process`, and a
"delete JXE" button that undoes it.** Two destination slots exist,
`/HBextended/lsd.jxe` and `/HBextended/lsd2.jxe`.

### 5.1 Corroboration from an entirely separate source

[`docs/11`](11-swdl-root-entry.md) §3.3: our factory `preUpdateScript` contains

```ksh
rm -f /HBpersistence/lsd.jxe /HBextended/lsd.jxe /HBextended/lsd2.jxe >/dev/null
```

under the comment `# Delete all JXE files at /HBpersistence and /HBextended`.
Harman would not spend a line of a CRC-protected factory update script removing
files from three paths unless the platform loads them. Two independent
artefacts — the HMI's own constant pool and the updater's shell script — agree
that these paths are live.

### 5.2 What is NOT established, and it is the important part

**No loader that prefers `/HBextended/lsd.jxe` has been found.** Checked
directly:

- our `lsd.sh` (`efs-system`) ends with `j9 $VMOPTIONS -jxe:/lsd/lsd.jxe` —
  hardcoded, with no file-existence test anywhere in its 88 lines;
- the HN+ K0942 `lsd.sh`, checked **separately** per the no-cross-corpus-grep
  rule ([`docs/07`](07-toolchain-and-repos.md) §1b), also hardcodes
  `-jxe /lsd/lsd.jxe` and has no `/HBextended` test despite having five other
  `if [ -f ... ]` injection blocks;
- `/lsd/lsd.jxe` is pinned to the read-only root image by an overriding
  per-file symlink (`ifs-root_symlinks.cfg:107`,
  `/mnt/ifs-root,/lsd/lsd.jxe,/lsd/lsd.jxe`) even though `/lsd` itself resolves
  to `efs-system`.

Three readings remain open, and I cannot choose between them from strings
alone:

1. **`/HBextended/lsd.jxe` is an addon JXE loaded at runtime by the Java
   classloader**, not a replacement for the main image. The property comment —
   "used in EB internal addons to red engineering menus" — and the existence of
   a *second* slot (`lsd2.jxe`) both favour this. If true it is the **best
   outcome for this project**: custom Java loaded alongside the stock HMI, from
   a writable partition, with a dashboard button to install it and another to
   remove it.
2. **The buttons are staging-only** and some further step (a modified `lsd.sh`,
   or an engineering build) completes the swap. In that case the mechanism is
   real but not usable as shipped.
3. **The buttons are dead code** on this variant, like the `/scripts/myScript.sh`
   target that ships absent ([`docs/10`](10-engineering-screen-map.md) §4.2).

**Settling it is cheap and non-destructive:** put a deliberately invalid
`lsd.jxe` on an SD card, press "install JXE", and see whether the HMI logs a
load attempt — or simply read the two buttons' labels and whether they are
greyed out, which is a pure observation. Do it on the bench unit, after the
A2DP work. It must not displace the proof of concept.

### 5.3 Recovery consequence, which is not optional reading

`/HBextended` is `/mnt/efs-extended`, and **no `efs-extended.efs` ships in the
DF package** ([`docs/09`](09-bluetooth-hardware-path.md) §5). So:

> A JXE installed to `/HBextended` is **not removed by re-flashing the stock DF
> package.** The only factory mechanism that removes it is `preUpdateScript`,
> which runs *during* an update. If an installed JXE ever prevents the HMI from
> starting, the recovery is the "delete JXE" button — which needs the HMI to
> start — or a shell. That is a circular dependency, and it is why this is a
> bench-unit experiment with the serial console already working.

## 6. Changing `media.config.bt` — the options, ranked honestly

`atip.properties` is compiled into `lsd.jxe`, which lives in the read-only
`ifs-root` image. There are four conceivable routes.

### 6.1 Route A — a `-D` property on the `j9` command line *(preferred)*

`lsd.sh` already supplies properties that `atip.properties` leaves commented
out or wants overridden. Five instances, all verified by comparing the two
files:

| Key | `atip.properties` | `lsd.sh` |
|---|---|---|
| `UseIconExtractor` | `#UseIconExtractor=true` (commented) | `-DUseIconExtractor` |
| `NoTmcReadOut` | `#NoTmcReadOut=true` (commented) | `-DNoTmcReadOut` |
| `TmcWindowSize` | `TmcWindowSize=15` | `-DTmcWindowSize=15` |
| `showcombi` | `# showcombi=true` (commented) | `-Dshowcombi=true` |
| `ImageRoot` | `#ImageRoot=<dir>` (commented) | `-DImageRoot=/lsd/images` |

So `-Dmedia.config.bt=` (empty, to fall through to car coding) or
`-Dmedia.config.bt=installed` is the natural, minimal change — **one line in
`lsd.sh`**.

Cost and risk:

- `lsd.sh` resolves to `/mnt/efs-system/lsd/lsd.sh` (`efs_symlinks.cfg:5`), so
  this is a **write to `efs-system` flash** — not to `ifs-root`, and not to
  `/HBpersistence`. That makes it a *middle* risk tier: worse than the
  `pss.cfg`/`startUsrPssBss.sh` route, much better than patching `ifs-root`.
- `efs-system.efs` **does** ship in the DF package, so a stock re-flash
  restores `lsd.sh`. That is a real recovery route, unlike `/HBextended`.
- `efs-system` is reported **96 % full** with ~1817 KB free, so observe the
  flash-reclaim discipline in [`docs/06`](06-recovery-strategy.md) §3.2a and
  keep the edit to one line.
- **Unverified:** that `-D` wins over the properties file *for this key*. Five
  precedents is strong, and four of the five are keys the properties file
  comments out — which proves `-D` can *supply* a value but not that it
  *overrides* one. `TmcWindowSize` is the one case where both define it with
  the same value, which is suggestive but not decisive. **This is the single
  assumption Route A rests on, and it should be stated as such in the PoC
  plan.**

### 6.2 Route B — patch `atip.properties` inside a copy of `lsd.jxe`

The archive is **stored, uncompressed**, so the properties text can be edited
in place. A same-length edit avoids rebuilding the ZIP structure entirely.
`media.config.bt=notinstalled` is 28 bytes; so is
`media.config.bt=   installed` (16 + 3 spaces + 9) — and standard Java
properties parsing strips leading whitespace from values.

Why this is **not** preferred:

- It requires fixing the entry's CRC32 (and the ZIP structure if the length
  changes), then getting the modified JXE loaded — which depends on the
  unresolved §5.2 question. If the answer to §5.2 is reading 2 or 3, Route B
  has nowhere to deploy to without *also* doing Route A.
- Whether the HMI's properties reader is `java.util.Properties` or a custom
  parser is unverified, so the whitespace trick is a hypothesis.
- Writing a patched `lsd.jxe` into `ifs-root` is **excluded outright** — that
  is the main image with CRC records in `metainfo2.txt`.

Route B is worth having analysed because it is the fallback if Route A's
assumption fails, and because the §5.2 investigation may make it clean.

### 6.3 Route C — set the car-coding flag only

**Does not work alone**, for the reason in §3.2. It becomes *necessary* if
Route A is implemented with an empty value (`-Dmedia.config.bt=`), because then
the HMI will read `EOLFLAG_MEDIA_DEVICES_BLUETOOTH` (index 59) and that flag
must be 1.

Setting `-Dmedia.config.bt=installed` instead sidesteps coding entirely, which
is **better for a proof of concept**: fewer moving parts, nothing written to the
vehicle, and no VCDS session. Prefer `installed` for the PoC; consider the
empty-string + coding form later as the "proper" configuration.

### 6.4 Route D — `.esd` / persistence item

Not found. `media.config.bt` has no persistence binding in any of our 155
engineering screens, and none of the 604 mapped persistence items corresponds
to it. Recorded as a dead end so it is not re-investigated.

## 7. What this changes elsewhere

| Document | Change required |
|---|---|
| [`docs/02`](02-bluetooth-subsystem-analysis.md) | The headline "disabled by a single commented-out line" is **incomplete**. There are two software gates. |
| [`docs/05`](05-poc-a2dp-plan.md) | The ladder needs a `media.config.bt` step **before** expecting a Bluetooth source in the Media menu; rung 8 (coding bit) is reordered and explained. |
| [`docs/03`](03-architecture-and-capability-matrix.md) | Capability #1 keeps its feasibility but gains a second required change; #11/#12 gain the JXE slot; #13 gains the coding-address map. |
| [`docs/06`](06-recovery-strategy.md) | FSC hypothesis upgraded (§4.2); `/HBextended` recovery asymmetry added (§5.3). |
| [`docs/07`](07-toolchain-and-repos.md) | The Speedeerq coding-dataset task is **reprioritised, not cancelled** — it is now a dependency of Route C, not a standalone route. |
| `README.md` | The headline result needs the second gate stated honestly. |

## 8. Reproduction

```sh
python3 tools/jxe_resources.py extract \
    analysis/ifs/DF_ifs-root/mnt/ifs-root/lsd/lsd.jxe \
    analysis/jxe/DF_lsd_resources

sed -n '223,229p' analysis/jxe/DF_lsd_resources/resources/atip.properties
cat analysis/jxe/DF_lsd_resources/resources/sysconst/variant.properties
grep MEDIA_DEVICES analysis/jxe/DF_lsd_resources/resources/sysconst/map.properties

python3 tools/fwstrings.py grep '^media\.config\.bt$' \
    analysis/jxe/DF_lsd_resources/rom.classes
python3 tools/fwstrings.py grep 'EOLFLAG_MEDIA_DEVICES_BLUETOOTH' \
    analysis/jxe/DF_lsd_resources/rom.classes
```
