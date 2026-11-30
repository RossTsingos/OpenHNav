# v0.11.1 — staged AVRCP controller-limit experiment

**Status: bench development only; not approved for deployment in a vehicle.**

## Evidence and scope

- Original PSSBSSProcess from the supplied local archive has Git blob ID 84677a2f279b9d21420a1a707928aa1654e27e4d, matching the repository tree. ELF32 little-endian SH-4, QNX interpreter /usr/lib/ldqnx.so.2.
- Virtual address 0x08385ac4 maps to file offset 0x345ac4 and contains SDAP followed by NUL, confirmed on the original executable.
- Ghidra export and screenshots identify an event dispatcher at 0x081d7484 (provisional description), which calls the history insertion routine at 0x081e1010 for event 0x23, excluding SDAP. The history routine uses a 50-byte stride and copies strings via a strcpy wrapper. This does not prove the location of the corrupting write; caller arguments and concurrent access remain unresolved.
- v0.7.0 capture demonstrated A2DP start followed by AVRCP resource exhaustion and disconnection. v4 combined two changes (auto-connect and controller limit); v5 then removed HFP and pairing failed. A clean independent configuration experiment is warranted, not a blind executable patch.

## Change

v6 is the v3 traced configuration with precisely one modification: BSS_AVRCP.MaxControllerConnections changes from 1 to 2. HFP remains enabled and Media1.ControllerAutoConnect remains 0. The generated hook prefers v6 rather than v5; previous fallback sequence v2/v1/stock remains. This is not a fix for the history defect, and it is not known whether adding a controller slot will be sufficient.

## Reproduce the staged package

From the repository root:

    python3 tools/build_v011_bench.py out staged-v011

The builder accepts the existing exact v0.10 generated templates, checks SHA-256 pins, uses POSIX cksum for the new payload, and disables autorun. It does not overwrite the previous output. Only required card assets are copied, not device data. The installation refuses to proceed without explicit bench approval, which is not shipped. Keep the matching new uninstall package: the older one does not recognise the new hook.

## Verification performed locally

- Factory pss.cfg from backup matches the builder's expected SHA-256 (1905fe90d01f80572b2e667f9d27ac1fde91f411f406a265cbdb2a5c014d24fa).
- Generated v6 POSIX cksum: 1887885792 19457.
- Generated hook POSIX cksum: 1205053007 2683.
- Both staged directories: one-line configuration diff, no active autorun file and no approval marker.
- Bash syntax checks passed for the three generated shell scripts in each directory.
- Missing approval guard tested with a simulated 9308 filesystem root: refused installation, no persistent files created.
- Local ZIP integrity verified; SHA-256 manifest included.

## Unresolved release gates

No native code patch, no SH-4 disassembly beyond supplied Ghidra material, no real QNX execution, no full shell test suite, and no bench or on-car test was performed. The existing shell tests target v0.10 and require adaptation for v6 before relying on them. Existing watchdog measures process liveness, not Bluetooth health. The inherited cleanup hook does not check move results; the inherited installer modifies the HMI launch shell script, not just configuration. These are unresolved risks. Do not activate on the car. Validate recovery and pairing on an isolated unit, then compare identical v3/v6 test conditions. Require successful pairing, repeated reconnects, stable AVRCP, no malformed history loop and actual audible output; restore factory settings and check original functions.

Repository was still public at the time of this work. Do not publish raw traces, pairing data, firmware or generated card binaries. No new proprietary files were committed; only the host-side builder and this report.
