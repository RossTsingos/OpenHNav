# v0.11.1 vehicle report — capture provenance review

Status: fix unproven; no further vehicle release approved.

## User-observed symptoms
The installation UI displayed DONE. Screenshots show the phone selecting the MMI as audio output, the MMI Bluetooth device screen offering Disconnect for both handsfree and audio player, and the Media source screen saying No device connected. A PIN prompt displayed null; telephone and Bluetooth menus also showed waiting/disabled states. The screenshots do not establish a common timestamp or the active variant. Phone output selection does not prove successful decoding or audible playback.

## Supplied capture
- startUsrPssBss.sh.live is 2618 bytes, explicitly v0.10, SEQ="5 2 1". It is byte-identical to the v0.10.0 archive capture 000234.
- pssbss.log last recorded launch is v5; no v6 launch appears.
- pss.cfg.live matches the factory SHA-256 1905fe90d01f80572b2e667f9d27ac1fde91f411f406a265cbdb2a5c014d24fa. This is the stock path, not evidence that the process is using it.
- The actual v0.11.1 installation ZIP snapshots before changing configuration. This is a plausible pre-install capture. No installation log or post-v6 capture was supplied.
- The supplied core (421888 bytes, ELF32 little-endian SuperH QNX core) has SHA-256 8858a8a59d4752da5252225c2e1e536f3d8d6e6655008e9ec68171e45c33cf18. It matches four historical files in the v0.4.0 and v0.5.0 archives exactly. It is not evidence of a new crash.
- Trace: 1559 GCF records. Zero A2DP Start responses, AVRCP Connect responses, media connection-state events or history removal calls; 48 "phone not opened" errors. MediaRmPlayer1 event destination registration succeeded. No completed pairing/playback sequence was captured.
- Process list contains PSSBSSProcess, io-audio and media processes. Liveness alone is not evidence of a working media path.
- RAM disk has 23004 KB free, persistent HDD partition 331597 KB free, system flash 3784 KB free. No obvious full-filesystem explanation in this snapshot.

## Decision
The v6 package itself was checked: its configuration differs from v3 only in the controller limit (1 -> 2). Whether v6 actually ran is not established. Do not infer an HFP conflict or successful AVRCP fix from this capture. Obtain the SD card's top-level openhnav/log.txt and newest capture from after the reported symptoms, without publishing raw phone/device data. Keep the existing recovery package and restore factory functionality using a reviewed recovery path before any further vehicle experiments. No binary patch or vehicle-ready update is justified by this evidence. Future bench acceptance gates: correct active variant, actual pairing, A2DP transaction success, stable media-state event, audible output, no history loop, validated rollback.

Only sanitized aggregate findings are recorded; no raw traces, core files, addresses or keys are included.

## Follow-up: installation log received
The v0.11.1 installation log reports unit 9308, mode install, pre-change hook POSIX cksum `388587596 2618` (v0.10), stock configuration `4068508684 19395`, then `v6 configuration and hook installed; one-time history reset requested`, `lsd.sh unchanged; repeat insertion captures diagnostics only`, and `RESULT: OK`. This establishes reported successful installation, not runtime activation. The prior capture is pre-change. Expected post-change hook checksum is `1205053007 2683`, v6 configuration `1887885792 19457`. Still missing: post-reboot launch record and trace covering the failed playback attempt. No new patch or release is justified until those are available.
