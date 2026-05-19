# Proposed optional extension: compact PC-delta packets

This extension should begin only after a physical baseline capture and paired Vivado reports exist.

## Research question

How much can signed PC-delta fields reduce trace bandwidth for branch- and call-heavy RV32I workloads without causing excessive FPGA cost or weakening recovery?

## Hypothesis

Most source-to-source and source-to-target control-flow distances in small bare-metal programs fit in a signed 8- or 16-bit delta. A variable-length delta packet should materially improve the call-heavy result, where the fixed 16-byte format is currently near break-even, while periodic absolute SYNC retains recovery.

## Method

1. Preserve the version-1 fixed format as the baseline.
2. Measure delta distributions for the three existing workloads and at least two larger programs.
3. Define short, medium, and absolute packet forms with unambiguous framing.
4. Extend the independent reference model before changing RTL.
5. Re-run corruption, backpressure, UART, and physical-capture tests.
6. Compare bytes, packets, LUTs, registers, BRAM, worst slack, and decoder recovery distance against version 1 using identical builds.

## Expected trade-offs

Bandwidth should fall, especially for calls and loop branches. Costs include packet-length control, a more complex byte-stream framer, more verification cases, and possibly a longer encoder critical path. Absolute SYNC and OVERFLOW recovery remain mandatory.
