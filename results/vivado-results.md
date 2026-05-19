# Vivado implementation results

These measurements come from paired non-project-mode Vivado 2026.1 implementation runs on 2026-08-10. Both designs target `xc7s50csga324-1`, use the same Urbana pin constraints, program image, 100 MHz clock constraint, and implementation commands. The baseline omits RVFI and all trace transport logic; the traced design includes RVFI, classifier, encoder, FIFO, serializer, and UART.

| Metric | Baseline | RVTrace-Lite | Overhead |
|---|---:|---:|---:|
| Slice LUTs | 849 | 1126 | +277 (+32.63%) |
| Slice registers | 514 | 893 | +379 (+73.74%) |
| Block RAM tiles | 1 | 3 | +2 (+200.00%) |
| Post-route WNS | +3.241 ns | +2.704 ns | -0.537 ns |
| Post-route WHS | +0.094 ns | +0.056 ns | -0.038 ns |

Both designs meet the requested 100 MHz clock. This is an achieved frequency result, not a maximum-frequency claim; no clock-period sweep was performed. Both designs have zero failing timing endpoints, zero unrouted nets, and zero DRC violations.

The traced methodology report contains three `SYNTH-6` warnings: each inferred block RAM has no optional output register merged into it. These are documented advisories, not hidden errors. The design retains its tested single-cycle interfaces because timing closes with positive margin. There are no `TIMING-18` unconstrained-I/O warnings after marking the asynchronous pushbutton and board-facing status outputs as false paths.

Generated bitstream SHA-256 values:

- Traced: `645a0e52f874d2bc086a23f61993d8d053db01abcd6912d74d880794b4dde9d0`
- Baseline: `a40b15876acad45cf6e03778141a601899c2a3bacf4a485ecd7317db3c2a90d6`

Raw reports and bitstreams are generated under `build/vivado/` and `build/vivado_baseline/`. The machine-readable paired result is `results/vivado_comparison.csv`.
