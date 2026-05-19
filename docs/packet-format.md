# RVTrace-Lite prototype packet format, version 1

This is a project-specific, E-Trace-inspired format. It is not RISC-V E-Trace compliant.

Every packet is 16 bytes. Multibyte integers are little-endian.

| Byte | Field | Meaning |
|---:|---|---|
| 0 | magic 0 | `0xA5` |
| 1 | magic 1 | `0x5A` |
| 2 | type | SYNC=1, BRANCH=2, JUMP=3, CALL=4, RETURN=5, TRAP=6, OVERFLOW=7 |
| 3 | flags | bit 0 branch-taken; bit 1 trap-cause-valid; others zero |
| 4-7 | source | retired instruction PC, or absolute synchronization PC |
| 8-11 | target | architectural next PC; equal to source for SYNC/OVERFLOW |
| 12-15 | metadata | trap cause for TRAP; dropped event count for OVERFLOW; otherwise zero |

An initial SYNC identifies the configured reset PC. A periodic SYNC supplies a fresh absolute PC. After detected event loss, the encoder emits OVERFLOW followed by SYNC. A receiver scans for the two magic bytes and then validates the type and reserved flag bits. The marker is not escaped, so recovery is probabilistic until a structurally valid packet or SYNC is found; a future research extension may add a CRC or COBS framing.

BRANCH packets are emitted for both outcomes. CALL means `JAL x1`; RETURN means canonical `JALR x0, 0(x1)`. Those labels are ABI heuristics.
