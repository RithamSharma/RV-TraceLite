# Evaluation method and current results

`make evaluate` runs three RV32I images through the actual PicoRV32, classifier, encoder, FIFO, serializer, and UART RTL. Each run must reach its checked program result and drain the trace transport without overflow.

The raw comparison record is analytically defined as 12 bytes per retired instruction: source PC, instruction, and architectural next PC. Prototype trace bytes are measured as accepted 16-byte packets. Thus `raw_retirement_bytes = retired_instructions * 12` is a labeled calculation; retired counts, packet counts, FIFO high-watermark, and program results come from RTL simulation.

The workloads are:

- `sequential`: 64 arithmetic increments, then result store and trap.
- `branch_heavy`: a 20-iteration loop with 19 taken and one not-taken branch.
- `call_heavy`: 12 calls and returns around a small function.

Results are written to `results/evaluation.csv` and plotted in `results/compression_ratio.png`. Trace stall cycles are zero by architecture: the observer has no retirement-ready path. A zero does **not** imply guaranteed losslessness; the overflow flag is separately checked.

FPGA resource overhead and maximum-frequency columns remain blank until paired Vivado baseline/trace synthesis and implementation runs are available. They must never be filled from simulation or estimates.
