# Urbana FPGA bring-up

## Board facts used

The supplied `Urbana.xdc` identifies a 100 MHz oscillator on N15, USB-UART TX on B16, USB-UART RX on A16, button 0 on J2, and LEDs 0-3 on C13/C14/D14/D15. The project uses the documented XC7S50-CSGA324 device at speed grade -1: Vivado part `xc7s50csga324-1`.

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
4. LED0 is heartbeat, LED1 trace activity, LED2 trace overflow, and LED3 processor trap.
5. Hold button 0 for at least 10 ms to restart the demo.

The current demo intentionally ends in an illegal instruction, so LED3 staying on after execution is expected. Button polarity is inferred as active-high from typical board use but is not stated in the supplied XDC; if reset remains asserted or never responds on hardware, confirm button polarity from the Urbana schematic and invert only the `BTN0` input to `reset_conditioner` if required.
