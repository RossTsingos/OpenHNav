# Recovery & Backup Strategy

Establish and **test** this before the first modification. Project
requirement, and the single highest-value task in the whole programme.

## 1. What the hardware gives you for free

The flash layout reserves a complete emergency system — VERIFIED from
`metainfo2.txt`:

| Image | Type | Address | Size |
|---|---|---|---|
| `ipl` | `Ipl` | `0x00000000` | 63,264 |
| `fpga-emg` | `EmergencyFpga` | `0x00100000` | 746,472 |
| `ifs-emg` | `EmergencyIfs` | `0x001C0000` | 4,666,284 |

`ifs-emg` is an independent, bootable QNX image (own `startup_header`,
`machine=42`, `startup_size=0xd108`, `imagefs_size=11,565,604`) at a flash
address **below** `ifs-root` (`0x00780000`). The IPL can therefore boot the
emergency system when the application image is bad.

**This is the platform's own safety net, and it is the reason a configuration-
level change (Route A in the PoC plan) is low-risk while an `ifs-root` patch is
not.** A broken `ifs-root` is in principle recoverable via `ifs-emg`; a broken
`ipl` is not.

### Hard rule

Never write to `0x00000000`–`0x0077FFFF` (`ipl`, `fpga`, `fpga-emg`,
`ifs-emg`). Everything the OpenHNav project needs lives at `0x00780000` and
above, or — better — in `/HBpersistence`, which is not re-flashed by the
updates in hand.

## 2. `ifs-emg` contents — gap now CLOSED

This section previously recorded that the emergency image could not be
extracted (`flags1 = 0x0d` = `VIRTUAL | COMPRESS_UCL`, i.e. UCL/NRV2B rather
than the LZO1X used by `ifs-root`).

**It has been extracted and inventoried — see
[`docs/04-emergency-image-analysis.md`](04-emergency-image-analysis.md).**
177 NRV2B blocks → 11,565,604 bytes, byte-exact against `imagefs_size`;
201 entries, 163 files. Byte-identical across T, AS, CC and DF.

Summary of what it gives you:

- **An interactive shell** (`fesh -i`, plus `/bin/ksh`) in *both* boot branches
- **A serial console** on SCIF1 at **115200** baud — and `/dev/console` is a
  symlink to `/dev/ser1`, so this is *the* console
- **Network recovery** via an **ASIX** USB-Ethernet adapter (the only network
  driver in the image), auto-configured as `en5` at 172.16.250.248/16, with
  `inetd` → **telnet as root with no password**
- `qconn` (QNX Momentics remote debug), `flashctl`/`flashit`/`devf-generic`,
  `fs-nfs3`/`fs-cifs`, USB mass storage, both SD slots, HDD and CD
- QNX Neutrino **6.3.2** PSP3, display GPU NVIDIA `0x10de:0x0187`

**One critical caveat, and one new mandatory first action:**

> Without `/HBpersistence/DeveloperMode`, `MMI3GEmergencyApp` shuts the unit
> down on a countdown and takes the shell with it. The path is referenced by
> the emergency app **and nothing else in the entire firmware**, so creating it
> is inert in normal operation.
>
> **Create `/HBpersistence/DeveloperMode` as the first on-car action of the
> programme — before the A2DP proof of concept.** `echo dummy >
> /HBpersistence/DeveloperMode`. Revert is `rm`.

Also carried over from `docs/04` §5: **never** hand-drive `flashit`/`flashctl`
using addresses from the emergency image's `/etc/system/ImageLayout.dat` — that
table is stale and lists `ifs-root` at `0x001C0000`, which is where `ifs-emg`
now lives. Use the official updater, or `metainfo2.txt` addresses.

## 3. Backups to take, in priority order

### 3.1 Off-car, from the firmware packages (do now — costs nothing)

Already achieved for DF. Keep, with hashes:

- `ifs-root.ifs`, `efs-system.efs`, `ifs-emg.ifs`, `SystemFPGA.hbbin` (both)
- the full `metainfo2.txt` set — these carry the 71 + 40 CRC32 records that
  define a valid flash
- `3/sss/general/0/default/pss.cfg` →
  `1905fe90d01f80572b2e667f9d27ac1fde91f411f406a265cbdb2a5c014d24fa`

**Rescue the T / AS / CC trees and the HN+ archive out of `~/.Trash` first.**
They are the only comparative corpus and are one "Empty Trash" from gone.

### 3.2 On-car, before the first change

`/HBpersistence` is the irreplaceable partition — it holds pairings, phonebook
and settings, and is *not* shipped in these update packages. The factory
`preUpdateScript` itself preserves exactly these files, which tells you which
ones Harman considers critical:

```
/HBpersistence/oadb.dbf          # object/address database
/HBpersistence/PDL.dat
/HBpersistence/bss.ddb           # Bluetooth device database (pairings)
/HBpersistence/addressbook.db
```

Add one more that the factory script does **not** list, found in
`libpal_bt.so` ([`docs/09`](09-bluetooth-hardware-path.md) §2):

```
/HBpersistence/bdaddr.txt        # the head unit's own Bluetooth MAC
```

The Bluetooth controller is local to the head unit and its BD_ADDR is held here,
in writable persistence rather than in a chip ROM. If `/HBpersistence` is wiped,
or restored from a *different* unit, the car's Bluetooth address changes and
**every existing pairing breaks** — including pairings on phones you do not
control. Back it up separately and never cross-restore it between units.

Take a full recursive copy of `/HBpersistence` to USB, plus:

- `/mnt/sss/general/` (the whole directory, not just `pss.cfg`) — note this is
  a pass-through mount of `/mnt/efs-extended/sss/general`, and **no
  `efs-extended.efs` ships in the DF package**, so a re-flash will *not* restore
  it. This backup is the only copy. See `docs/09` §5.
- `/etc/version/`, `/etc/imageInfo/` — records the exact installed versions
- green-menu coding dump (MMI3G-Toolkit `coding_dump.sh`) — **capture the
  factory long-coding before touching anything**. The firmware also has its own
  mechanism: `AAAVersion.esd` carries three `export` blocks ("export version
  info", "export OnOffTimer info", "export EPromFlags info", each
  `scope "recursive"`), which dump a screen subtree's values. Factory-sanctioned
  and read-only. See [`docs/10`](10-engineering-screen-map.md) §4.3 — destination
  not yet determined.
- **the Bluetooth device address as shown in the `Environment` screen**
  (`keyValue per 1 0x00050038`) — the HMI-side view of `/HBpersistence/bdaddr.txt`
  (§3.2 below). Photograph it. It is a dashboard read, available before any
  shell access.
- `pidin` process list and `/etc/mmi3g-srv-starter.cfg` as-running

### 3.2a A factory dump harness, triggered by a file on a USB stick

`efs-system:persistSysInfo.sh` probes `/fs/usb0..3/engdump/here` and
`/fs/sd0,sd1/engdump/here` on startup and, **if one exists**, dumps system state
to `<device>/engdump/logData_state_<timestamp>/`. `copyToUSB.sh` does the same
on demand.

**Create an empty `engdump/here` on a USB stick and the unit dumps to it. No
modification to the unit at all.** Collected: `showmem -P -S`, `pidin info`,
`pidin arg`, `/dev/shmem/*.ass`, `/dev/shmem/*.bt`,
`/HBpersistence/core/*.core`, `/HBpersistence/errlog/*`,
`/HBpersistence/logData_*`, `/HBpersistence/irc/*` (flushed via
`ircCtrl /dev/irc Startoperation 0x502 1|2`), layermanager status, and a PNG
screenshot via `echo s-shot 0 <file> >/dev/layermanager`.

This is the cheapest state-capture available and it needs nothing but a USB
stick. Do it **before** the first change, as a baseline. Both scripts were read
in full before being recorded here, per the project rule; note that both
*delete* what they successfully copy. Full detail in
[`docs/10`](10-engineering-screen-map.md) §5.2.

### 3.2a Standing rule — suppress flash reclaim during writes

`/HBpersistence` is managed by `mmi3g-flashctl`, started from
`/etc/mmi3g-srv-starter.cfg:1137` with arguments confirmed in our own config:

```
-f /HBpersistence -r 4096 -t 2048 -p 100 -c 16 -s 300
```

It runs background **reclaim** (flash garbage collection). A reclaim interleaving
with a multi-file write is the documented route to corrupting persistence. Wrap
every write — including taking backups, creating `DeveloperMode`, and reverting:

```sh
touch /tmp/disableReclaim
trap 'rm -f /tmp/disableReclaim' EXIT INT TERM
# ... writes ...
sync
rm -f /tmp/disableReclaim
```

The `trap` is not optional. A sentinel left in place suppresses reclaim
indefinitely and will exhaust the partition — the HN+ live dump shows
`/mnt/efs-system` at 96% full with 1817 KB free, so the margins are thin.

### 3.3 Ideal, not yet available

A raw full-flash read via JTAG/BDM on the bench unit. This is the only true
bit-for-bit restore. Worth pursuing for the bench unit specifically; the SH-4
and the `0x10ee` (Xilinx) FPGA suggest accessible debug interfaces, but **no
header has been located or verified** — that is bench work, not firmware work.

## 4. Restore procedures, weakest to strongest

| Scenario | Restore | Confidence |
|---|---|---|
| A2DP config change misbehaves | `rm /HBpersistence/startUsrPssBss.sh`, reboot | **High** — the override path ships empty (confirmed from `efs_symlinks.cfg`), so stock falls through to the factory config |
| `pss.cfg` edited in place and wrong | remount `efs-extended` rw, restore from backup | **Medium — downgraded.** Only as good as your backup: a DF re-flash does *not* restore `pss.cfg`, because the `sss` tree ships as plain files and no `efs-extended.efs` exists in the package (`docs/09` §5) |
| Persistence corrupted | restore `/HBpersistence` from USB | Medium — some files may be regenerated/keyed |
| `ifs-root` bad | re-flash official DF package from SD/USB | Medium — depends on the updater still starting |
| `ifs-root` bad **and** updater won't start | `ifs-emg` emergency path: serial console or ASIX USB-Ethernet + telnet, then re-flash | **High, pending one bench test** — contents verified (`docs/04`); what remains is locating the SCIF1 header |
| HMI still runs but the system needs re-flashing | green-menu **"force an emergency update"** — `EmergencyUpdateAYes.esd`, `button per 1 0x0005003A`, behind a Yes/No confirmation | **Unverified** — see §4.1 |
| `ipl`/`fpga` bad | JTAG or module replacement | None without hardware access |

### 4.1 A possible fourth route: "force an emergency update"

Our firmware has a green-menu screen HN+ does **not**:

```
screen Yes EmergencyUpdate
   button
      value  per 1 0x0005003A ""
      label  "force an emergency update"
```

Reachable from the dashboard, behind a Yes/No confirmation, needing neither
serial console nor USB-Ethernet. If it does what the label says, it is a
recovery route available while the HMI still starts — the gap between "updater
won't start" and "needs a bench harness".

**Unverified, and it is a write, not an observation.** It may boot `ifs-emg`,
set a flag the IPL reads, or demand prepared media and brick the boot if none is
present. Unlike the read-only probes in
[`docs/10`](10-engineering-screen-map.md) §2.2, this one cannot be tested for
free. **Bench unit only**, with a prepared stock DF update medium already
inserted, and not before the `ifs-emg` path has been exercised once. Added to
the bench task list in §6.

## 5. The official update path is also a recovery path

The updater runs `preUpdateScript` / `postUpdateScript` from the update medium
as root (`#!/bin/ksh`), selecting the source from
`/HBpersistence/SWDL/update.txt` (`CD` → `/fs/cd0`, `SD1` → `/fs/sd0`,
`SD2` → `/fs/sd1`, `USB` → `/fs/usb0`). — VERIFIED

Two things follow:

1. **Re-flashing the stock DF package is a legitimate, documented recovery
   action** that restores `ifs-root` and `efs-system` to known-good state with
   intact CRCs. Keep a prepared, tested update medium on hand at all times.
2. The same mechanism executes arbitrary root shell from removable media.
   That is the platform's real modification surface — and the reason the
   project rule "review third-party scripts before root execution" is not
   paranoia. A hostile or careless update medium can write anywhere.

The scripts also document the read-write remount idiom:

```ksh
mount -u /mnt/sss        # rw
mount -u -r /mnt/sss     # back to ro
```

and `/mnt/ifs-root/usr/bin/mount_efs_rw.sh` does the equivalent for EFS.

## 6. Why the bench unit is still non-negotiable

The emergency image is now a known quantity, which changes *what* the bench
unit is for — not whether it is needed. The remaining unknown is physical:
where SCIF1 lands on the board. A spare bench-mounted HNav unit lets you:

- **locate the SCIF1 serial header** (115200 8N1, RTS/CTS) and observe the
  emergency console — the highest-value bench task, and the one that converts
  the recovery chain from "verified in firmware" to "verified in hardware"
- deliberately break `ifs-root` and prove the `ifs-emg` path works
- prove the SD/USB re-flash recovery works end to end
- confirm an ASIX USB-Ethernet adapter enumerates as `en5` and that telnet
  comes up — this doubles as the capability-#8 and Option-C prerequisite test
- settle the `DeveloperMode` branch question in `docs/04` §4
- **test "force an emergency update"** (§4.1) with stock media inserted — it is
  a write, and the only recovery route that is still entirely unverified
- **confirm the `sys 1 0x0100` script hook accepts a path outside `/scripts`**
  (`docs/10` §4.2) — if it does, later experiments can be driven from the
  dashboard with nothing in flash
- measure the FPGA Bluetooth audio path (PoC rung 7) without a car
- locate JTAG/BDM headers destructively if necessary

Until the emergency path has been exercised once, every on-car change should
be restricted to `/HBpersistence` — which, conveniently, is all the A2DP proof
of concept needs.

## 7. Pre-flight checklist

- [ ] T / AS / CC / HN+ rescued out of `~/.Trash`
- [x] `tools/ucl_nrv2b.py` written; `ifs-emg` extracted and inventoried — see `docs/04`
- [ ] **`/HBpersistence/DeveloperMode` created on the car** — do this first; see `docs/04` §4
- [ ] ASIX-chipset USB-Ethernet adapter acquired (`0x0b95:0x7720` or equivalent)
- [ ] Bench unit acquired
- [ ] SCIF1 serial header located; emergency console observed at 115200
- [ ] Stock DF update medium prepared and test-flashed successfully
- [ ] `ifs-emg` recovery exercised on the bench unit
- [ ] `/HBpersistence` backed up to USB
- [ ] USB stick with `engdump/here` prepared; baseline dump taken (§3.2a)
- [ ] Bluetooth device address recorded from the `Environment` screen (§3.2)
- [ ] Factory long-coding dumped and stored
- [ ] `pss.cfg` factory hash recorded
- [ ] Amplifier variant (Standard vs B&O) electronically confirmed
- [ ] Every toolkit script to be run has been read
