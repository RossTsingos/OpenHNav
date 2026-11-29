# SD-card autorun (`copie_scr.sh`) and the green-menu flag

**Scope:** what our own firmware does when an SD card holding `copie_scr.sh`
is inserted, and whether `50bvd/mmi3g-green-menu-activator` is safe and
accurate **for this unit** (HNav, MU9308, DF package). Every claim below is
labelled VERIFIED (checked against our files), CORROBORATED (independent
third-party evidence that agrees with ours), or HYPOTHESIS.

> **Correction to my last session.** I said PCM-Forge's
> `research/ALGORITHM_CRACKED.md` was "very likely about exactly this".
> **It is not.** It covers **Porsche PCM 3.1 feature-activation codes**: RSA
> over a VIN-derived number, with keys found in `PCM3Root`. It does not touch
> the `copie_scr.sh` encoding and does not apply to our unit.

## 1. Our firmware has a factory SD-autorun launcher — VERIFIED

| Evidence | Location |
|---|---|
| `/bin/proc_scriptlauncher` is present (15,940 B, SH-4, stripped, sha256 `78f95b2d…a05d`; built 2008-01-11, `PL_qnx_proc_scriptlauncher_08025A`) | `ifs-root/bin`, pinned by `ifs-root_symlinks.cfg:22` |
| It starts at boot as process #48, in the background, prio 64, `OnTerminate IGNORE_ALL` | `mmi3g-srv-starter.cfg:1244-1256` |
| The media engine treats `copie_scr.sh` as an "upgrade" trigger, next to `metainfo2.txt` and `engdump/here` | `efs-system/mme.conf:290` |
| Its strings include `/dev/medialauncher`, `copie_scr.sh`, `/copie_scr.sh`, `copie_scr_.sh`, `/HBpersistence/copie_scr.sh`, `/bin/ksh`, `spawnl`, `chmod`, and German messages about *decoding the script file* ("Beginne mit decodieren", "Das Anlegen der decodierten Scriptdatei …") | `strings` on the binary |

The `/HBpersistence/copie_scr.sh` string suggests the launcher writes the
decoded script there and then `spawnl`s `/bin/ksh` on it. **HYPOTHESIS**: I
have not disassembled the control flow that proves it.

## 2. The encoding is a fixed XOR keystream — VERIFIED (two independent ways)

The encoding is obfuscation, not a signature. Encoding and decoding are the
same operation, using a keystream from a 32-bit PRNG seeded with
`0x001be3ac`. We have our own clean implementation at `tools/copie_scr.py`.
It was written from the toolkit's `builder/encoder.py`, which I read as text
only and never imported or ran.

1. **Real-world round trip.** It decodes 50bvd's encrypted
   `sdcard/copie_scr.sh` (161 B, sha256 `3294b666…eb2c`) byte for byte into
   their published `docs/copie_scr.sh.dec`, and re-encodes that back
   (`selftest PASS`). The decoded file uses LF line endings only.
2. **Our own binary.** The seed appears twice in our `proc_scriptlauncher`
   as a little-endian u32, at file offsets `0x1098` and `0x121c`, both inside
   the `R-X` LOAD segment. Both are loaded by real SH-4
   `mov.l @(disp,PC),r4` instructions at `0xfb2` and `0x1114`. `r4` is the
   first-argument register, which fits a call that seeds a PRNG.

Not yet proven: that our binary's PRNG step matches instruction for
instruction. That needs a disassembly of the routine. Test 1 together with
the seed match makes it very likely. The final check is a bench test: a
harmless script that only writes a marker file to the SD card.

**Rules check.** This route bypasses nothing. `proc_scriptlauncher` does
not check a signature, variant or region, so nothing is being skipped. It
is a factory feature, used as designed.

## 3. Review of `50bvd/mmi3g-green-menu-activator` (v1.2.0) for our unit

### 3.1 What it does

The decoded `copie_scr.sh` does four things:
1. Finds `/mnt/sdcard*t`.
2. Runs `mount -u` on it.
3. `cd`s into it.
4. Runs `./run.sh` (277 lines, read in full).

`run.sh` then does the following to each `DataPST.db` it finds:
1. Checks that `tb_intvalues` exists and that the `(namespace 4, key 4100)`
   row is present.
2. Copies the database to the SD card and runs `PRAGMA integrity_check`. It
   keeps `.orig` as the factory state and never overwrites it.
3. Runs a single
   `UPDATE tb_intvalues SET pst_value=1 WHERE pst_namespace=4 AND pst_key=4100`.
4. Reads the value back and runs `PRAGMA quick_check`.

It also has a `DRYRUN` marker that changes nothing and a `DISABLE` marker
that writes 0. The script is well written. It never adds or deletes rows.

### 3.2 Checks against our firmware

| Claim / dependency | On our unit | Status |
|---|---|---|
| The flag is `namespace 4, key 4100` | Our **factory** `MU9308/tools/sqlite.xml` labels exactly that row "Engineering Menu Deactivation" with `VALUE 0`. That supports value 1 = enabled, and settles the direction question left open in `docs/11` §3.4 | **CORROBORATED** |
| Table and column names | `MMI3GApplication` contains `tb_intvalues` and `select/update … pst_namespace … pst_key … pst_value` SQL | VERIFIED |
| `/mnt/hmisql/DataPST.db` exists | `/mnt/hmisql` is mounted from `/dev/fs1p3` (`mmi3g-srv-starter.cfg:1773`), and the path appears in `MMI3GApplication` | VERIFIED |
| `/mnt/efs-persist/DataPST.db` | Our HMI never uses this name. It uses `/HBpersistence/DataPST.db`, **and on our build `/HBpersistence` *is* `/mnt/efs-persist`** (`efs_symlinks.cfg:12`, in both `ifs-root` and `ifs-emg`) | VERIFIED: same file |
| README: "`/HBpersistence/DataPST.db` is never touched (it has its own `DataPST.crc`)" | **False on our unit.** The script's first target is that very file under its other name. `DataPST.crc` does not appear anywhere in our `MMI3GApplication`, so a CRC-mismatch risk is **not evidenced** here. The statement is still wrong for this build | **INACCURATE for HNav** |
| HMI-side copies | `MMI3GApplication` also keeps `/HBpersistence/DataPST.copy`, `/HBpersistence/DataPST_backup` and `/mnt/efs-extended/DataPST.db.backup`. The script does not touch these. Whether the HMI restores from them over an edited database is **unknown** | HYPOTHESIS / risk |
| `utils/sqlite3` and `utils/showScreen` are "the QNX tools Audi ships" | Neither matches (by SHA-256) **any** file in our DF package, and our `ifs`/`efs` images contain no `sqlite3` or `showScreen`. Provenance can't be confirmed from our files | **UNVERIFIED** |
| "Nothing is changed before you press the knob" | That depends on `showScreen` blocking until a key is pressed. `showScreen` is a compiled third-party binary and I have not reviewed it | UNVERIFIED |
| Launcher does not pass `$1` | `run.sh` falls back to `$0`, giving the SD card directory. This works | VERIFIED (by reading) |
| Two cards inserted | `ls /mnt \| grep sdcard.*t` can match twice and break `cd`. The README says to use SD1 only | Known limitation |

### 3.3 Verdict

- **Mechanism: sound and factory-supported on our unit.** The launcher, the
  trigger file, the database table and the flag all exist in our firmware.
- **Do not run the release as-is yet.** It would execute six unreviewed
  third-party SH-4 binaries as root (it uses `sqlite3` and `showScreen`).
  That conflicts with the project rule against executing unreviewed
  third-party binaries as root. Its README is also wrong about
  `/HBpersistence` on this build.
- **The green menu doesn't need this tool.** The official route is VCDS or
  ODIS: control unit 5F, adaptation *developer mode*. It writes the same
  flag with no third-party code. Use it on the car.
- **Where `copie_scr.sh` is useful to us:** as a second, lighter root-entry
  route next to SWDL `scriptPre` (`docs/11`). It needs no update medium and
  no metainfo checksum, and it runs plain ksh with only firmware-resident
  tools. Our first bench script should be read-only: write `pidin`, `ls`,
  `mount` and `sw_trainname.txt` output to the card. That confirms decoding
  on our own unit before anything else.

## 4. Other repository notes from this pass

- **DrGER2** (the brief's unresolved reference) is identified as
  `github.com/DrGER2/MMI3G-GEM-Enable`, credited by 50bvd as the reference
  method and for the `copie_scr.sh` research. **Not yet cloned or reviewed.**
- `MMI3G-Toolkit/builder/encoder.py` credits two earlier public
  implementations (`megusta1337/Copie_scr_Decoder`,
  `cmbsolutions/copie_scr.sh-Encoding-Decoding`). Our `tools/copie_scr.py`
  is independent of all three and is checked against real data (§2).

## 5. Reproduce

```sh
R=analysis/repos/mmi3g-green-menu-activator
python3 -I tools/copie_scr.py selftest $R/sdcard/copie_scr.sh $R/docs/copie_scr.sh.dec
strings -a analysis/ifs/DF_ifs-root/mnt/ifs-root/bin/proc_scriptlauncher | /usr/bin/grep -e copie -e medialauncher -e ksh
/usr/bin/grep -n HBpersistence analysis/ifs/DF_ifs-root/mnt/ifs-root/etc/system/efs_symlinks.cfg
```
