# The Bluetooth Hardware Path — Which Radio, Which Audio Channel

This document answers the question the project brief posed as a prerequisite:
whether native Bluetooth audio is *absent, disabled, dependent on proprietary
components, or constrained by hardware*.

**Answer, from our own firmware: the head unit contains its own Bluetooth
controller, driven by `PSSBSSProcess` over an FPGA UART, with a dedicated
bidirectional audio DMA channel and a hardware sample-rate converter in that
path. Native Bluetooth audio is _disabled by configuration_, not absent and not
blocked by missing hardware.**

Every claim below is traced to a named file in `8R0906961DF`. Where a conclusion
is inference rather than observation it is marked **HYPOTHESIS**.

---

## 1. There are two independent Bluetooth stacks on this platform

This was not previously understood, and it changes how the PoC must be
reasoned about. The DF update ships firmware for both.

| | **BTHS** | **MMI (PSSBSSProcess)** |
|---|---|---|
| What | Separate Bluetooth Handset ECU | Head unit's own stack |
| OS | velOSity (Green Hills) | QNX Neutrino 6.3.2 |
| Source tree | `vw_bths/...` | Harman StarRec PSS/BSS |
| Profiles | HFP, phonebook, speed-dial, SMS | HFP/HSP, **A2DP, AVRCP**, PBAP, DUN … |
| A2DP capable | **No** | **Yes** |

### 1.1 BTHS is telephony only — it has no A2DP at all

`3/BTHS/` ships four payloads per hardware variant (variants 1, 18, 19, 20, 22,
24, 25):

| File | Container | Inflated | Build label |
|---|---|---|---|
| `BTHS_Core/*/default/CoreApp.bin` | 204,913 → gzip | 1,503,296 | `bths_core_0400_09-08-2011_Flash` |
| `BTHS_HMI/*/default/HMI.bin` | 610,905 → gzip | 1,794,112 | `bths_hmi_0400_09-08-2011_Flash` |
| `BTHS_SU_{1,2}/*/default/SwUpd.bin` | 204,913 → gzip | 456,080 | `SwUpd` |
| `BTHS_T9/*/default/T9_LDB.bin` | 468,217 → gzip | 569,408 | `bths_t9_0400_09-08-2011_Flash` |

Container format (determined here, not documented upstream): a 64-byte header
with the build label as a NUL-padded ASCII string at offset `0x20`, followed by a
standard gzip stream at offset `0x40` carrying the same label as its embedded
filename. All four inflate cleanly.

Identity is unambiguous from retained source paths in `CoreApp`:

```
..\..\..\vw_bths\sources\platform_independent\bths_hsm_qep\source\bths_hsm_qep_hsm2hmi.c
..\..\sources\platform_dependent\bths_velosity\bths_core\bths_bt_glue.c
..\..\sources\platform_independent\bths_pap_ext\bths_ab\bths_ab_phonebook.c
..\..\sources\platform_independent\bths_pap_ext\bths_ab\bths_ab_speeddial.c
..\..\sources\platform_independent\bths_pap_ext\bths_sms\bths_sms_sm.c
 [%s] Bluetooth: HF_EVENT_SERVICE_DISCONNECTED. cmdOnDisc=%d
```

Searching both `CoreApp` and `HMI` for `A2DP`, `AVRCP`, `SBC`, `AVDTP`, `HFP`,
`HSP`, `PBAP`, `SDP`, `L2CAP` and `RFCOMM` returns **zero hits for every token**.
The only profile evidence is `HF_EVENT_*` (hands-free). `HMI.bin` holds 87
`Bluetooth` strings, all pairing/device-list UI in DE/EN/FR/IT/ES.

`T9_LDB.bin` is a T9 predictive-text language database — for entering contact
names, which confirms the module's scope is phone/phonebook/SMS.

**Consequence: had Bluetooth audio depended on BTHS, the project would be
hardware-blocked.** It does not.

> Caveat on scope: this is a firmware-content finding. It does not establish
> whether *our specific car* has a BTHS module fitted. It establishes only that
> if it does, that module is not the path to A2DP.

### 1.2 `BTHS` is also an SDP token — do not confuse the two

`BTHS` appears in `pss.cfg`'s `Bluetooth.Services` list
(`RFCOMM,BTHS,FBUS_RFCOMM,…`). In that context it is one of the SDP records the
**MMI** publishes, almost certainly a Harman proprietary handset service.
The ECU and the token share a name and are different things.

---

## 2. The MMI's own radio — the full chain, verified

`PSSBSSProcess` links `libpal_bt.so`, confirmed from its dynamic dependency
list:

```
libasound.so.2  libc.so.2  libm.so.2  libpal_audio.so  libpal_bt.so
libpal_core.so  libpal_nad_ctrl.so  libparsercreator.so  libscp_core.so
libsocket.so.2  libtools.so
```

`usr/lib/libpal_bt.so` (24,576 bytes) is the platform-abstraction layer for the
Bluetooth controller. Its complete set of meaningful strings:

```
/HBpersistence/bdaddr.txt
UART_BAUDRATE
BT_UART_EVENT_THREAD
UART_RESET_DEV
/dev/sysregs/BtReset
UART_RESET_ACTIVE
UART_RESET_INACTIVE
eventThreadExecute
writeThreadExecute
UART_DEV
/dev/serfpga1
```

So the control path is:

```
PSSBSSProcess (QNX, SH-4)
  └── libpal_bt.so
        ├── /dev/serfpga1          HCI transport — UART on the Xilinx FPGA
        └── /dev/sysregs/BtReset   hardware reset line for the BT chip
```

`/dev/serfpga1` is one of four FPGA serial ports declared in
`etc/mmi3g-srv-starter.cfg` (`serfpga1`–`serfpga4`); `serfpga3` is used by the
iPod driver. `BtReset` is declared in `etc/sysregs-mmi3g-9308.cfg` as a 1-bit
read-modify-write field at FPGA offset `0x00000000`, shift `0x02`, initialised at
startup.

A local reset line and a local HCI UART together mean the Bluetooth controller is
**inside the head unit**. `/HBpersistence/bdaddr.txt` — the unit's own BD_ADDR,
held in writable persistence — confirms a locally-addressed radio.

> **Recovery implication, and it is a real one.** `bdaddr.txt` lives on the
> persist partition. If `/HBpersistence` is wiped or restored from another unit,
> the Bluetooth MAC changes and every existing pairing breaks. Add it to the
> backup set in [`docs/06`](06-recovery-strategy.md).

The chipset is not identified **from the firmware**: no vendor strings (CSR,
Broadcom, BlueCore) and no firmware-patch or `.psr` references appear in
`libpal_bt.so`. **HYPOTHESIS:** the controller ships with its HCI firmware in
its own ROM, since nothing in the update patches it.

> **This no longer needs disassembly to settle.** Our firmware already has a
> green-menu screen that reads it: `AAA7VersionBt.esd` →
> `screen VersionBt Version`, `table content per 1 0x000F0023`, label
> `"BT HW SW info"`, 3 rows
> ([`docs/10`](10-engineering-screen-map.md) §2.3). A dashboard read on the car
> should give the controller's hardware and software version with no tooling,
> no serial console and no modification. It is the first item of PoC rung −1
> ([`docs/05`](05-poc-a2dp-plan.md) §1a-pre) precisely because a controller
> without A2DP/SBC support in its own ROM would invalidate the plan — and this
> is the cheapest way to find that out.
>
> Related free reads on the same page: `BTConnectedDevices` (`0x000F0024`),
> `Telephony`'s `0x000F0000` / `0x000F0002` / `0x000F0022`, and the
> `Environment` screen's `per 1 0x00050038` "Bluetooth device address" — the
> HMI-side view of `bdaddr.txt` above, and the value to record before touching
> persistence.

---

## 3. The audio path already exists — and has a sample-rate converter

This was the risk that [`docs/05`](05-poc-a2dp-plan.md) rung 7 ("audio audible")
flagged as the hardest and least knowable. It is now substantially de-risked.

`etc/mmi3g-srv-starter.cfg:838` configures the FPGA audio DMA channels:

```
-dhbfab vid=0x10ee,did=0x9308,
        device=ent3,base=0x240000,… device=navi,base=0x0180000,…
        device=SDS,base=0x160000,…  device=BT-Tr,base=0x140000,int=7,mode=dma,dma=0,
        device=NAD,base=0x00300000,… device=tones1,base=0x002A0000,…
-dhbfacb vid=0x10ee,did=0x9308,device=MicINRefBTNad,base=0x000E0000,int=6,mode=dma,dma=5
```

Two dedicated Bluetooth channels exist in the FPGA audio matrix:

- **`BT-Tr`** at base `0x140000` — the Bluetooth audio transfer channel
- **`MicINRefBTNad`** at `0x000E0000` — microphone input reference for
  Bluetooth/NAD echo cancellation

`PSSBSSProcess` links `libpal_audio.so`, so it drives these directly.

**The decisive detail is `BtAsrcSel`**, declared in
`etc/sysregs-mmi3g-9308.cfg` as a 1-bit RMW field at FPGA offset `0x00000040`:

```
<device> BtAsrcSel  ,  0x00000040, RMW,  0x01,  0x01,  0x00,  NO,  NO,  4,  YES,  NULL </device>
```

ASRC = **asynchronous sample-rate converter**. A hardware resampler sitting in
the Bluetooth audio path is exactly what a 44.1 kHz A2DP stream needs to enter an
audio matrix clocked at 48 kHz. Its existence is strong evidence that the
Bluetooth audio channel was **not** designed as a narrowband-telephony-only path.

### 3.1 `BtAsrcSel` is FPGA-generation dependent — and we have it

`sysregs-mmi3g-9308.cfg` is not one register map but **14 blocks**, each selected
by FPGA version code via `<fpgaid>`. `BtAsrcSel` is present in 9 and absent in 5:

| Blocks | FPGA version codes | `BtReset` | `BtAsrcSel` |
|---|---|---|---|
| 1–5 | `0x00040000`, `0x00030000`, `0x00020000`, `0x00010100`, `0x00010000` | yes | **yes** |
| 6–9 | `0x06080201`, `0x06062201`, `0x06050301`, `0x06032301` | yes | **yes** |
| 10–14 | `0x06030901`, `0x06020101`, `0x06011201`, `0x05121301`, `0x05091501` | yes | **no** |

The older codes are datestamps (`0x05091501` = 2005-09-15, `0x06032301` =
2006-03-23); the newer ones are sequential generations. `BtAsrcSel` was
introduced at the 2006-03-23 build and is in **every** FPGA generation after it.

Our unit is in the current generation: `MainUnit-version.txt` gives
`fpga-version = 2020`, and block 1 — which has the ASRC — covers label codes
including `09324A`, a 2009 date consistent with a 2010 vehicle. Block 1 is the
newest block in the file and matches the `SystemFPGA.hbbin` (746,472 bytes)
shipped by this very update.

**Conclusion: our hardware has the Bluetooth ASRC.** The five blocks that lack it
are pre-production 2005–early-2006 FPGAs.

---

## 4. `pss_hci.cfg` — a factory HCI tracing config, in our own firmware

`pss_hci.cfg` ships in our update at
`3/sss/general/0/default/pss_hci.cfg`, sha256
`7097986ea902a5afb2b2f97e305402b0851c7c150a9905b9718bec91060b805c`
(alongside `pss.cfg`, sha256 `1905fe90d01f80572b2e667f9d27ac1fde91f411f406a265cbdb2a5c014d24fa`).

Diffing the two shows `pss_hci.cfg` is a pure **observability** variant:

```diff
-#HostAgent.RegfCall_1_2  = CALL SRC:0 BSS_Debug debug_mode=BSS_HCI_DEBUG_ON;
+HostAgent.RegfCall_1_2  = CALL SRC:0 BSS_Debug debug_mode=BSS_HCI_DEBUG_ON;
-MonitorService.LogMode = 1
+MonitorService.LogMode = 3
+MonitorService.ReceiveEnable = 1
-MonitorService.MonitoringEnable = 0
+MonitorService.MonitoringEnable = 1
-SSS_GCFRouter.MsgQueueSize = 500
+SSS_GCFRouter.MsgQueueSize = 1000
```

Critically, **the A2DP services line stays commented out in `pss_hci.cfg`**:

```
# Bluetooth.Services=RFCOMM,BTHS,…,A2DP_SINK,A2DP_SOURCE,AVRCP_TARGET,AVRCP_CONTROLLER,A2DP,AVRCP,HSP
```

It changes what the stack *reports*, never what it *does*.

That makes it the ideal first step of the PoC — strictly better than the plan's
current rung ordering:

1. It is **factory-authored**, so it carries no risk of a malformed config
   killing hands-free telephony.
2. It needs **no file authoring** — point the override hook at a path that
   already exists.
3. It can be run **before any functional change**, to capture a baseline HCI
   trace of the stock stack and confirm the instrumentation works while the
   system is still known-good.

The production config also explains why monitoring is off by default, in a
comment worth preserving:

```
# 16.10.08 AParmakovic
# Disable Monitoring at startup. Aktivation will be done after startup.
# Problem occured while playing DVD Tracks with audio breaks during PSSBSSProcess startup.
# To many GCF-Traces decrease performance.
```

So expect audio glitching while tracing is active. It is a diagnostic mode, not
a mode to leave enabled.

---

## 5. `sss` is not inside any `.efs` image — three paths, one directory

An inventory correction with direct bearing on the PoC's revert procedure.

`pss.cfg` is **not** shipped inside `efs-system.efs`, and the DF update contains
no `efs-extended.efs` at all. The `sss` tree ships as a **plain directory
deliverable** at `3/sss/general/0/default/`, which the updater writes into the
`efs-extended` partition.

`mmi3g-srv-starter.cfg:799` then pass-through-mounts it:

```xml
<Name>ln</Name>
<Args>-f -Ps /mnt/efs-extended/sss/general /mnt/sss/general</Args>
```

and `efs_symlinks.cfg` adds `/mnt/efs-extended,/sss,/HBpersistence/sss`.

So these three paths are **the same directory**:

| Path | Used by |
|---|---|
| `/mnt/efs-extended/sss/general/` | the real location |
| `/mnt/sss/general/` | production `PSSBSSProcess.sh` |
| `/HBpersistence/sss/general/` | the factory developer script |

The factory developer script and production therefore differ only in *filename*
(`pss_hci.cfg` vs `pss.cfg`), not in directory. Two consequences:

- Route B in [`docs/05`](05-poc-a2dp-plan.md) §1 ("remount `/mnt/sss` rw and edit
  in place") targets the **`efs-extended`** partition — not `efs-system` as the
  plan implies. Worth correcting there.
- Because no `efs-extended.efs` ships in this update, `pss.cfg` is **not
  replaced** by a DF re-flash. A modified in-place `pss.cfg` would therefore
  *survive* re-flashing this firmware — which makes Route B less reversible than
  it appears, and strengthens the case for the `/HBpersistence` hook.

---

## 6. Where this leaves the capability question

| Question from the brief | Finding | Confidence |
|---|---|---|
| Is native BT audio **absent**? | No. A2DP/AVRCP are built into `PSSBSSProcess`; `STORAGETYPE_A2DP`/`SC_A2DP`/`ST_AVRCP_CONTROLLER` are in `MMI3GApplication`; `MT_BT`/`MT_RCP` and the full connect/query command set are in `lsd.jxe` | **Verified** |
| Is it **disabled**? | Yes — by one commented line in `pss.cfg`, withholding the SDP records | **Verified** |
| Does it depend on a **proprietary component**? | Only on `PSSBSSProcess` + `libpal_bt.so`, both already present and running | **Verified** |
| Is it **hardware constrained**? | No. Local HCI UART, local reset, dedicated `BT-Tr` DMA channel, and a hardware ASRC present on our FPGA generation | **Verified** |
| Will audio actually be **audible** at 44.1 kHz stereo? | Not yet established. The ASRC makes it plausible; the `BT-Tr` channel's width and the `BSS_A2DP.AudioSink1` device mapping remain unmeasured | **Open — bench test** |

The remaining risk at rung 7 is now a **narrow, specific question** — whether the
`BT-Tr` DMA channel and FPGA routing carry stereo 44.1 kHz, or are provisioned
only for the mono narrowband audio that HFP needs today — rather than the open
unknown it was. One further negative stands unchanged: our `PSSBSSProcess`
contains no `AudioMatrixService` (HN+ does), so whatever audio routing is
required must be achieved through the services we do have.
