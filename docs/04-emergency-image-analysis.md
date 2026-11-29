# Emergency Image (`ifs-emg`) Analysis

This document closes the single gap that gated all on-car work: until now the
contents of the emergency recovery image were unknown, so the recovery chain
had one unverified link (`docs/06` §2).

**It is now extracted and inventoried.** The headline result:

> The emergency image is not a blind re-flash loop. It is Harman's own
> engineering bring-up environment, left in the shipping firmware: an
> interactive shell on a 115200-baud serial console, `telnetd`/`ftpd` over
> USB-Ethernet, `qconn` for remote debugging, and the flash-write tools.
> Recovery capability is far better than assumed — **with one catch**: it
> shuts the unit down on a countdown unless `/HBpersistence/DeveloperMode`
> exists.

---

## 1. Extraction — VERIFIED

`ifs-emg.ifs`, 4,666,284 bytes,
`c1444994fc4078b924de5bdf3575236d75d27f7cc21c9df9a710e53758938272`.

| `startup_header` field | Value |
|---|---|
| `signature` | `0x00ff7eeb` |
| `version` | 1 |
| `flags1` | `0x0d` = `VIRTUAL` \| **`COMPRESS_UCL`** |
| `machine` | 42 = `EM_SH` |
| `startup_size` | `0xd108` (53,512) |
| `stored_size` | 4,666,284 (exactly the file size) |
| `imagefs_size` | `0x00b07a24` (11,565,604) |

The imagefs begins at `0xd108` as **177 UCL/NRV2B blocks** in the same
container as `ifs-root` (2-byte big-endian compressed length, zero length
terminates). Decompressed output is **11,565,604 bytes, byte-exact against
`imagefs_size`**, and every one of the 177 blocks consumed its input
*exactly* — the reference decompressor's `UCL_E_INPUT_NOT_CONSUMED` condition
never fired. That is a per-block self-consistency check, not just an
end-to-end one.

The block structure also predicts the size independently:
176 × 65536 + 31,268 = 11,565,604. It matches.

`image_header`: `flags=0x04`, `hdr_dir_size=10,768`, `dir_offset=92`,
`script_ino=3`, `boot_ino[0]=0xE0000002`, `mountpoint="/"`.

**201 entries extracted: 163 files, 13 directories, 25 symlinks**
(11,203,395 bytes of file data). Listing:
`analysis/inventory/DF_ifs-emg_listing.txt`.

Reproduce:

```sh
python3 tools/ucl_nrv2b.py "<pkg>/MU9308/ifs-emg/41/default/ifs-emg.ifs" \
                           analysis/ifs/DF_ifs-emg.imagefs 0xd108 8
python3 tools/qnx_ifs.py extract analysis/ifs/DF_ifs-emg \
                           analysis/ifs/DF_ifs-emg.imagefs
```

### Note on the decompressor

`tools/ucl_nrv2b.py` was first written from memory of the UCL algorithm and
**was wrong** — it conflated NRV2B with NRV2D/NRV2E (a parity-derived match
length and an interleaved offset code that NRV2B does not have). It decoded
the first 23 bytes correctly and then desynchronised. It was corrected against
the actual UCL reference sources, `n2b_d.c`
(`0e3572d6df7df10d42a64e290e22e5e07882f9341157e5d8638360cb1f7f5266`) and
`getbit.h`. Recorded here because the first version produced *plausible*
output before failing, which is exactly the failure mode that puts wrong
findings into documents.

## 2. Identical across every release — VERIFIED

`ifs-emg.ifs` is **byte-identical in all four firmware packages on hand**
(T / K0031_3, AS / K0206_3, CC / K0253, DF / K0257_5) — 12 copies on disk,
a single SHA-256.

This mirrors the `pss.cfg` finding: the upgrade chain never touches the
emergency partition. Consistent with `metainfo2.txt`, where `ifs-emg` is
version **30** while `ifs-root` is version **1076**.

Consequence: this one analysis covers every release, and a future `K0257_6`
will almost certainly not change it.

Build banner, from `/proc/boot/.script`:

```
Welcome to QNX 6.3.2 (RL_qnx_os_632_PSP3_08124A) MMI3G Audi EMERGENCY SETUP 9308 D1 09431A
```

**QNX Neutrino 6.3.2, PSP3.** This pins the OS version exactly — previously
only "QNX 6.x" was established.

## 3. What the emergency system can actually do — VERIFIED

### 3.1 Interactive shell, on the serial console

`/proc/boot/.script` starts, in order: `slogger`, **`devc-sersci`**, `pci-sh7785`,
`dev-sysregs`, `dev-ipc`, `io-usb`, `devb-eide-hbfpga`, `devc-pty`,
`start_efs_driver.sh`, `pipe`, `io-net -ptcpip-v4`, `vdev-medialaunch`,
`devb-sdc-hbfpga` ×2, then branches to `networkcard` or `nonetworkcard`.
**Both branches end in `/proc/boot/fesh -i` — an interactive shell.**

The serial console:

```
devc-sersci -e -F -H -b115200 -c44000000/16 scif1    ->  /dev/ser1
```

and from the symlink table:

```
dev/console -> /dev/ser1
```

**The system console *is* the serial port.** Everything the emergency system
prints, and the interactive shell prompt, go to SCIF1 at **115200 baud**
(`-F` RTS/CTS, `-H` hardware flow). `/bin/ksh` is also present, plus a full
`terminfo` set and `/etc/termcap`.

> **HYPOTHESIS:** the physical location of the SCIF1 pins on the HNav board is
> not determinable from firmware. Locating them is bench work. This is now the
> single highest-value bench task — it converts "probably recoverable" into
> "observably recoverable".

### 3.2 Network recovery over USB-Ethernet

`vdev-medialaunch -f/etc/umass-enum.cfg -R` runs in the emergency image, and
`/etc/umass-enum.cfg` auto-configures USB-Ethernet adapters:

| VID:PID | Chip | Driver |
|---|---|---|
| `0x0b95:0x1720` | ASIX AX88172 | `devn-asix.so` |
| `0x0b95:0x7720` | ASIX AX88772 | `devn-asix.so` |
| `0x0846:0x1040` | NetGear FA120 | `devn-asix.so` |
| `0x2001:0x3c05` | D-Link DUB-E100 | `devn-asix.so` (`phy_88772=0`) |
| `0x0bda:0x8150` | RTL8150 | `devn-rtl8150.so` — **driver absent from `ifs-emg`** |
| `0x08dd:0x0986` | Pegasus | `devn-pegasus.so` — **absent** |
| `0x9710:0x7830` | MCS7830 | `devn-mcs7830.so` — **absent** |

`/lib/dll/` in `ifs-emg` contains exactly one network driver:
`devn-asix.so`. **So in emergency mode an ASIX-based adapter is the only
option** — that is a concrete, verified shopping decision, and the same
adapter serves capability #8 and Option C.

Auto-assigned on enumeration: `netif=5` → `en5`, static
**172.16.250.248 / 255.255.0.0**.

`.script` then tests `if-test -f /dev/io-net/en5` and, if present, takes the
`networkcard` branch:

```
/usr/bin/devg-NVTIRM &            # NVIDIA graphics
/usr/bin/devg-NVMiniRM
/sbin/io-media-nvidia -B -S &
/usr/sbin/io-display -dvid=0x10de,did=0x187 &
/usr/apps/MMI3GEmergencyApp &     # the on-screen updater
/usr/sbin/dhcp.client -unbi en5 -t 1
if-test -v -i en5 -d
/usr/sbin/inetd &
/proc/boot/fesh -i
```

Note `-dvid=0x10de,did=0x187` — **the display GPU is NVIDIA `0x10de:0x0187`**,
a new hardware fact.

The other branch condition is `if-test -D10ec:8139`, a Realtek 8139 **PCI**
NIC. No `devn-rtl.so` ships in `ifs-emg`, so that path is vestigial — but it
does confirm the SH-4 has a usable PCI bus (`pci-sh7785`, `/etc/pci-3g_9308.cfg`).

### 3.3 Root shell over the network, no password

`/etc/inetd.conf` has **`telnet` enabled on both tcp and tcp6**, and `ftp`:

```
ftp     stream tcp  nowait root /usr/sbin/ftpd    in.ftpd -l
telnet  stream tcp  nowait root /usr/sbin/telnetd in.telnetd
telnet  stream tcp6 nowait root /usr/sbin/telnetd telnetd
```

`/etc/passwd`:

```
root::0:0:Superuser:/:/bin/ksh
```

The second field is empty — **root has no password.** `/etc/ftpusers` denies
`root` and `uucp` over FTP, but places no restriction on telnet. A further 13
Harman developer accounts are present, most also with empty passwords
(`hvo`, `dhu`, `cjo`, `ine`, `whe`, `jvi`, `jsh`, `hsr`, `dse`, `tru`, `pre`,
`wzi`, `szi`) — and those are *not* in `ftpusers`, so they can FTP in too.

So: **in emergency mode, an ASIX USB-Ethernet adapter plus telnet gives
unauthenticated root.** That is excellent for recovery and worth being clear-
eyed about as an exposure. Mitigating facts: it requires physical USB access,
it only applies when the unit has booted the *emergency* image, and the
adapter must be present at boot for the `en5` branch to be taken.

### 3.4 Flash and filesystem tooling

| Tool | Use |
|---|---|
| `usr/bin/flashctl`, `usr/bin/flashit`, `usr/sbin/devf-generic` | the actual flash erase/write path |
| `usr/bin/dev-inic-flasher`, `usr/bin/inic-flasher` | MOST INIC firmware flashing |
| `usr/sbin/qconn` | **QNX Momentics target agent** — remote process launch, debug, memory inspection over TCP |
| `usr/sbin/fs-nfs3`, `usr/sbin/fs-cifs` | mount a network share to pull images from |
| `sbin/devb-umass`, `usr/bin/devb-sdc-hbfpga` (`sdcard1`, `sdcard2`), `devb-eide-hbfpga`, `lib/dll/fs-cd.so` / `fs-dos.so` / `fs-qnx4.so` | USB mass storage, both SD slots, the internal HDD, CD |
| `bin/{ksh,cp,mv,rm,mkdir,chmod,mount,umount,df,du,kill,slay,pidin,sin,sloginfo,stty,uname,login}` | a real userland |
| `usr/bin/snoopy`, `usr/bin/netstat`, `usr/bin/ping`, `sbin/ifconfig` | network diagnosis |
| `usr/bin/setconf`, `usr/bin/dev-i2c-hbfpga`, `usr/bin/dev-sysregs` | low-level register access |

`server.cfg` in `/proc/boot` is a leftover Harman internal subnet→NFS-server
map (Karlsbad, Ulm, Hamburg, Filderstadt, Hechingen, Hildesheim, Villingen,
Audi Ingolstadt `192.168.201.0/24`, QSSL Kanata, 3Soft Erlangen, nVidia,
comlet, Margi Fremont), and `networkcard` carries commented-out
`fs-nfs3 "$SERVER:/usr/HBexport"` mounts. Further confirmation that this is
the factory engineering image, shipped as-is.

## 4. The catch: `/HBpersistence/DeveloperMode` — VERIFIED

`MMI3GEmergencyApp` contains this literal console banner:

```
***********************************************************
**  DeveloperMode is off!!!!                             **
**  The system will shutdown soon!                       **
**  DO NOT FLASH WITH SCRIPTS IN THIS MODE!!!            **
**  You can enable DeveloperMode like this:              **
**  echo dummy > /HBpersistence/DeveloperMode            **
******** DeveloperMode is on ******************************
```

together with `Disabling IOC watchdog`, `Trigger shutdown in `, ` sec!`,
`Shutdown after BEM timeout...`, `We will do nothing!`.

So without that file the emergency system **powers the unit down on a
countdown**, taking the shell with it. With it, the unit stays up.

Critically — and this is the part that makes it safe to act on:

> `/HBpersistence/DeveloperMode` is referenced by **`MMI3GEmergencyApp` and
> nothing else**. A recursive string search across the whole of `ifs-root`
> (308 files, 85 MB, including `MMI3GApplication` and `lsd.jxe`) finds **zero**
> references to the path. The only superficially similar hits in `lsd.jxe` are
> HMI menu identifiers — `navDeveloperModeChoice`, `adrDeveloperModeChoice`,
> `developerModeChoice`, `COMMAND_ENABLE_DEVEL_MODE` — which are unrelated
> engineering-menu item names, not this file.

**Therefore creating `/HBpersistence/DeveloperMode` is inert during normal
operation and only changes behaviour if the unit ever falls back to the
emergency image.** It is a one-byte file in a writable partition that the
update scripts preserve, it requires no image modification, and removing it is
`rm`.

### Recommendation

**Create `/HBpersistence/DeveloperMode` as the first on-car action of the
whole programme, before any other change** — including before the A2DP proof
of concept. It costs nothing, it is reversible, and it is the difference
between an emergency boot that gives you a shell and one that switches the
unit off while you are reading the screen.

Still to confirm on the bench (**HYPOTHESIS**): whether `We will do nothing!`
belongs to the DeveloperMode-on branch (leaving the shell up indefinitely) or
to the adjacent `The FPGA for the application is valid! / Emergency
application will do nothing!` cluster. The string table does not settle
execution order.

## 5. How the emergency updater finds images — VERIFIED

`MMI3GEmergencyApp` reads, from the update medium:

```
/metainfo2.txt          "SWDL: open metainfo %s" / "SWDL: parse metainfo"
                        "Metainfo CRC error" / "No metainfo"
                        "SWDL: check signature and variant failed"
```

and from the running image:

```
/etc/imageInfo/          "ImageStartAddress", 'startAddress = "'
```

plus flag files `/HBpersistence/SWDL/Emergency/Update`,
`/HBpersistence/SWDL/Emergency/FpgaOK`, `/HBpersistence/SWDL/info`,
`/HBpersistence/SWDL/region.txt.z`, `/HBpersistence/SWDL/checkEfs.txt`,
`/dev/shmem/SWDL_update.txt`, and status strings `Update succeeded!
Restarting soon...` / `Update failed! Retry after reset...`.

It validates the metainfo CRC — which is what `MetafileChecksum = "01110774"`
in `metainfo2.txt` is for — and checks signature and variant. **It therefore
honours the firmware compatibility checks the project forbids bypassing**;
re-flashing the stock DF package through it is a compliant recovery action.

### A stale-layout trap worth knowing about

`/etc/system/ImageLayout.dat` is a length-prefixed binary table that parses
cleanly, but its addresses **do not match the current flash layout**:

| Image | `ImageLayout.dat` | `metainfo2.txt` (DF, actual) | |
|---|---|---|---|
| `ipl` | `0x00000000` | `0x00000000` | ok |
| `fpga` | `0x00040000` | `0x00040000` | ok |
| `fpga-emg` | `0x00100000` | `0x00100000` | ok |
| `ifs-emg` | `0x005C0000` | `0x001C0000` | **differs** |
| `ifs-root` | `0x001C0000` | `0x00780000` | **differs** |
| `efs-system` | `0x01840000` | `0x04E00000` | **differs** |
| `efs-persist` | `0x027C0000` | `0x06200000` | **differs** |
| `ifs-app1`, `ifs-app2` | `0x00840000`, `0x00AC0000` | *do not exist* | — |
| `efs-extended` | *absent* | `0x03800000` | — |

Everything at or above `ifs-emg` is from an older, smaller layout — note that
its `ifs-root` address, `0x001C0000`, is exactly where `ifs-emg` lives today.

Reassuringly, `ifs-emg`'s own `/etc/imageInfo/ifs-root-info.txt` carries the
**correct** `startAddress = "0x00780000"`, and the app's string table shows it
prefers `/metainfo2.txt` from the medium. `/etc/version/ifs-root-version.txt`
says `version = 775` — also stale (current is 1076), consistent with an
emergency partition frozen at version 30.

> **HYPOTHESIS:** `ImageLayout.dat` is a vestigial default and the app uses the
> medium's `metainfo2.txt` addresses in practice. The evidence favours this
> (correct address in `imageInfo`, explicit metainfo parsing, per-image
> `Address` fields in `metainfo2.txt`), but it is not proven.
>
> **Operational consequence regardless:** never hand-drive `flashit`/`flashctl`
> from the emergency shell using addresses from `ImageLayout.dat`. Use the
> official updater, or addresses from `metainfo2.txt`. Writing `ifs-root` to
> `0x001C0000` would destroy `ifs-emg` — the one partition that must survive.

## 6. Effect on the recovery assessment

| Capability | Before | Now |
|---|---|---|
| Emergency image exists and is bootable | VERIFIED (from `metainfo2.txt`) | VERIFIED |
| Emergency image contents | **unknown** | **VERIFIED — full engineering environment** |
| Shell available in recovery | unknown | **yes** — `fesh -i` / `ksh`, both branches |
| Serial console | unknown | **yes** — `/dev/ser1`, SCIF1, 115200, *is* `/dev/console` |
| Network in recovery | unknown | **yes** — ASIX USB-Ethernet only, `en5`, telnet as root, no password |
| Remote debug | unknown | **yes** — `qconn` |
| Flash tools in recovery | unknown | **yes** — `flashctl`, `flashit`, `devf-generic` |
| Mount USB / SD / HDD / CD / NFS / CIFS in recovery | unknown | **yes, all** |
| Survives long enough to use | — | **only with `/HBpersistence/DeveloperMode`** |
| Serial pin location on the board | — | **unknown — bench task** |

`docs/06-recovery-strategy.md` §2 is superseded by this document, and the
`ifs-root` bad **and** updater won't start row in its §4 table moves from
*Unverified* to *High confidence, pending one bench test* — the bench test
being to locate the serial header and observe the emergency console.

This does **not** remove the need for a bench unit. It changes what the bench
unit is for: no longer "find out whether recovery works at all", but "locate
SCIF1 and prove the path end to end".
