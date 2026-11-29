# Hardware / Software Architecture Assessment & Capability Matrix

## 1. Platform, as established from the firmware

| Layer | Finding | Status |
|---|---|---|
| CPU | **Renesas SH-4, 32-bit little-endian.** ELF `e_machine` = 42 (`EM_SH`) on every binary; QNX `startup_header.machine` = 42 | VERIFIED |
| OS | **QNX Neutrino 6.3.2** (`RL_qnx_os_632_PSP3_08124A`, from the `ifs-emg` boot banner). Kernel `proc/boot/procnto-instr` (*instrumented* variant — tracing compiled in), `ldqnx.so.2` interpreter, `/dev` resource-manager model | VERIFIED |
| Memory map | image loaded at `0x08010000`, `paddr_bias 0x80000000`, `ram_size 0x051ef004` (~85 MB) | VERIFIED |
| Boot chain | `ipl` → `fpga` → `ifs-root` (LZO) → `/etc/mmi3g-srv-starter.cfg` (93 processes, 106 interfaces, 27 packages) | VERIFIED |
| FPGA | Xilinx (`vid=0x10ee`), device id `0x9308`. Hosts the **audio DMA fabric**: channels `ent3`, `navi`, `SDS`, `BT-Tr`, `NAD`, `tones1`, `MicINRefBTNad` | VERIFIED |
| Graphics | NVIDIA **`0x10de:0x0187`** (`io-display -dvid=0x10de,did=0x187` in the `ifs-emg` boot script), drivers `devg-nv.so`, `devg-NVMiniRM`, `devg-NVTIRM`, `io-media-nvidia`, `layermanager_nvidia.cfg`; OpenGL ES 1.x (`libGLES_CM.so.6`) | VERIFIED |
| Debug / console | **SCIF1 serial console at 115200 8N1 RTS/CTS** (`devc-sersci -b115200 -c44000000/16 scif1` → `/dev/ser1`, and `/dev/console` → `/dev/ser1`). PCI bus via `pci-sh7785` + `/etc/pci-3g_9308.cfg`. `qconn` (Momentics target agent) ships in `ifs-emg` | VERIFIED |
| Vehicle bus | MOST (`MuINIC`, `*_MOST` service components, FBlock IDs e.g. `0x2F` A2DP / `0x2C` AVRCP), CAN via gateway | VERIFIED |
| Application layer | **IBM J9 JVM** (`/j9/bin/libj9vm23.so`, `libj9jit23.so`, `libj9gc23.so`) running `/lsd/lsd.jxe` (14.3 MB JXE) | VERIFIED |
| Network | full TCP/IP (`npm-tcpip-v4.so`), `inetd`, FTP, **ASIX USB-Ethernet driver** (`devn-asix.so`) | VERIFIED |
| Storage | HDD (`start_hddmgr.sh`), `fs-qnx6`/`fs-qnx4`/`fs-dos`/`fs-cd`, `iofs-pfs`, SQLite 3 | VERIFIED |
| Media | `mme-becker` (Harman Multimedia Engine), `io-media` graph, MP4/AAC + WMA9 parsers/decoders | VERIFIED |
| iPod/AMI | `iofs-ipod.so`, `iofs-usb-ipod.so`, `iofs-ser-ipod.so` | VERIFIED |

### Two architectural facts that shape everything

1. **The modification surface is configuration, not code.** The platform is
   driven by large plain-text/XML configs — `mmi3g-srv-starter.cfg` (73 KB,
   93 process definitions), `sysregs-mmi3g-9308.cfg` (60 KB),
   `pss.cfg`, `diagnosis.cfg` (275 KB) — plus documented
   `/HBpersistence/*.sh` override hooks. The A2DP finding is the proof: a
   major feature gated by one commented line.

2. **There is a Java application layer.** A J9 JVM with JIT and a 14 MB JXE
   is the single most promising surface for *custom native MMI applications*
   without touching SH-4 code. The MMI3G-Toolkit's `jvm-extract` /
   `jvm_extract.sh` module exists precisely for this.

## 2. Option assessment

### Option A — Native QNX modernisation — **recommended, and already validated**

Retain kernel, drivers, HMI; extend services via configuration and the
`/HBpersistence` hooks.

The A2DP finding is a complete, worked proof that this option delivers. Its
reach is bounded by what Harman already shipped, but that turns out to include
a full Bluetooth profile stack, TCP/IP, a USB-Ethernet driver, AAC/MP4
parsers, SQLite, a JVM and OpenGL ES.

Where Option A runs out: anything requiring a modern Apple/Google protocol
stack (CarPlay, Android Auto, AirPlay) or H.264-class video. Those cannot be
configured into existence.

Building *new* SH-4 binaries is possible in principle — the ABI is standard
QNX/SH-4 ELF — but requires a QNX 6.x SH-4 toolchain, which is the hard
dependency (see `docs/07-toolchain-and-repos.md`).

### Option B — Full OS replacement — **not recommended**

Impractical, for concrete reasons now evidenced rather than assumed:

- SH-4 Linux exists but is marginal and effectively dead upstream.
- Every driver that matters is proprietary QNX: `devg-nv.so` /
  `devg-NVMiniRM` (display), `MuINIC` (MOST), the Xilinx `0x9308` audio-DMA
  fabric addressed via `-dhbfab` argument strings, `vdev-flexgps`,
  `iofs-hbextdrive`. There are no Linux equivalents and no public register
  documentation.
- Losing MOST means losing the amplifier, steering-wheel controls, climate
  integration and the instrument cluster — i.e. the factory integration the
  project exists to preserve.
- Performance: an SH-4 sized for 2009 workloads will not run a modern Linux
  media stack acceptably.

Conclusion: **the proprietary display, MOST and audio-DMA drivers do make
Option B impractical.** This answers that question in the brief.

### Option C — Hybrid Linux coprocessor — **recommended for everything Option A cannot reach**

Keep QNX as the vehicle-integration layer; add a concealed Linux SBC.

What makes this unusually clean on this platform, and these are verified
assets rather than hopes:

- `devn-asix.so` — the unit can bring up a **USB-Ethernet** link to an SBC
  with no new driver, giving IP connectivity between QNX and Linux.
- `npm-tcpip-v4.so` + `inetd` + `/etc/services` — a working IP stack to talk over.
- `AMI` is physically present in the glovebox, so a wired analogue/digital
  audio injection path already exists and is factory-supported.
- The FPGA audio fabric already has spare named DMA channels.

This is where CarPlay, Android Auto, AirPlay (`shairport-sync`), internet
radio, modern navigation, MQTT/REST and modern codecs belong. The project's
isolation requirement maps naturally: the SBC sits on USB-Ethernet and AMI
audio, with **no** path to CAN.

### Recommendation

**A then C, not A or C.** Option A for the Bluetooth/telephony/media
capabilities Harman already built (cheap, reversible, high success
probability). Option C for the modern-protocol capabilities that are
categorically absent. Option B is closed.

## 3. Capability & feasibility matrix

Feasibility is for *this* hardware, and distinguishes what the firmware
already contains from what must be added.

| # | Capability | Route | Feasibility | Evidence / blocker |
|---|---|---|---|---|
| 1 | **Bluetooth A2DP audio** | A | **High — in progress; two gates, not one** | Full stack in `PSSBSSProcess`; hardware path confirmed (local HCI UART, dedicated `BT-Tr` DMA channel, hardware ASRC on our FPGA generation). **Downgraded from *Very high* because the gate count went from one to two.** (a) *Profile/SDP layer:* the `A2DP_SINK`/`AVRCP_CONTROLLER` tokens are commented out of `pss.cfg`'s `Bluetooth.Services`; fixed via the reversible `/HBpersistence/startUsrPssBss.sh` hook, no flash write. (b) *HMI media layer:* `media.config.bt=notinstalled` is hardcoded in `resources/atip.properties` inside `lsd.jxe` under the comment "No BlueTooth media for SOP1", and because the value is not the empty string the HMI **never reads** the vehicle's `EOLFLAG_MEDIA_DEVICES_BLUETOOTH` coding flag — so no amount of VCDS coding can enable the menu entry on its own. Both the property name and the `installed`/`notinstalled` comparison literals are live code constants (`de.audi.atip.sysapp.SysConstManager`, `de.audi.tghu.media.app.MediaContent`). Gate (b)'s cheapest fix is one `-D` line in `lsd.sh`, which is a write to `efs-system` (restored by a stock re-flash) and rests on one unverified assumption. Net effect: audible audio is still reachable with no flash write at all; the *menu entry* is not. See `docs/12` §3/§6, `docs/05`, `docs/09`. |
| 2 | **AVRCP controls + metadata** | A | **Very high** | `BSS_AVRCP` config active, `AVRCP_CONTROLLER` token, `ST_AVRCP_CONTROLLER` in HMI, 604 AVRCP strings |
| 3 | Modern iPhone USB audio | A + C | Low (A) / High (C) | `iofs-ipod.so` targets the 30-pin/legacy iAP era. Modern iOS needs iAP2 over Lightning/USB-C — not present and not configurable. Via C: trivial. |
| 4 | **Apple CarPlay** | C only | Medium | Requires iAP2 + H.264 video + Apple MFi licensing. Nothing in firmware. Needs SBC + video injection into the NVIDIA layer or an RGB/LVDS path. Hardest target. |
| 5 | **Android Auto** | C only | Medium | Same shape as CarPlay, no MFi gate. AAOS/OpenAuto on the SBC. |
| 6 | AirPlay audio | C | **High** | `shairport-sync` on the SBC → AMI/aux. Audio-only, so no video problem. Good early Option-C win. |
| 7 | Wi-Fi connectivity | **C only — downgraded** | Low (A) / High (C) | Engineering menu reports `no WLAN`. No Wi-Fi driver in `ifs-root`. **And no engineering-menu footprint at all**: HN+ has `WLAN.esd` + `DiagnoseSetA00WLAN.esd`, ours has neither, nor any of HN+'s UMTS telephony screens (`docs/10` §7). MMI3G-Toolkit's `wifi-sta` module therefore has nothing on this build to attach to — consistent with it being **unverified against this firmware**. One nuance worth recording so it is not mistaken for hope: `EOLFLAG_DEVICES_WLAN` **does** exist in the HMI's EOL-flag table (index 44, `0 NONE / 1 PRESENT`, `docs/12` §4). The *flag* is defined platform-wide; the *driver* is absent from our `ifs-root`. A flag with nothing behind it does not make a capability. Treat as Option C. |
| 8 | **USB networking** | A | **Very high** | `devn-asix.so` + `npm-tcpip-v4.so` + `start_network.sh`. Upgraded from *High*: `ifs-emg`'s `/etc/umass-enum.cfg` shows `vdev-medialaunch` **auto-mounts** `devn-asix.so` as `en5` on enumeration for four specific VID:PIDs (`0b95:1720`, `0b95:7720`, `0846:1040`, `2001:3c05`) with a static 172.16.250.248/16 — so this is a factory-supported path, not an improvisation. **Corroborated on the production image too:** `efs-system:showIPaddress.sh` is literally `ifconfig en5 \| grep inet`, wired to a green-menu button on the `Config` screen, which also has direct `per 1 0x00090002` "Activate DHCP" / "Activate fixed IP" buttons and a `0x00090003` "Active IP: " readout. The capability-#8 test therefore needs **no modification**: plug in an ASIX adapter, press the button (`docs/10` §5.1, §8.4). A second factory IP path exists over MOST (`setipovermost.cfg` → `devn-mlb.so`, `en1`, `10.0.0.100`) but is **deliberately not used** — it puts IP on the vehicle bus, against the project isolation rule. Prerequisite for C. |
| 9 | Internet radio | C | High | Needs IP + modern TLS; QNX side has no usable TLS stack. Do it on the SBC. |
| 10 | Modern navigation services | A(partial) + C | Low (A) / High (C) | Nav DB is `8R0060884D_AN 5.1.3`, proprietary format. Live services/traffic belong on the SBC — HN+'s `OnlineTraffic`, `NavTrafficOnline`, `NavPSD`, `GoogleEarth` and four `Tvtpeg*` screens have **no counterpart on our build** (`docs/10` §7). **Three further confirmations that online services are absent from our build, not merely unexposed:** (i) HN+'s `lsd.sh` sets `-Donlineservices.url=http://menu.audi-online.de/menu/template`, `-DMMI3G_MyAudi.properties=/lsd/MMI3G_MyAudi.properties` and `-DmyAudi.IMSI=…`; **our `lsd.sh` sets none of them** — among `engineering.*`/online properties it sets only `base_dir`; (ii) neither properties file exists in our image — our `/lsd/` holds exactly `lsd.jxe` and `libjprof.so.1`; (iii) our `lsd.jxe` contains **zero** `de.audi.*online*` or `*MyAudi*` classes. The feature is absent at config, asset and code level. **Open issue: nav DB version shows blank since K0206 — diagnose before any further firmware work.** First concrete lead: HN+ has a `DB_VERSION_INFO` readout at `per 1 0x0003001a` that we lack; include it in the read-only address probe (`docs/05` §1a-pre). |
| 11 | **Custom native MMI applications** | A | **Medium–High — upgraded** | **Two independent code-execution hooks, both factory-provided, both needing zero flash writes.** (a) *Shell, unsigned:* `.esd` `script` widgets bind `value sys 1 0x0100 "<abs path>"` — root script execution from the green menu. `Scripts.esd` ships such a button pointing at `/scripts/myScript.sh`, which **does not exist** — an empty factory hook. The path lives in the `.esd`, and `.esd` files load from writable `/HBpersistence/engdefs`, so a custom screen can point it anywhere. Its host screen `AEVTest` parents to `Main`, so it is **reachable** (`docs/10` §4.2, §4.4). (b) *Java, inside the live HMI JVM:* the `job` widget ("scan for jobs", also on `AEVTest`) runs `JobManifestScanJob`, which globs **`/mnt/sdcard{1,2}/jobs/job.mf`**, reads `Main-Class` from the manifest and loads it via `JobClassLoader` on its own thread — i.e. custom Java running with access to the HMI's own object graph, from an SD card, reverted by ejecting it. **Caveat, unresolved:** full signed-JAR machinery sits in that path (PKCS7, X509, RSA/DSA, `-Digest-Manifest`); whether it is *enforced* is not established and needs Ghidra on `lsd.jxe` or a cheap bench test (`docs/10` §4.4). Route (a) has no signing gate at all and is the fallback. Both supersede the previous plan of editing `lsd.sh` *inside* the flash `efs-system` image — HN+'s `lsd.sh` injects `AppDevelopment.jar`/`texts.jar`/`DSITracer.jar` into `BOOTCLASSPATH` on file existence and **ours has no such block**, so that route touched flash; it is now the last resort rather than the only option. Java heap is 18 MB vs HN+'s 13 MB. Native SH-4 still needs a QNX 6 SH-4 toolchain. **Third hook, newly found and potentially the best of the three:** `atip.properties` sets `DevJXEPath=/HBextended`, and the green menu's `EngineeringApp` has `installJXE`/`deleteJXE` methods behind `engInstallJxeButton`/`engDeleteJxeButton` that shell out to `/bin/cp -V` to copy a `lsd.jxe` from `/fs/sd0`, `/fs/sd1` or `/fs/usb0` into `/HBextended` — two slots, `lsd.jxe` and `lsd2.jxe`. Corroborated independently by our factory `preUpdateScript`, which deletes exactly those three paths. **But no loader preferring `/HBextended/lsd.jxe` has been found** — our `lsd.sh` and HN+'s both hardcode `-jxe:/lsd/lsd.jxe` — so whether this is an addon-JXE slot, a staging area, or dead code on this variant is **unresolved**; three readings enumerated at `docs/12` §5.2. Note the recovery asymmetry: no `efs-extended.efs` ships in the package, so a bad JXE in `/HBextended` is **not** cleared by a stock re-flash (`docs/12` §5.3). Also newly available: the full JXE resource archive is now extractable and CRC-verified (`tools/jxe_resources.py`, 150 entries), which makes the HMI's own configuration and all its Java string constants readable. See `docs/08` §4.2, `docs/10` §4.4, `docs/12` §5. |
| 12 | OEM-style custom GUI | A | **Medium–High — upgraded** | Mechanism **verified in our own `lsd.sh`**: `-Dde.audi.tghu.engineering.base_dir=/HBpersistence/engdefs`, read by `de.audi.parser.ScreenParser`. That path is currently a symlink into the 96%-full flash `efs-system`; replacing it with a real directory on the persist partition deploys custom `.esd` screens **without writing flash at all** — reversible, and the strongest confirmed extension point on the platform. The `.esd` grammar is now fully documented and tooled (`tools/esd.py`, `docs/10`): 8 widget types, 4 binding forms, 659 widgets and 604 persistence items mapped across our 155 screens, with screenshots available via `/dev/layermanager`. Display is 800×480 LVDS (`audi800x480_B2.edid`). See `docs/08` §4.1, `docs/10`. |
| 13 | Vehicle telemetry / diagnostics | A | **High** | `diagnosis.cfg` (275 KB), `dev-irc`, `ToolkitDTC.esd`, `can-scanner`/`dtc-checker` modules. **Read-only first**, per project rule. **New:** `MMI3GApplication` reads **`/HBpersistence/diagnosis.cfg` and `/HBpersistence/diagdebug.cfg`**, so the diagnostic configuration is overridable from the persist partition with **no flash write** — the same hook pattern as `startUsrPssBss.sh` (`docs/06` §3.2b). Factory read-only harness now identified: an empty `engdump/here` on a USB stick triggers `persistSysInfo.sh` to dump `pidin`/`showmem`/`/dev/shmem` traces/cores/errlogs/IRC logs plus a PNG screenshot, with **no modification to the unit** (`docs/10` §5.2). `ircCtrl /dev/irc Startoperation 0x502 1|2` flushes IRC logs; `echo s-shot 0 <f>.png >/dev/layermanager` captures the screen. 118 `per 3` CAN/vehicle-coding bindings mapped across our 155 screens. **New, and a significant addition:** the HMI's own EOL-flag system is now fully extracted — **62 named flags with documented enumerations and numeric indices** (`sysconst.properties` + `map.properties` inside `lsd.jxe`), plus the coding addresses `SysConstManager` reads them from (`AMI_ACTIVATION_PATH`, `APP_DEACTIVATION_PATH` with per-app masks, `MFL_PRESENT_PATH`, `hfpActivationAddress`, `VehicleDerivatAddress`, …). This is a read-only feature map of the whole unit. Two immediate payoffs: `EOLFLAG_AMP` (index 2, `0 NONE / 1 STANDARD / 2 BOSE`) **answers the amplifier-variant pre-flight item by reading one flag**, and `EOLFLAG_MEDIA_DEVICES_BLUETOOTH` (index 59) is the coding bit behind capability #1's second gate. See `docs/12` §4. |
| 14 | REST API / MQTT | C | High | No TLS/HTTP client on QNX worth using. SBC job; bridge to QNX over USB-Ethernet. |
| 15 | Secure software updates | A + C | Medium | `cipher-aes.so` exists; the factory updater runs **unsigned** root ksh from removable media, so the platform offers no signing to build on. Any signing must be added by us, on the SBC side. |
| 16 | Modern audio codecs | A(partial) + C | Medium (A) / High (C) | Already present: MP4/AAC parser, WMA9, SBC. Absent: Opus, FLAC, modern AAC profiles. A2DP-AAC is a plausible Option-A extension (`AdditionalDecoders`). |
| 17 | External compute integration | C | **High** | USB-Ethernet + IP + AMI audio = a clean, reversible, isolated interface |

### Immediate highest-value targets

1. **A2DP + AVRCP** (#1, #2) — essentially solved analytically; execute it.
2. **USB networking** (#8) — already-present driver; unlocks all of Option C.
3. **Read-only telemetry** (#13) — safe, well-supported, satisfies the project's
   "read-only interfaces initially" rule.
4. **AirPlay** (#6) — cheapest meaningful Option-C demonstration.

### Deliberately deferred

CarPlay (#4) and Android Auto (#5). Both need video injection into a 2009
NVIDIA/MOST display chain — the single hardest unsolved problem here, and one
that should not be attempted before Options A and C are both working.
