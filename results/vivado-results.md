# Vivado implementation results

These measurements come from paired non-project-mode Vivado 2026.1 implementation runs, most recently repeated on 2026-08-11 after physical UART validation corrected the bridge-facing pin direction. Both designs target `xc7s50csga324-1`, use the same Urbana pin constraints, program image, 100 MHz clock constraint, and implementation commands. The baseline omits RVFI and all trace transport logic; the traced design includes RVFI, classifier, encoder, FIFO, serializer, and UART.

| Metric | Baseline | RVTrace-Lite | Overhead |
|---|---:|---:|---:|
| Slice LUTs | 849 | 1331 | +482 (+56.77%) |
| Slice registers | 514 | 1044 | +530 (+103.11%) |
| Block RAM tiles | 1 | 1 | 0 |
| Post-route WNS | +3.241 ns | +2.903 ns | -0.338 ns |
| Post-route WHS | +0.094 ns | +0.036 ns | -0.058 ns |

Both designs meet the requested 100 MHz clock. This is an achieved frequency result, not a maximum-frequency claim; no clock-period sweep was performed. Both designs have zero failing timing endpoints, zero unrouted nets, and zero DRC violations.

These traced figures include the human-visible event replay added for the video demonstration. In this implementation Vivado mapped the wide trace FIFO into distributed RAM, so its storage cost appears in LUTs instead of two extra BRAM tiles. The methodology report contains one `SYNTH-6` warning for the program-memory block RAM having no optional output register. This is a documented advisory, not a hidden error, and timing closes with positive margin. There are no `TIMING-18` unconstrained-I/O warnings.

Generated bitstream SHA-256 values:

- Traced demonstration build: `ba826547ebcc5b5fe6e33a4325a96e312197603001530445b0a3581e15466415`
- Baseline: `70069e1e0624c24b2174615be7218034195b9adbbdd3d22a868335bc95012eb0`

Raw reports and bitstreams are generated under `build/vivado/` and `build/vivado_baseline/`. The machine-readable paired result is `results/vivado_comparison.csv`.
