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

## 2. Gap: `ifs-emg` contents are unverified

`ifs-emg.ifs` has `flags1 = 0x0d` = `VIRTUAL | COMPRESS_UCL`. `ifs-root` uses
`COMPRESS_LZO` (`0x09`). UCL/NRV2B is a different algorithm, so
`tools/lzo1x.py` correctly refuses it rather than producing garbage.

**Consequence: we do not yet know what the emergency image can do.** Whether
it offers a shell, a serial console, or only a blind re-flash loop is
currently unknown. Until that is resolved, treat the emergency system as
"probably sufficient" rather than "known sufficient".

Action: implement an NRV2B decompressor (`tools/ucl_nrv2b.py`), extract
`ifs-emg`, and inventory it. ~60 lines; the block container is already handled
by `lzo1x.decompress_blocks`. **Do this before any on-car modification.**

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

Take a full recursive copy of `/HBpersistence` to USB, plus:

- `/mnt/sss/general/` (the whole directory, not just `pss.cfg`)
- `/etc/version/`, `/etc/imageInfo/` — records the exact installed versions
- green-menu coding dump (MMI3G-Toolkit `coding_dump.sh`) — **capture the
  factory long-coding before touching anything**
- `pidin` process list and `/etc/mmi3g-srv-starter.cfg` as-running

### 3.3 Ideal, not yet available

A raw full-flash read via JTAG/BDM on the bench unit. This is the only true
bit-for-bit restore. Worth pursuing for the bench unit specifically; the SH-4
and the `0x10ee` (Xilinx) FPGA suggest accessible debug interfaces, but **no
header has been located or verified** — that is bench work, not firmware work.

## 4. Restore procedures, weakest to strongest

| Scenario | Restore | Confidence |
|---|---|---|
| A2DP config change misbehaves | `rm /HBpersistence/startUsrPssBss.sh`, reboot | **High** — stock script falls through to the factory config |
| `/mnt/sss/pss.cfg` edited in place and wrong | remount rw, restore from backup | High, if backup exists |
| Persistence corrupted | restore `/HBpersistence` from USB | Medium — some files may be regenerated/keyed |
| `ifs-root` bad | re-flash official DF package from SD/USB | Medium — depends on the updater still starting |
| `ifs-root` bad **and** updater won't start | `ifs-emg` emergency path | **Unverified — see §2** |
| `ipl`/`fpga` bad | JTAG or module replacement | None without hardware access |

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

## 6. Why the bench unit is non-negotiable

The recovery chain above has exactly one unverified link (§2) and it is the
link you only exercise after you have already broken the car. A spare
bench-mounted HNav unit lets you:

- deliberately break `ifs-root` and prove the `ifs-emg` path works
- prove the SD/USB re-flash recovery works end to end
- measure the FPGA Bluetooth audio path (PoC rung 7) without a car
- locate JTAG/BDM headers destructively if necessary

Until the emergency path has been exercised once, every on-car change should
be restricted to `/HBpersistence` — which, conveniently, is all the A2DP proof
of concept needs.

## 7. Pre-flight checklist

- [ ] T / AS / CC / HN+ rescued out of `~/.Trash`
- [ ] `tools/ucl_nrv2b.py` written; `ifs-emg` extracted and inventoried
- [ ] Bench unit acquired
- [ ] Stock DF update medium prepared and test-flashed successfully
- [ ] `ifs-emg` recovery exercised on the bench unit
- [ ] `/HBpersistence` backed up to USB
- [ ] Factory long-coding dumped and stored
- [ ] `pss.cfg` factory hash recorded
- [ ] Amplifier variant (Standard vs B&O) electronically confirmed
- [ ] Every toolkit script to be run has been read
