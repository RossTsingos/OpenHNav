# v0.11 — offline Bluetooth diagnostic baseline

Status: research only; not a deployable release. No changes to vehicle startup hooks, firmware, SD cards or main.

## Reproduced observations
Two individual GCF trace files were analysed:
- v0.7.0, capture 000309, pss_trace_00.log: 5265 GCF records; A2DP connect/configure/start each succeeded once; MediaPlayer connected once and later disconnected; one AVRCP role parsing error and one NO_RESOURCES response.
- v0.8.1, capture 000138, pss_trace_00.log: 5994 GCF records; 885 empty-address history removal calls, 884 matching error response lines (not transaction-correlated), 885 CH_deleteDevice error lines. No successful A2DP start or MediaPlayer connected event in this capture.

These are per-file observations, not full-session totals. A connected/DECODED event is not evidence of audible output. Absence in a finite capture does not prove a feature never worked. The reports do not infer a successful pairing, root cause at instruction level, or the presence of a hardware limitation.

## Tool
Run on a host with Node.js:
    node tools/bt_trace_report.js --self-test
    node tools/bt_trace_report.js <local-trace-file>

The tool reads only supplied files and emits aggregate counts and event ticks; no raw trace records, MAC addresses or keys. Keep output local if the input is sensitive. Do not run on the head unit. Sixteen synthetic assertions passed in the development JavaScript runtime; the Node CLI wrapper and existing shell suite have not been executed there.

## Reliability review
The v0.10 hook counts process exit, not service failure. A running process with failed pairing or repeated history errors is not a healthy service. The v5 capture confirms the process survived 120 seconds. The cleanup hook attempts to move the device databases before deleting itself and launching stock. Its move results are not checked; the script review is not proof of a successful restoration. The existing shell tests exercise successful moves and factory launch under mocks, not real QNX or hardware behavior.

## Next research gates
1. Confirm factory pairing after recovery with the vehicle parked; preserve a backup.
2. Establish the executable format and disassembler support using the original local firmware corpus, without executing the binary.
3. Inspect Bluetooth history handling and compare the HNav and HN+ implementations offline; identify exact functions before making causal claims.
4. Require bench evidence of successful pairing, stable reconnects, AVRCP state transitions, and audible output separately. Treat incomplete traces as unknown rather than success.
5. Do not create a vehicle installation card until a separate reviewed design and recovery validation exist.

## Repository hygiene
The repository was public at review time. Raw firmware, device databases and diagnostic logs are present. Restrict visibility, review historical exposure, remove sensitive material from any future public distribution, and invalidate exposed pairing credentials by re-pairing after recovery. No sensitive raw content is copied into this report.

## Limitations
Binary fetch via the connector failed UTF-8 decoding; local execution environment was unavailable. No binary disassembly, emulation, on-car testing, or execution of the existing shell suite was performed.
