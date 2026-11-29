# Bluetooth Subsystem Analysis — MMI 3G High (HNav), HNav_EU_K0257_5_D1

Status of every claim below is marked **VERIFIED** (observed directly in the
firmware on disk) or **HYPOTHESIS** (inference, not yet proven).

---

## 1. Headline finding

**Native A2DP and AVRCP are fully present in the firmware currently installed
on the vehicle. They are disabled by a single commented-out line in a
plain-text configuration file.** — VERIFIED

The gating line lives in `pss.cfg`, which is a loose ISO-8859 text file on the
`sss` partition, mounted at `/mnt/sss/general/pss.cfg`.

```
# file: 3/sss/general/0/default/pss.cfg   (firmware), /mnt/sss/general/pss.cfg (target)
318| #-- BT - service
319| # SDP Record A2DP und DUN,...
320| #Bluetooth.Services=RFCOMM,BTHS,FBUS_RFCOMM,FBUS_L2CAP,HFPGW,IrMC,OPP,SDAP,SIMAP,SPPCRD,SPPDUN,A2DP_SINK,A2DP_SOURCE,AVRCP_TARGET,AVRCP_CONTROLLER,A2DP,AVRCP,HSP
321| # SDP SOP
322| Bluetooth.Services=RFCOMM,BTHS,FBUS_RFCOMM,FBUS_L2CAP,HFPGW,IrMC,SDAP,SIMAP,SPPCRD,SPPCRD_TERM,HSP
```

Line 320 is the development/engineering service list and includes
`A2DP_SINK, A2DP_SOURCE, AVRCP_TARGET, AVRCP_CONTROLLER`. Line 322 is the
active production ("SDP SOP") list and omits all four. The German comment on
line 400 (`#sollen externe encoder/decoder für SBC verwendet werden...`)
confirms these blocks were maintained by Harman as live configuration, not
dead code.

Everything downstream of that line is still **active**, not commented out:

```
385| #-- A2DP ----------------------------------------------------------------
387| BSS_A2DP.MaxSinkConnections = 1
388| BSS_A2DP.MaxSourceConnections = 1
391| BSS_A2DP.UseInternalSbcEncoder = YES
392| BSS_A2DP.InternalSbcEncoderFeatures = 0xFFFF02F0
393| BSS_A2DP.UseInternalSbcDecoder = YES
394| BSS_A2DP.InternalSbcDecoderFeatures = 0xFFFF02F0
397| BSS_A2DP.AudioSink1   = 0, 0, Sample, 3,  672, 20, 8192, 20, STREAM, SRC_Config1
398| BSS_A2DP.AudioSource1 = 1, 0, Sample, 3, 8192, 20,  672, 20, STREAM, SRC_Config1
409| BSS_A2DP.SRC_Config1_frequencies = 16000, 32000, 44100
411| #-- AVRCP ---------------------------------------------------------------
413| BSS_AVRCP.MaxControllerConnections = 1
414| BSS_AVRCP.MaxTargetConnections = 1
423| Media1.Name = MediaPlayer
424| Media1.Type = MEDIA_TYPE_BT_PLAYER
425| Media1.AudioConfig = AudioSink1
428| Media2.Name = MediaHeadphone
429| Media2.Type = MEDIA_TYPE_BT_HEADPHONE
430| Media2.AudioConfig = AudioSource1
435| MediaRMService.SvcCompNameList = MediaRm1, MediaRm2
449| HostAgent.RegfSvcList_22 = MediaService, MediaRMService
450| HostAgent.RegfCall_22_1  = EVNT MediaRmPlayer1 NAME=STARTUP;
451| HostAgent.RegfCall_22_2  = EVNT MediaRmHeadphone1 NAME=STARTUP;
457| # --- A2DP FBlock Dummy ----
458| HostAgent.RegfSvcList_24 = Bluetooth, MediaService
459| HostAgent.RegfCall_24_1  = EVNT Bluetooth NAME=BSS_SEND_DATA data={ 'MediaPlayer', '2F', '1', 'MediaHeadphone', '2F', '2' };
461| # --- AVRCP FBlock Dummy ----
462| HostAgent.RegfSvcList_25 = Bluetooth, MediaService
463| HostAgent.RegfCall_25_1  = EVNT Bluetooth NAME=BSS_SEND_DATA data={ 'MediaPlayer', '2C', '1', 'MediaHeadphone', '2C', '2' };
```

So the A2DP sink, the SBC codec, the audio device bindings, the sample-rate
converter, the AVRCP controller, the two media players and their MOST FBlock
registrations (`0x2F` = A2DP, `0x2C` = AVRCP) are all configured and started.
Only SDP service publication is withheld — meaning the unit never advertises
A2DP/AVRCP to a phone, so a phone will never attempt to stream to it.

### Why this is the whole story (and the one place it might not be)

- The config key names are present as string literals in the consuming
  binary, so these are live lookups, not vestigial text — VERIFIED
  (`Services`, `MaxSinkConnections`, `UseInternalSbcEncoder`,
  `UseInternalSbcDecoder`, `AudioSink%i`, `AudioSource%i`, `A2DP_SINK`,
  `AVRCP_CONTROLLER`, `MEDIA_TYPE_BT_PLAYER`, `MEDIA_TYPE_BT_HEADPHONE`).
- **HYPOTHESIS:** publishing the SDP records is *sufficient* to get audio.
  It is possible that the HMI additionally gates the new media source behind
  a car-coding / FaZit byte, in which case sound will stream but no "Bluetooth
  audio" entry will appear in the Media menu. See §5.

---

## 2. Where the Bluetooth stack actually lives

**The entire Bluetooth profile stack is host-side, running on the main unit's
SH-4 processor.** — VERIFIED

The implementing binary is:

```
/mnt/ifs-root/usr/bin/PSSBSSProcess    3,850,240 bytes, ELF 32-bit LSB, Renesas SH
```

It contains 423 A2DP strings, 604 AVRCP strings and 440 HFP strings. It is
Harman/Becker's "StarRec" PSS/BSS stack (`StarRec_PAL_calloc`,
`CDispatcher_SendGCFStruct2Router`, `configMgrGetValueIntegerElemDef`).

It publishes a QNX resource-manager namespace under `/dev/bt/`: — VERIFIED

```
/dev/bt/a2dpconf/     /dev/bt/a2dpdev/      /dev/bt/avrcpconf/
/dev/bt/avrcpdev/     /dev/bt/bdm/dev0      /dev/bt/bths/
/dev/bt/fbus/         /dev/bt/fbus/dev0     /dev/bt/fbusl/
/dev/bt/fbusl2c/dev0  /dev/bt/ftp/          /dev/bt/hfp/
/dev/bt/hspgw         /dev/bt/irmc/         /dev/bt/opp/
/dev/bt/oppClient     /dev/bt/pbap/         /dev/bt/sdap/
/dev/bt/simap         /dev/bt/spp/cDialup   /dev/bt/spp/sDialup
/dev/bt/sppcrd/
```

The A2DP error enumeration recovered from the binary shows a complete
AVDTP/A2DP capability negotiator covering **both SBC and MPEG codecs**:

- SBC parameters: `INVALID_SUBBANDS`, `INVALID_BLOCK_LENGTH`,
  `INVALID_ALLOCATION_METHOD`, `INVALID_MIN_BITPOOL_VALUE`,
  `INVALID_MAX_BITPOOL_VALUE`, `INVALID_CHANNEL_MODE`
- MPEG/AAC parameters: `INVALID_LAYER`, `INVALID_OBJECT_TYPE`,
  `NOT_SUPPORTED_CRC`, `NOT_SUPPORTED_VBR`, `NOT_SUPPORTED_MPF`,
  `NOT_SUPPORTED_MAXIMUM_SUL`, plus literals `MPEG`, `MPEG2`
- Roles: `A2DP_SINK`, `A2DP_SOURCE`; `BSS_AVRCP_REASON_NOT_SUPPORTED_CODEC_ROLE`

**HYPOTHESIS:** only the internal **SBC** codec is wired up by default
(`UseInternalSbcEncoder/Decoder = YES`, and `AdditionalEncoders` /
`AdditionalDecoders` are commented out). The MPEG/AAC paths exist in the
negotiator but there is no evidence on disk that an AAC decoder is registered
to A2DP. Expect SBC-quality audio initially.

---

## 3. Bluetooth radio hardware

The radio is on the main unit board, not in a separate module. — VERIFIED
by three independent pieces of evidence:

1. `pss.cfg` resets the controller through a main-unit system register:
   ```
   Bluetooth.UART_RESET_DEV    = /dev/sysregs/BtReset
   Bluetooth.UART_RESET_ACTIVE = FF
   ```
   `BtReset` is one of only two Bluetooth entries in
   `/etc/sysregs-mmi3g-9308.cfg`; the other is `BtAsrcSel`.
2. Transport is **HCI over UART** — there is a dedicated
   `pss_hci.cfg` with `BSS_Debug debug_mode=BSS_HCI_DEBUG_ON`.
3. The FPGA audio-DMA map in `/etc/mmi3g-srv-starter.cfg` (line 838) carries a
   dedicated Bluetooth audio channel:
   ```
   device=BT-Tr,base=0x140000,int=7,mode=dma,dma=0
   ... -dhbfacb vid=0x10ee,did=0x9308,device=MicINRefBTNad,base=0x000E0000,int=6,mode=dma,dma=5
   ```

### Consequence

Because every profile is implemented in host software over raw HCI, the
controller imposes no profile restriction. A2DP is carried on ACL/L2CAP,
which any HCI controller supports. **There is no Bluetooth-chipset reason
A2DP cannot work.** — VERIFIED (by construction of the architecture)

`BtAsrcSel` ("BT asynchronous sample-rate-converter select") plus
`BSS_A2DP.SRC_Config1_frequencies = 16000, 32000, 44100` show the hardware
audio path was specified for **44.1 kHz music**, not only 8/16 kHz telephony.
— VERIFIED (configuration intent); whether the FPGA channel will actually
carry stereo 44.1 kHz is HYPOTHESIS until bench-tested.

Note `48000` is absent from the SRC list. Phones negotiating A2DP/SBC
normally offer 44100, so this should not block, but a device that insists on
48 kHz may fail to configure.

---

## 4. The BTHS module is a red herring

`BTHS` appears in the active `Bluetooth.Services` list and ships as separate
firmware blobs in the update package: — VERIFIED

```
3/BTHS/BTHS_Core/{1,18,19,20,22,24,25}/default/CoreApp.bin     581,337 bytes
3/BTHS/BTHS_SU_1/.../SwUpd.bin
3/BTHS/BTHS_SU_2/.../SwUpd.bin
3/BTHS/BTHS_T9/.../T9_LDB.bin
3/BTHS/BTHS_HMI/...
```

`T9_LDB.bin` is a T9 predictive-text language database, which places BTHS in
the *telephony/phonebook/text* domain, not the audio-transport domain. A2DP
in this platform does not route through BTHS — it routes through
`PSSBSSProcess` and the `BT-Tr` FPGA DMA channel. — VERIFIED for the routing
path; the precise role of BTHS is HYPOTHESIS.

`CoreApp.bin` changed once across your upgrade history: identical in
`8R0906961T` and `8R0906961AS`, then changed for `8R0906961CC` and
`8R0906961DF`.

| Release | BTHS CoreApp.bin SHA-256 (truncated) |
|---|---|
| T (K0031_3) | `a3fc45ef44f6d673…d9e129e0` |
| AS (K0206_3) | `a3fc45ef44f6d673…d9e129e0` |
| CC (K0253) | `97124ca7ae602a18…d78af78c` |
| DF (K0257_5) | `97124ca7ae602a18…d78af78c` |

---

## 5. HMI support

The HMI binary already models A2DP as a first-class media source type. — VERIFIED

```
/mnt/ifs-root/usr/apps/MMI3GApplication    30,846,976 bytes, ELF SH
```

Relevant literals (39 A2DP/AVRCP hits, 1,551 "bluetooth" hits):

```
STORAGETYPE_A2DP          SC_A2DP            SC_AVRCP
A2DP_DEVICE_CONNECTED:    A2DP_1_NAME:       A2DP_2_NAME:
A2DP connected, AUDIO_SINK                   A2DP connected, AUDIO_SOURCE
A2DP is connected         ST_AVRCP_CONTROLLER            ST_AVRCP_TARGET
A2DP_1_REC_SIGNAL_STRENGTH_INDICATOR:
get Data for A2DP_DEVICE_CONNECTED
```

`STORAGETYPE_A2DP` alongside `SC_A2DP` (service capability) is the strongest
single indicator: the media browser has a storage-type enum entry for A2DP.
The `lsd.jxe` Java layer carries a further 22 AVRCP and 784 Bluetooth strings.

**HYPOTHESIS — the main open risk.** The HMI probably predicates the Media
menu entry on a service-capability bit (`SC_A2DP`) reported by the Bluetooth
FBlock over MOST. If publication of the SDP record also causes the FBlock to
report `SC_A2DP`, the menu entry should appear by itself. If instead the HMI
reads a car-coding byte, a coding change will be needed in addition. This is
resolvable only on hardware.

---

## 6. Your firmware upgrade path did not and cannot change this

`pss.cfg` is **byte-identical across all four releases you have**: — VERIFIED

```
sha256 1905fe90d01f80572b2e667f9d27ac1fde91f411f406a265cbdb2a5c014d24fa
  8R0906961T  (HNav_EU_K0031_3_D1)
  8R0906961AS (HNav_EU_K0206_3_D1)
  8R0906961CC (HNav_EU_K0253_D1)
  8R0906961DF (HNav_EU_K0257_5_D1)   <-- currently installed
```

The file's internal date-of-last-change comment reads `16.01.2009` and its
mtime is 17 Feb 2010. Chasing `HNav_EU_K0257_6_D1` (`8R0906961DQ`) for the
sake of Bluetooth audio is almost certainly pointless — the line has not moved
in four releases spanning 2010–2013. Obtain DQ for completeness, not for A2DP.

This also means the earlier intermediate updates were not required for this
objective.

---

## 7. The modification hook — no firmware patching required

`PSSBSSProcess` is not launched directly. It is launched by a wrapper script
that Harman shipped with a deliberate user override: — VERIFIED

```ksh
# /mnt/ifs-root/usr/bin/PSSBSSProcess.sh
#!/bin/ksh

if test -a /HBpersistence/startUsrPssBss.sh ; then
    /HBpersistence/startUsrPssBss.sh
else
    /usr/bin/PSSBSSProcess -f /mnt/sss/general/pss.cfg &
fi
```

Referenced from `/etc/mmi3g-srv-starter.cfg` as process 49, priority 11,
`BACKGROUND`, `OnTerminate=KEEP_INTERFACE`.

If a file exists at `/HBpersistence/startUsrPssBss.sh`, the system runs it
**instead of** the stock launch. `/HBpersistence` is the persistent writable
partition. Therefore native A2DP can be enabled by:

1. copying `pss.cfg` into `/HBpersistence`,
2. uncommenting line 320 / commenting line 322 in the copy,
3. writing a one-line `startUsrPssBss.sh` that launches `PSSBSSProcess -f`
   against the copy.

**No firmware image is modified. No compatibility check is bypassed. No
partition is re-flashed. Reverting is `rm /HBpersistence/startUsrPssBss.sh`
and a reboot.** This satisfies the project's reversibility requirement
exactly, and is strictly preferable to remounting `/mnt/sss` read-write and
editing the factory file in place.

For reference, the factory update scripts themselves demonstrate the
read-write remount idiom, should it ever be needed:

```ksh
mount -u /mnt/sss          # remount read-write
rm -R /mnt/sss/recog/ru_RU*
mount -u -r /mnt/sss       # restore read-only
```

`/mnt/ifs-root/usr/bin/mount_efs_rw.sh` exists for the same purpose on EFS.

Other `/HBpersistence` override hooks discovered (useful for later phases):
`replacedialog.sh`, `Splashscreen.png`, `startUsrPssBss.sh`, `NadEnable`,
`NadReset`, `navi/nobss`, `sss`, `engdefs`, `tools`, `TraceScopes`.

---

## 8. Answer to research task 11

> *Establish whether native Bluetooth audio is absent, disabled, dependent on
> proprietary components or constrained by hardware.*

**Disabled.** Not absent, not hardware-constrained, not dependent on any
component you do not already have.

| Candidate explanation | Verdict |
|---|---|
| Absent from firmware | **Refuted** — full A2DP/AVRCP stack in `PSSBSSProcess`, HMI storage type, active config blocks |
| Constrained by Bluetooth hardware | **Refuted** — host-side profiles over HCI UART; dedicated `BT-Tr` audio DMA channel; `BtAsrcSel` SRC register; 44.1 kHz configured |
| Dependent on a separate module (BTHS/NAD) | **Refuted for audio transport** — BTHS is telephony/phonebook/T9; audio path is FPGA DMA |
| Requires newer firmware | **Refuted** — `pss.cfg` byte-identical T → DF |
| Deliberately disabled in configuration | **Confirmed** — single commented line, production "SDP SOP" list |

Residual uncertainty is confined to two things, both bench-testable:
whether the FPGA/ASRC path sustains stereo 44.1 kHz, and whether the HMI needs
a coding bit to surface the menu entry.
