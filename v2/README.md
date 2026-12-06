# RVTrace-Lite v2 — recoverable control-flow trace

This is an additive experimental implementation; v1's RTL, UART format and
measured results remain unchanged. V2_0 traces a single-hart RV32I retirement
stream, reconstructing ordered retired PCs **and next PCs** against the exact
immutable instruction image used by the processor. It does not trace register
values, memory values, trap causes or timing. RV32C, self-modifying code,
multiple harts and ordinal rollover (2^32 retirements) are outside scope.

## Architecture

RVFI -> block encoder -> bounded frame FIFO -> variable-length serializer ->
ready/valid bytes -> optional UART (trace_v2_uart). No processor stall.
The encoder tracks up to 64 retirements, packs conditional branch outcomes
LSB-first, omits static JAL targets, and ends a block on JALR or an unexpected
next PC / trap. The decoder walks the instruction image using those outcomes
and static immediates. JALR / trap targets use signed byte displacements in
1, 2 or 4 bytes, modulo 2^32. Every block starts with absolute PC and ordinal,
so synchronization is at most 64 retirements apart when there is no loss.
A branch with target equal to fall-through can use either outcome for identical
PC reconstruction.

Frames have little-endian fields:

| Field | Bytes | Meaning |
|---|---:|---|
| Kind | 1 | 0 normal, 1/2/3 indirect delta 8/16/32-bit, 4/5/6 trap or unexpected delta 8/16/32-bit, 7 END |
| Ordinal | 4 | zero-based first retirement index; END carries total |
| PC | 4 | first retirement PC; END carries final next PC |
| Count | 1 | 1–64 retirements, 0 only for END |
| Branch count | 1 | number of conditional outcomes |
| Bitmap | ceil(branch count / 8) | LSB-first, unused bits zero |
| Delta | 0/1/2/4 | relative to final retired instruction's PC |
| CRC-16 | 2 | CCITT-FALSE, initial FFFF, poly 1021, no final xor |

The body and CRC are escaped: 7E -> 7D 5E; 7D -> 7D 5D. A 7E byte is
sent before and after each frame. Maximum unescaped body size 23 bytes.
CRC protects headers, outcomes and targets. It detects corruption with high
probability, not cryptographic integrity. End marker is emitted on a single
flush pulse after the final retirement. Missing frames, including dropped
tail frames, are reported by an ordinal gap or missing END. The decoder
never interpolates a missing PC. If the encoder's output slot is occupied
and another block completes, the entire completed block is dropped and
the number of lost retirements is accumulated. The next available block
resynchronizes; END is not discarded. A partial block at flush is retained
until the buffer accepts it. Overflow-free operation depends on link
bandwidth and FIFO depth; real 115200-baud UART is very slow relative to CPU.

## Reproduce

From repository root:

```sh
git submodule update --init --recursive
python3 -m unittest discover -s v2 -v
python3 v2/model_benchmark.py
# Install Verilator (5.x), gcc-riscv64-unknown-elf, binutils-riscv64-unknown-elf.
python3 v2/run_rtl.py
# Separate overflow stress is automatically included. Change the service rate:
python3 v2/run_rtl.py --assembly-only --depth 64 --period 100
vivado -mode batch -nojournal -nolog -source v2/synth_compare.tcl
```

The RTL harness independently records every RVFI (PC, instruction, next PC,
trap) event directly at the CPU output and each accepted serialized byte.
It asserts exact reconstruction and bit-for-bit equivalence to the model,
checks expected program results, measures FIFO high watermark and loss,
and tests deliberate FIFO overflow using depth 2 and one byte per 100 cycles.
It also checks that retained post-loss PCs and next PCs match the raw RVFI
records. Raw logs, byte captures and CSV are generated in build/v2.
Default byte period 1 is an ideal sink, **not** a physical UART measurement.
Hardware comparison uses identical FIFO depth and excludes CPU and UART;
the v1 wrapper includes classifier, and the v2 encoder classifies internally.
Synthesis is not place-and-route or a measured board Fmax.

## Evidence status

Executed here: eight Python unit tests (including 3,000 mixed branch/jump
retirements, 64 branch bitmap, signed delta widths, CRC corruption, gaps,
tail loss and recovery) and independent RV32I subset interpretation of the
three original assembly workloads. Four C workloads were compiled with host
C compiler and results verified against separately computed expectations.
The committed results/model_evaluation.csv is **software model evidence**.
The prior v1 values come from results/evaluation.csv (existing RTL results).
The model treats the terminal illegal word as a trap retirement with next PC
equal to its PC; RTL may report a different trap next PC.

Not executed here: RV32I cross-compilation, Verilator simulation, actual FIFO
occupancy, Vivado synthesis, FPGA UART capture. The necessary tool binaries
are absent in the local environment. Do not cite results as hardware data
until the RTL and synthesis flows have actually run. No hardware numbers
were fabricated.

## Model results (all frame/escape/CRC/END bytes included)

| Workload | Retired | V1 bytes | V2 model bytes | PC-only bytes |
|---|---:|---:|---:|---:|
| Sequential | 67 | 32 | 46 | 268 |
| Branch-heavy | 44 | 352 | 34 | 176 |
| Call-heavy | 40 | 432 | 223 | 160 |

Branch-heavy traffic improves by 90.34% versus v1, 5.18x versus PC-only and
15.53x versus full retirement logging. The sequential test regresses against
v1 because v2 includes integrity, periodic synchronization, and END framing.
Call-heavy trace still exceeds PC-only (1.39x) because indirect returns end
blocks early. A return-address predictor/stack with explicit mismatch escape
is a possible follow-on optimization, not an implemented or verified feature.

## Decode a captured stream

```sh
python3 v2/decode_capture.py build/v2/branch_heavy.bin software/build/branch_heavy.hex --output build/v2/decoded_pcs.csv
```

The command returns nonzero if data is missing or invalid; an intact
CRC-checked stream alone is not proof of agreement with ground truth.
