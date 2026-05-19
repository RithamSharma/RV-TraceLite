# Urbana FPGA bring-up

## Board facts used

The supplied `Urbana.xdc` identifies a 100 MHz oscillator on N15, bridge UART TX on B16, bridge UART RX on A16, button 0 on J2, and LEDs 0-3 on C13/C14/D14/D15. The official schematic confirms that these UART names are from the FTDI bridge's perspective: FPGA-to-host transmission must drive the bridge's `UART_RXD` net on A16. The project uses the documented XC7S50-CSGA324 device at speed grade -1: Vivado part `xc7s50csga324-1`.

Only TX is needed. The reduced `constraints/urbana_rvtrace.xdc` deliberately excludes unrelated DDR, HDMI, SD, and other ports and restores the 10 ns `create_clock` constraint that was commented in the supplied master file.

## Build

Install Vivado with Spartan-7 device support, initialize the submodule, and run:

```sh
git submodule update --init
make software
make VIVADO=/home/rithams/Vivado/2026.1/Vivado/bin/vivado bitstreams
```

The batch script writes checkpoints, utilization, timing, DRC, methodology, and the bitstream under `build/vivado/`. Review every critical warning and verify nonnegative post-route slack before programming.

`make bitstreams` also builds `urbana_baseline_top` without RVFI or trace logic and extracts paired utilization/timing data into `results/vivado_comparison.csv`. Use these paired reports for overhead claims; do not compare against unrelated tool settings.

The completed Vivado 2026.1 run met timing at 100 MHz and produced both bitstreams. Exact utilization, slack, hashes, and report checks are in `results/vivado-results.md`.

## Board operation

1. Connect the board's programming/UART USB connector and power it.
2. Program `build/vivado/rvtrace_lite_urbana.bit` through Vivado Hardware Manager, or run `make VIVADO=/home/rithams/Vivado/2026.1/Vivado/bin/vivado program`. If multiple XC7S50 devices are connected, pass the Hardware Manager device name as `HW_DEVICE=...`.
3. Open the enumerated serial device at 115200 baud, 8 data bits, no parity, one stop bit.
4. During event replay, the four LEDs show branch `0001`, jump `0010`, call `0100`, return `1000`, and trap `1111`. A `1010` pattern indicates trace/display overflow. After replay, LED0 is heartbeat and LED3 is the final trap status.
5. Hold button 0 for at least 10 ms to restart the demo.

The board enumerated as Xilinx JTAG+Serial device `88742923025D`; interface 0 was JTAG and interface 1 (`/dev/ttyUSB1` in the validation run) was the UART. Prefer the stable `/dev/serial/by-id/...-if01-port0` link rather than assuming the numeric device name. The physical capture and decoded output are recorded in `results/hardware-validation.md`.

The current demo intentionally ends in an illegal instruction, so LED3 staying on after execution is expected. The official Urbana documentation confirms that the pushbuttons normally output zero and output one while pressed, matching the active-high reset conditioner.
