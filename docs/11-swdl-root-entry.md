# The SWDL Root-Entry Mechanism

How code gets to run as root on this unit. This document closes the gap that
[`docs/05`](05-poc-a2dp-plan.md) prerequisite #5 previously hand-waved as
"the MMI3G-Toolkit modules are the practical route" — which was not an answer,
because nothing in that toolkit explains how any of its scripts is *launched*.

Everything below is read from **our own factory firmware package**
(`8R0906961DF`, `HNav_EU_K0257_5_D1`), not inferred from another platform.

---

## 1. The answer, in one paragraph

The factory software-download (SWDL) system runs two shell scripts **off the
update medium, as root, under `/bin/ksh`**, before and after the main-unit
image is written. They are declared in `metainfo2.txt` by path, name, CRC-32
and timeout. Our own DF package ships both of them, for our own hardware
variant. The integrity check on them is **plain CRC-32** — computable, not a
signature. Using this hook with our true variant, true region and correct CRCs
is the documented factory mechanism and **requires no compatibility bypass**.

## 2. The declaration — VERIFIED

`metainfo2.txt`, `[MU9308]` device block (lines 171–179; `[MU9307]` at 140–148
is identical):

```
DeviceDescription="MainUnit (9308)"
scriptPre      = "./MU9308/preUpdateScript"
scriptPreName  = "MU-PreScript"
scriptPreCRC   = "910d36"
scriptPreMaxTime = "20"
scriptPost     = "./MU9308/postUpdateScript"
scriptPostName = "MU-PostScript"
scriptPostCRC  = "fedb0478"
scriptPostMaxTime = "60"
```

And the package `[common]` block identifies the target:

```
release   = "HNav_EU_K0257_5_D1"
vendor    = "HBAS"
variant   = "9307"
variant2  = "9308"
region    = "Europe"
region2   = "RoW"
```

`9308` is our main unit and `RoW` covers Australia. **This hook is declared for
our exact hardware by the factory, in the package already installed on the
car.**

### 2.1 The integrity check is CRC-32, and it verifies

Computed with `zlib.crc32` over the file bytes:

| File | Bytes | CRC-32 | `metainfo2.txt` | Match |
|---|---|---|---|---|
| `MU9308/preUpdateScript` | 3,340 | `00910d36` | `910d36` | **yes** |
| `MU9308/postUpdateScript` | 1,860 | `fedb0478` | `fedb0478` | **yes** |

Two conclusions:

1. The field is a **plain CRC-32 in hex with leading zeros stripped**. There is
   no signature, MAC or secret involved. A modified script's `scriptPreCRC` is
   therefore *computable*, which is what makes the compliant route in §6
   possible: the declared CRC can be made **correct** rather than skipped.
2. `MU9307/*` and `MU9308/*` are byte-identical
   (`35cc0f68…0462d7`, `1a64453f…0bef0bb`), which is why one CRC serves both.

### 2.2 Two hard constraints

- **LF line endings only.** Both scripts carry the comment
  `ATTENTION! Be sure that no CR LF is in the script (only LF is allowed)! Else
  it will not run!` — verified: neither file contains `\r\n`. A script authored
  or round-tripped on Windows will silently not execute.
- **Timeouts are enforced by declaration:** 20 s for `scriptPre`, 60 s for
  `scriptPost`. Anything slower must background itself and detach.

## 3. What the factory scripts actually do — VERIFIED, read in full

### 3.1 Source-medium dispatch (both scripts, identically)

Both read `/HBpersistence/SWDL/update.txt`, which the updater writes when it
stages an update, and resolve the medium from it:

```ksh
MetainfoRoot=/HBpersistence/SWDL
Source=`grep 'Source = ' $MetainfoRoot/update.txt`
case $Source in
    "Source = CD")  sourcePath=/fs/cd0 ;;
    "Source = SD1") sourcePath=/fs/sd0 ;;
    "Source = SD2") sourcePath=/fs/sd1 ;;
    "Source = USB") sourcePath=/fs/usb0 ;;
    *) echo Source is unknown $Source; exit;;
esac
```

then layer on `ReleasePath = ` and `UseSubDir = ` from the same file, and
recover the device name from a `[MU9xxx]=TODO` (pre) or `[MU9xxx]=DONE` /
`=NO` (post) line. `MU9307` and `MU9303` are rewritten to `MU9308` / `MU9304`,
which is how the two variants share one `tools/` directory.

Note the commented-out alternative on line 29 of `preUpdateScript`:

```ksh
# Switch the lines if you want to test with another file
MetainfoRoot=/HBpersistence/SWDL
# MetainfoRoot=.
```

Harman's own debug affordance: point `MetainfoRoot` at `.` and the script reads
`update.txt` from the medium instead of from persistence, removing the
dependency on the updater having staged anything.

### 3.2 `preUpdateScript` copies a binary off the medium and executes it

This is the part that matters most:

```ksh
function eraseOrphanedHeaders
{
    echo $1/metainfo2.txt > /tmp/SwdlMetainfoPath.txt
    # The tool couldn't open /HBpersistence/SWDL/update.txt, thus we copy it to tmp
    cp /HBpersistence/SWDL/update.txt /tmp/update.txt
    cp $1/$MUName/tools/EIH /tmp
    chmod a+x /tmp/EIH
    /tmp/EIH
}
```

`MU9308/tools/EIH` ships in our package and is:

```
ELF 32-bit LSB executable, Renesas SH, version 1 (SYSV), dynamically linked,
interpreter /usr/lib/ldqnx.so.2, with debug_info, not stripped
```

3,367,718 bytes, sha256 `8e7c1eca…3e7b8a`. **Not stripped, with DWARF debug
info** — which makes it the single most tractable reverse-engineering target in
the whole corpus, and a reference for how a native SH-4 QNX binary for this
platform is built and linked.

Two separate findings here:

- **Medium-supplied native code execution as root is factory behaviour.** The
  factory updater copies an arbitrary ELF from removable media to `/tmp`,
  `chmod a+x`-es it and runs it. No signature check on the binary at all; its
  only gate is that `preUpdateScript`'s own CRC matches.
- **Execution is gated by a marker file whose mere presence changes control
  flow:**

  ```ksh
  if [[ -a $sourcePath/$MUName/tools/run_EIH_always ]] ; then
      echo We run EIH always!
      eraseOrphanedHeaders $sourcePath
  else
      Version=`grep 'version = 0003' /etc/version/MainUnit-version.txt`
      if [[ $Version = "version = 0003" ]];then
          eraseOrphanedHeaders $sourcePath
      else
          echo Erasing is done by the app
          exit
      fi
  fi
  ```

  This is the third instance of the same platform idiom, after
  `engdump/here` ([`docs/06`](06-recovery-strategy.md) §3.2a) and
  `/HBpersistence/DeveloperMode` ([`docs/04`](04-emergency-image-analysis.md) §4):
  **an empty or near-empty file at a known path is the control surface.**

  `run_EIH_always` is 97 bytes of prose and says of itself:

  ```
  This file is used to erase orphan headers via EIH tool. Do not use this file in production builds
  ```

  It is nevertheless **present in our shipping DF package**, so EIH ran
  unconditionally on our car's last update. Worth noting as evidence that
  "production" packages carry developer affordances.

### 3.3 The rest of `preUpdateScript`

```ksh
mount -u /mnt/sss            # rw
rm -R /mnt/sss/recog/ru_RU*  # "Temp. workaround for removing obsolete language"
mount -u -r /mnt/sss         # back to ro

cp /HBpersistence/oadb.dbf      /tmp
cp /HBpersistence/PDL.dat       /tmp
cp /HBpersistence/bss.ddb       /tmp
cp /HBpersistence/addressbook.db /tmp

rm -fr /mnt/efs-persist/syslog/errlog/*
rm -f /HBpersistence/lsd.jxe /HBextended/lsd.jxe /HBextended/lsd2.jxe >/dev/null

echo scriptOK > /tmp/SWDLScript.Result
```

Four things follow:

1. It demonstrates the **correct** read-write remount idiom, with the remount
   back to read-only actually performed — the discipline the MMI3G-Toolkit's
   `run.sh` omits ([`docs/07`](07-toolchain-and-repos.md) §3a.2).
2. The four preserved files corroborate [`docs/06`](06-recovery-strategy.md)
   §3.2's critical backup list, from the factory's own judgement.
3. **It deletes `/HBpersistence/lsd.jxe`, `/HBextended/lsd.jxe` and
   `/HBextended/lsd2.jxe`.** The factory would not spend a line removing files
   from those paths unless the platform *loads* them in preference to the
   shipped HMI. This is the thread pulled in
   [`docs/12`](12-hmi-variant-and-eol-config.md) §5.
4. The completion signal is `echo scriptOK > /tmp/SWDLScript.Result` — note it
   writes **content**, not just an empty file.

### 3.4 `postUpdateScript` installs a file from the medium into persistence

Its only payload action:

```ksh
if [[ -a $sourcePath/$MUName/tools/sqlite.xml ]] ; then
    echo sqlite.xml found. Start override current settings
    cp $sourcePath/$MUName/tools/sqlite.xml /HBpersistence
fi
echo scriptOK > /tmp/SWDLScript.Result
```

So **an update medium can place an arbitrary `sqlite.xml` into
`/HBpersistence`**, and the one we ship is interesting in itself:

```xml
<TABLES ...>
  <TB_INTEGER>
    <INT_ROW STATUS="invalid">
      <!-- Engineering Menu Deactivation-->
      <KEY>4100</KEY>
      <VALUE>0</VALUE>
      <NAMESPACE>4</NAMESPACE>
    </INT_ROW>
    <INT_ROW status="invalid">
    <!-- Deaktivating CPU, Memory display in statusine -->
      <key>4103</key>
      <value>0</value>
      <namespace>4</namespace>
    </INT_ROW>
  </TB_INTEGER>
</TABLES>
```

A key/value/namespace override file for the settings database, with **two rows
concerning the engineering menu itself** — key `4100` namespace `4` labelled
"Engineering Menu Deactivation", and `4103` for the CPU/memory status-line
readout.

**Both rows ship marked `STATUS="invalid"`, i.e. inert as delivered**, and the
polarity is not established: the comment says "Deactivation" while the value is
`0`, so whether `0` means "deactivated" or "the deactivation is off" cannot be
read off the file. Note also the inconsistent case between the two rows
(`STATUS`/`<KEY>` vs `status`/`<key>`), which suggests the second row may never
have worked.

> **HYPOTHESIS, not verified:** `/HBpersistence/sqlite.xml` with key 4100 in
> namespace 4 may be a factory-supported, persistence-level control over green
> menu availability — no flash write, no `.esd` work. It is attractive because
> `postUpdateScript` will install it for us from a medium. It is **unverified
> in both direction and effect**, and it writes to the settings database, so it
> belongs on the bench unit, after the A2DP work, and after a `/HBpersistence`
> backup exists. Do not try it on the car.
>
> **Update (`docs/13` §3.2):** the *direction* is now corroborated. Our HMI's
> `tb_intvalues` row `(namespace 4, key 4100)` is the green-menu flag that
> VCDS 5F "developer mode" sets, and 1 = enabled. That also matches 50bvd's
> tool. The *effect* of `sqlite.xml` as a mechanism is still unverified.

## 4. Prior art: how the MIB community does it, and why we will not

`Mr-MIBonk/M.I.B._More-Incredible-Bash` (cloned and read; 320 files) is a
complete working implementation of the same idea on the later MIB1/MIB2
platforms. Its structure confirms the mechanism generalises:

- `_Swdlautorun.txt` at the medium root — **0 bytes**, an autorun marker (the
  same idiom as §3.2's `run_EIH_always`)
- `metainfo2.txt` declaring the script, its checksum and a timeout
- `Launcher/final/finalScript.sh`, which receives `$1` = hardware and
  `$2` = medium path, dispatches to `Launcher/stuff.sh`, and ends with
  `touch /tmp/SWDLScript.Result`

But its `[common]` block is this:

```
[common]
skipSaveTrainName          = "true"
vendor                     = "MIBonk"
skipCheckSignatureAndVariant = "true"
region                     = "Europe"
variant                    = "FM?-*-*-*-*"
release                    = "FREE for all - M.I.B. Launcher V1.2"
skipMetaCRC                = "true"
skipFileCopyCrc            = "true"
skipCheckVariant           = "true"
skipCheckRegion            = "true"
FinalScript                = "./Launcher/final/finalScript.sh"
FinalScriptChecksum        = "ba391875e14a8794b683cc02556990fcb555fe08"
FinalScriptMaxTime         = "300"
```

### 4.1 Rules determination

> **`skipCheckSignatureAndVariant`, `skipCheckVariant`, `skipCheckRegion`,
> `skipMetaCRC` and `skipSaveTrainName` are firmware compatibility and
> integrity checks, and disabling them is exactly what the project rule "Do not
> bypass firmware compatibility checks" forbids. The MIB approach is therefore
> out of scope for OpenHNav, and this is a decision on rule grounds, not a
> judgement about whether it works.**

Two supporting observations, so the determination is not overstated:

- **Skip flags are not inherently exploit markers.** Our own factory package
  sets `skipFileCopyCrc = "true"`, `skipEraseOrphanedImageHeaders = "true"` and
  `delMmeBackups = "true"` in its `[common]` block. Harman ships skip
  directives. What distinguishes MIB's set is specifically the *compatibility
  and signature* checks plus `skipMetaCRC`, together with a wildcard
  `variant = "FM?-*-*-*-*"` and a fictitious `vendor`/`release` — i.e. the
  package deliberately asserts it is for hardware it is not for.
- **MIB targets a different platform anyway.** Its variants are `FMU-H`/`FM2`/
  `QC2`/`FMQ` (MIB1/MIB2, vendor ESO), and the root entry is named
  `FinalScript`/`FinalScriptChecksum`, whereas MMI 3G uses
  `scriptPre`/`scriptPost` with `scriptPreCRC`/`scriptPreMaxTime`. Its checksum
  is a 40-hex-digit SHA-1; ours is a CRC-32. Only the *schema* transfers; none
  of the values do. The brief's own note that this repo "targets later MIB
  platforms and is not directly compatible with HNav" is confirmed.

## 5. What this means for the project

| Question | Answer | Status |
|---|---|---|
| Does root code execution exist on this unit? | Yes — `scriptPre`/`scriptPost`, `/bin/ksh`, as root | VERIFIED |
| Is it declared for *our* hardware? | Yes — `[MU9308]`, `variant2 = "9308"`, `region2 = "RoW"` | VERIFIED |
| Is it gated by a signature? | No. Plain CRC-32, which we can compute | VERIFIED |
| Can native binaries be run from the medium? | Yes — the factory itself does it (`tools/EIH`) | VERIFIED |
| Does using it require a compatibility bypass? | **No** | VERIFIED |
| Is a flash write required to use it? | No — `scriptPre` runs before anything is written | VERIFIED |

This removes the last structural unknown from the A2DP proof of concept. The
PoC needs to write one file to `/HBpersistence` and edit one line in
`/mnt/sss/general/pss.cfg`; both are ordinary filesystem operations available
to a `scriptPre` running as root.

## 6. The compliant route, and its open questions

A medium that uses this hook **without** bypassing anything would:

1. Declare our true values: `variant2 = "9308"`, `region2 = "RoW"`,
   `vendor = "HBAS"`, and **no** `skipCheck*` / `skipMetaCRC` flags.
2. Declare `scriptPre` with a **correct** `scriptPreCRC` computed as CRC-32
   over the script bytes (§2.1), and a `scriptPreMaxTime` it can meet.
3. Use **LF line endings only** (§2.2).
4. End with `echo scriptOK > /tmp/SWDLScript.Result`.
5. Declare **no image payload at all** — the goal is to run the script, not to
   write flash. Whether the updater accepts a payload-free package is the first
   open question.

### 6.1 Honest list of what is still unresolved

These are the reasons this is not yet a procedure:

- **Does `MetafileChecksum` cover the whole metainfo file?** Our package has
  `MetafileChecksum = "01110774"`. If it is a CRC-32 over `metainfo2.txt` with
  the field itself excluded or zeroed, it is computable like the script CRCs —
  but that has **not** been verified, and it is the difference between
  recomputing a checksum (compliant) and setting `skipMetaCRC` (forbidden).
  **This is the next concrete thing to test, and it is a pure offline
  computation on files already on disk.**
- **Will the updater run `scriptPre` for a package that updates nothing?** If
  not, the minimum compliant medium may have to re-flash the *identical* stock
  DF image, which is legitimate but slow and not risk-free.
- **Does the HMI require a user to confirm an update?** If so this is not a
  silent hook, which is fine but changes the procedure.
- **Which `update.txt` does the unit have staged?** Both scripts depend on
  `/HBpersistence/SWDL/update.txt` existing with a `Source = ` line. If the
  updater writes it before invoking `scriptPre`, this is automatic; if not, the
  `MetainfoRoot=.` variant in §3.1 is the workaround.

### 6.2 Cheaper alternatives that may make §6 unnecessary

The SWDL route is the *general* answer, but three narrower hooks already
identified need no update medium at all, and the A2DP PoC should prefer them:

| Hook | What it runs | Flash write? | Where documented |
|---|---|---|---|
| `.esd` `script` widget, `sys 1 0x0100` | root shell, **unsigned**, arbitrary path | none | [`docs/10`](10-engineering-screen-map.md) §4.2 |
| `.esd` `job` widget | Java `Main-Class` from `/mnt/sdcard{1,2}/jobs/job.mf` | none | [`docs/10`](10-engineering-screen-map.md) §4.4 |
| `/HBpersistence/startUsrPssBss.sh` | the A2DP override itself | none | [`docs/02`](02-bluetooth-subsystem-analysis.md) |

All three live on the writable persist partition and all three are reverted by
`rm`. The SWDL route's value is that it is the **bootstrap**: it is how the
first file gets onto `/HBpersistence` if no other access exists, and it is the
recovery path if the HMI stops starting.

## 7. Bench-unit test order

Not on the car. In this order, because each step is cheaper to undo than the
next:

1. Compute whether `MetafileChecksum` is a CRC-32 over `metainfo2.txt` — pure
   offline work, no hardware (§6.1).
2. Prepare a **stock, unmodified** DF medium and flash it successfully. This is
   already a Phase-2 task ([`docs/06`](06-recovery-strategy.md) §7) and it
   proves the medium, the slot and the procedure before anything is changed.
3. Add a `scriptPre` that does nothing but `echo` and write
   `/tmp/SWDLScript.Result`, with a correct recomputed CRC. Confirm from the
   serial console that it ran.
4. Only then, a `scriptPre` that writes a file to `/HBpersistence`.
5. `sqlite.xml` key 4100, if the green menu is still not reachable by then
   (§3.4) — last, because it is the only step here that touches the settings
   database.
