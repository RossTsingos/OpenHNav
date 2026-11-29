# Firmware Inventory & Comparative Analysis

All hashes computed locally. Nothing in this document is taken from a forum
post or a community claim.

## 1. Archive integrity

```
dbf803de7db6ee7ae49a3f2171e5a2fa018cd4d360fb4e560b5dee55a29ccf14  8R0906961T.rar                      292,700,174
beb66b0d8e7d37a648a02ef77ae8c1e1e0c3ca63b794b2d8684deb2802014804  8R0906961AS.rar                     348,651,090
9d95eb0ae969c2a44aa62230e0b88e903a1f85b62c378ab83aa06d748254dd72  8R0906961СС.rar                     295,895,827
c8032b9b46f9e24254ef1dfa7abd271702c87314bbade210e7cbdcc11aa787da  8R0906961DF.rar                     522,348,933
f9f5efc01cc28e7d698f8ff4fd754f4f7616c7e5c57a611e584628b48437e1f1  8R0 906 961 DF.zip                  578,510,904
ea4f682ba07df46eaf00ce8e8b383c10beb9d53e8a24ab7a436dc23c145e2baf  HN+_EU_AU3G_K0942_[8R0906961FC].zip  790,164,448
e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855  HNav EU K0257 6 D1.rar                        0
f9fb1be5ebb5cea3c2b4d19954baa549d8565486170f4eb2a737e43e72e66aeb  HNav EU K0257 6 D1.PX6NNVIZ.rar.part    188,046,996
```

Notes:

- `8R0906961СС.rar` — the filename uses **Cyrillic С С (U+0421)**, not Latin
  `CC`. Quote it or glob it; literal `8R0906961CC.rar` will not match.
- `HNav EU K0257 6 D1.rar` is **0 bytes**. Its SHA-256 is the well-known
  empty-input digest `e3b0c442…b7852b855`. The only real data for K0257_6 is
  the 188 MB `.part` file, i.e. an **incomplete download**. K0257_6
  (`8R0906961DQ`) is therefore *not* in hand.
- No authenticity guarantee is possible for any of these: they are
  community-distributed and carry no Audi/Harman signature. Integrity is
  self-consistent (see §3), which is a weaker property.
- **Action required:** `HN+_EU_AU3G_K0942_[8R0906961FC].zip` and the already-
  extracted `T`, `AS`, `CC` trees currently live in `~/.Trash` and will be
  destroyed on the next Trash empty. They are the only comparative corpus.

## 2. Release identification

From `metainfo2.txt` `[common]` blocks:

| Archive | release | vendor | variants | region | region2 |
|---|---|---|---|---|---|
| 8R0906961DF | `HNav_EU_K0257_5_D1` | HBAS | 9307, 9308 | Europe | RoW |

`MetafileChecksum = "01110774"`, `skipFileCopyCrc = "true"`,
`skipEraseOrphanedImageHeaders = "true"`, `UseSubDirs = "true"`.

The DF package is multi-part: a top-level `metainfo2.txt` (main unit only) plus
subdirectories `1/`, `2/`, `3/`, each with its own `metainfo2.txt` covering
different component sets. `3/metainfo2.txt` is the large one (92,291 bytes) and
carries the peripheral components.

### 2.1 What the peripheral trees actually contain

The four trees are **not** duplicates of each other. Top-level deliverables:

| Tree | Deliverables |
|---|---|
| root | `metainfo2.txt`, `MU9307`, `MU9308` (main unit only) |
| `1/` | `ARU9331/9332/9333/9438/9469`, `DVD`, `MU9307/9308`, `MUConsistency`, `MuIOC`, `MuTnrRef` |
| `2/` | as `1/` plus `ARU9440`, `IT` |
| `3/` | **34 entries** — the full set (below) |

Tree `3/` is the one of interest:

```
AMP_LC_P  AMPLCPKO                      amplifier (ST10 + DSP firmware)
BO_D3  BO_Q7  BoseG3_Q7                 Bang & Olufsen / Bose amplifier variants
DSP_716_G3  DSP_D3_G3  DSP_G3_C6        audio DSP firmware
BTHS                                    Bluetooth Handset ECU  -> docs/09 §1
sss                                     pss.cfg / pss_hci.cfg  -> docs/09 §4,§5
ARU9331…9469                            radio tuner variants
DU9356  DU9357  DU9466  DUA130          optical drive units
MuGPS  MuINIC  MuIOC  MuTnrRef          main-unit GPS, MOST INIC, IOC, tuner ref
IDC_3G  IDC_APN  IDC_UDF                (unidentified)
DVD  IT  MapStyles  TVhybrid  MUConsistency  MU9307  MU9308
```

Three of these matter to this project:

- **`BTHS`** — a separate Bluetooth ECU. Analysed in
  [`docs/09`](09-bluetooth-hardware-path.md) §1; it has **no** A2DP capability,
  and is not the path to Bluetooth audio.
- **`sss`** — ships `pss.cfg` and `pss_hci.cfg` as plain files, not inside an
  `.efs`. See `docs/09` §4–5.
- **`AMP_LC_P` / `AMPLCPKO` / `BO_*` / `BoseG3_Q7` / `DSP_*`** — amplifier and
  DSP firmware. The project requirement is to **avoid modifying amplifier
  firmware unnecessarily**; these directory names are also a lead on the open
  question of which amplifier variant this car has, since the updater selects by
  variant. Not yet analysed.

`efs-persist.efs` ships in trees `1/`, `2/` and `3/` but not the root tree.

## 3. Main-unit flash layout (`MU9307` / `MU9308`)

`MU9307` is a pure link farm onto `MU9308` — both variants flash identical
images. Verified from `metainfo2.txt`:

| Image | Type | Flash address | Size | Version |
|---|---|---|---|---|
| `ipl` | Ipl | `0x00000000` | 63,264 | — |
| `fpga` (`SystemFPGA.hbbin`) | Fpga | `0x00040000` | 746,472 | 2020 |
| `fpga-emg` (`SystemFPGA.hbbin`) | EmergencyFpga | `0x00100000` | 746,472 | 1642 |
| `ifs-emg` (`ifs-emg.ifs`) | EmergencyIfs | `0x001C0000` | 4,666,284 | 30 |
| `ifs-root` (`ifs-root.ifs`) | IfsNeededForApplication | `0x00780000` | 36,867,476 | 1076 |
| `efs-extended` | EfsNeededForApplication | `0x03800000` | 23,068,672 | — |
| `efs-system` (`efs-system.efs`) | EfsNeededForApplication | `0x04E00000` | 20,971,520 | 1076 |
| `efs-persist` | EfsNeededForApplication | `0x06200000` | 30,408,704 | — |

`ifs-root` is covered by 71 sequential CRC32 fields (`CheckSum` …
`CheckSum70`), `efs-system` by 40, i.e. one checksum per ~512 KB erase block.
These are the integrity records the updater validates — **do not disturb them.**
`efs-extended` and `efs-persist` have layout entries but ship no payload in
this package, so user data in `/HBpersistence` survives this update.

## 4. Verified extraction — `ifs-root`

The image is a genuine QNX Neutrino boot image, **not encrypted**.

`startup_header` at offset 0 (parsed by `tools/qnx_ifs.py`):

| Field | Value |
|---|---|
| `signature` | `0x00ff7eeb` (QNX `STARTUP_HDR_SIGNATURE`) |
| `version` | 1 |
| `flags1` | `0x09` = `VIRTUAL` \| `COMPRESS_LZO` |
| `header_size` | `0x0100` |
| **`machine`** | **42 = `EM_SH` (Renesas SuperH)** |
| `startup_vaddr` | `0x88013a80` |
| `paddr_bias` | `0x80000000` |
| `image_paddr` / `ram_paddr` | `0x08010000` |
| `ram_size` | `0x051ef004` |
| `startup_size` | `0xd108` (53,512) |
| `stored_size` | `0x02328d94` (36,867,476 — exactly the file size) |
| `imagefs_size` | `0x051e1efc` (85,860,092) |

The imagefs begins at `0xd108` as a chain of **1,311 LZO1X blocks**, each a
2-byte big-endian compressed length followed by that many bytes, terminated by
a zero length and a 7-byte trailer. Decompressed output is **85,860,092 bytes,
byte-exact against `imagefs_size`** — a strong self-consistency check on both
the archive and the decompressor.

`image_header` (`imagefs`) at offset 0 of the decompressed blob:
`flags=0x04` (`INO_BITS`), `hdr_dir_size=25,680`, `dir_offset=92`,
`script_ino=3`, `mountpoint="/"`.

**387 entries extracted: 308 files, 28 directories, 51 symlinks**
(85,322,639 bytes of file data). Full listing:
`analysis/inventory/DF_ifs-root_listing.txt`.

### Architecture confirmation

Every executable is `ELF 32-bit LSB, Renesas SH, interpreter
/usr/lib/ldqnx.so.2`. ELF `e_machine` = `0x002a` = 42. Kernel is
`proc/boot/procnto-instr` (413,696 bytes, statically linked) — note this is
the **instrumented** kernel variant, which implies tracing support is
compiled in.

### Largest components

| Size | Path | Role |
|---|---|---|
| 30,846,976 | `/usr/apps/MMI3GApplication` | the HMI |
| 14,285,445 | `/lsd/lsd.jxe` | IBM J9 Java executable — application layer |
| 4,802,912 | `/usr/apps/MMI3G_MapArchive.xar` | map/graphic archive |
| 3,850,240 | `/usr/bin/PSSBSSProcess` | **Bluetooth + telephony stack** |
| 3,410,550 | `/sbin/io-media-nvidia` | QNX multimedia graph |
| 2,018,926 | `/sbin/mme-becker` | Harman Multimedia Engine |
| 1,662,976 | `/j9/bin/libj9jit23.so` | J9 JIT compiler |
| 1,318,912 | `/usr/bin/SSSProcess` | speech/system services |
| 1,187,840 | `/usr/lib/libthirdparty_icu_3_5.so` | ICU 3.5 |
| 536,882 | `/usr/bin/devg-NVMiniRM` | NVIDIA graphics driver |

### Capability-bearing components found in `ifs-root`

| Path | Significance |
|---|---|
| `/lib/dll/npm-tcpip-v4.so` | full TCP/IP stack present |
| `/lib/dll/devn-asix.so` | **ASIX USB-Ethernet driver → USB networking is a driver away** |
| `/lib/dll/devu-ehci.so`, `devu-ohci.so` | USB 2.0 / 1.1 host |
| `/lib/dll/iofs-ipod.so`, `iofs-usb-ipod.so`, `iofs-ser-ipod.so` | iPod/AMI protocol |
| `/lib/dll/mmedia/mp4_parser.so` | MP4/AAC container parsing |
| `/lib/dll/mmedia/wma9_decoder.so`, `wma9_parser.so` | WMA9 |
| `/lib/dll/cipher-aes.so` | AES |
| `/lib/dll/fs-qnx6.so`, `fs-dos.so`, `fs-qnx4.so`, `fs-cd.so` | filesystems |
| `/usr/lib/libsqlite3.so.1` | SQLite 3 |
| `/usr/lib/libGLES_CM.so.6` | OpenGL ES 1.x |
| `/usr/lib/libpal_bt.so` | Bluetooth platform-abstraction shim |
| `/etc/inetd.conf`, `/etc/ftpusers`, `/etc/services` | inetd, FTP |
| `/usr/bin/adb_prep.sh` | persistence staging |
| `/j9/bin/*`, `/java/resources` | IBM J9 JVM — custom-app surface |

## 4b. Verified extraction — `ifs-emg`

Also a genuine QNX boot image, not encrypted, but **UCL/NRV2B-compressed**
rather than LZO1X: `flags1 = 0x0d` = `VIRTUAL | COMPRESS_UCL`,
`machine = 42`, `startup_size = 0xd108`, `stored_size = 4,666,284` (the file
size), `imagefs_size = 0x00b07a24` (11,565,604).

**177 NRV2B blocks → 11,565,604 bytes, byte-exact against `imagefs_size`**,
with every block's input consumed exactly. **201 entries extracted: 163 files,
13 directories, 25 symlinks** (11,203,395 bytes).
Listing: `analysis/inventory/DF_ifs-emg_listing.txt`.

This pins the OS version precisely, from `/proc/boot/.script`:
**QNX Neutrino 6.3.2 (`RL_qnx_os_632_PSP3_08124A`), "MMI3G Audi EMERGENCY
SETUP 9308 D1 09431A"**. Previously only "QNX 6.x" was established.

Full analysis: [`docs/04-emergency-image-analysis.md`](04-emergency-image-analysis.md).
In brief, it is Harman's engineering bring-up environment left in the shipping
firmware — interactive shell, 115200-baud serial console that *is*
`/dev/console`, ASIX USB-Ethernet + telnet as root with no password, `qconn`,
and the flash-write tools.

New hardware facts obtained from it: display GPU is NVIDIA **`0x10de:0x0187`**;
the SH-4 has a working PCI bus (`pci-sh7785`, `/etc/pci-3g_9308.cfg`); serial
is **SCIF1** via `devc-sersci -b115200 -c44000000/16` (implying a 44 MHz
peripheral clock).

## 5. Comparative analysis across releases

### `ifs-emg.ifs` — identical in all four

```
c1444994fc4078b924de5bdf3575236d75d27f7cc21c9df9a710e53758938272
```

12 copies across T, AS, CC and DF; a single hash. The upgrade chain never
touches the emergency partition — consistent with `metainfo2.txt` giving
`ifs-emg` version **30** against `ifs-root` version **1076**. One analysis
therefore covers every release on hand.

### `pss.cfg` — identical in all four

```
1905fe90d01f80572b2e667f9d27ac1fde91f411f406a265cbdb2a5c014d24fa
```
for T (K0031_3), AS (K0206_3), CC (K0253) and DF (K0257_5). See
`docs/02-bluetooth-subsystem-analysis.md` §6 for the consequence: the
Bluetooth configuration has not changed since 2010 and no HNav update in your
chain alters it.

### `BTHS/BTHS_Core/*/default/CoreApp.bin`

| Release | SHA-256 |
|---|---|
| T | `a3fc45ef44f6d673f961d5ccb6f1c99f61aa41d903a0b06f10771978d9e129e0` |
| AS | `a3fc45ef44f6d673f961d5ccb6f1c99f61aa41d903a0b06f10771978d9e129e0` |
| CC | `97124ca7ae602a18c58f0c5b220f1d2e76f7c6b6320ee95196226c3cd78af78c` |
| DF | `97124ca7ae602a18c58f0c5b220f1d2e76f7c6b6320ee95196226c3cd78af78c` |

One change, introduced at K0253.

### HNav vs HN+ (`HN+_EU_AU3G_K0942`, `8R0906961FC`)

20,998 files, 1,116,546,031 bytes uncompressed. Component sets differ
structurally, which is itself the finding:

| Present only in HN+ | Present only in HNav (DF) |
|---|---|
| `MU9498` (different main unit) | `MU9307`, `MU9308` |
| `GEMMI` | `sss/general/**` (incl. `pss.cfg`) |
| `AH6`, `Telit`, `NGTV_DVB`, `NGTV_SA` | `BO_D3`, `DSP_*`, `DU9356`, `DU9357` |
| `KBD_FB8`, `CombiStyles`, `TMCConfig`, `AudiSupportedFscs` | `IDC_3G`, `AMP_LC_P` |

Both ship `BTHS`, `sss`, `MapStyles`, `MuGPS`, `MuINIC`, `MuIOC`,
`MuTnrRef`, `MUConsistency`, `TVhybrid`, `DVD`, `IT`.

**HN+ contains no `sss/general/` and therefore no `pss.cfg`** — its `sss` tree
holds only speech-recognition data. HN+ configures Bluetooth differently
(likely inside the `MU9498` images). The HN+ archive is consequently **less
useful than hoped for the A2DP question** — we cannot diff a "known-enabled"
`pss.cfg` against ours, because HN+ does not have one. It remains useful for
`BTHS` and `GEMMI` comparison.

`MU9498` is a different main unit. **HN+ must never be flashed to this
vehicle**, consistent with the project constraint.

## 6. Extraction gaps — honest statement

**No firmware image on this platform remains unextracted.** All five are parsed
by project-local tooling. What remains are analysis gaps, not extraction gaps.

| Target | Format | Status |
|---|---|---|
| ~~`ifs-emg.ifs`~~ | QNX IFS, `COMPRESS_UCL` | **CLOSED** — `tools/ucl_nrv2b.py` written; extracted byte-exact. See §4b and `docs/04`. |
| ~~`efs-system.efs`~~ | QNX **F3S** flash filesystem (`QSSL_F3S` at `0x2c`) | **CLOSED** — `tools/f3s.py` written; 1803 entries (37 dirs, 1766 files) extracted. See [`docs/08`](08-efs-system-analysis.md). Two caveats apply to its output: paths are **not** recoverable and sizes are **upper bounds** — `docs/08` §1. |
| ~~`efs-extended`~~ | — | **Not an image.** The `sss` tree (incl. `pss.cfg`, `pss_hci.cfg`) ships as a plain directory deliverable at `3/sss/general/0/default/`, which the updater writes into the `efs-extended` partition. No `efs-extended.efs` exists in this package. See [`docs/09`](09-bluetooth-hardware-path.md) §5. |
| `efs-persist.efs` | QNX F3S | ships in update trees `1/`, `2/`, `3/` (not the root tree). Readable with `tools/f3s.py`; **not yet inventoried**. |
| `.rar` archives | RAR | no `unrar`/`unar`/`7z` on this machine. Not needed for DF (already extracted) but required to re-verify T/AS/CC from source rather than from the Trash copies. |
| `SystemFPGA.hbbin` | Harman FPGA bitstream container | not analysed |
| `MMI3GApplication`, `PSSBSSProcess` | SH-4 ELF | **strings-level analysis only.** No disassembly performed — Ghidra/radare2 are not installed. All binary claims in these documents are string/symbol evidence, never decompilation. |

## 7. Tooling written for this analysis

| Tool | Purpose |
|---|---|
| `tools/qnx_ifs.py` | QNX6 IFS `startup_header` / `image_header` / dirent parser, lister and extractor |
| `tools/lzo1x.py` | pure-Python LZO1X decompressor + QNX block-container walker (`ifs-root`) |
| `tools/ucl_nrv2b.py` | pure-Python UCL/NRV2B decompressor, both bit-reader variants (`ifs-emg`) |
| `tools/f3s.py` | QNX F3S flash-filesystem reader for the uncompressed (`align_pow2=2`) variant — `efs-system`, `efs-persist`. **Flat output; sizes are upper bounds.** See [`docs/08`](08-efs-system-analysis.md) §1 |
| `tools/fwstrings.py` | ASCII + UTF-16LE string extraction and recursive regex symbol search |

No firmware binary was executed on the host. All analysis was static.

## 8. Authoritative image versions

`efs-system:/etc/version/MainUnit-version.txt`, extracted from our own image,
is the authoritative source and supersedes any figure quoted elsewhere:

```
# MainUnit
version = 0187
[expected_versions]
ipl-version = 1451            fpga-version = 2020
fpga-emg-version = 1642       ifs-emg-version = 30
ifs-root-version = 1076       efs-extended-version = 117
efs-system-version = 1076     efs-persist-version = 325
```

`fpga-version = 2020` matters beyond bookkeeping: it places this unit in the
newest FPGA register-map block, which is one of the nine (of fourteen) blocks
carrying the Bluetooth sample-rate converter `BtAsrcSel`. See
[`docs/09`](09-bluetooth-hardware-path.md) §3.1.
