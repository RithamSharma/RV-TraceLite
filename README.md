# RVTrace-Lite

RVTrace-Lite is an undergraduate FPGA research project that observes retired RV32I instructions, emits compact control-flow trace packets, buffers them, sends them over UART, and reconstructs execution on a host computer.

The trace design is an original, processor-independent prototype inspired by instruction-trace ideas. It is **not** an implementation claiming official RISC-V E-Trace compliance.

## Current status

The complete simulation-to-bitstream design is implemented and self-checking. PicoRV32 executes a nested-call/branch demo; RVTrace-Lite emits fixed-width packets through a FIFO and 8-N-1 UART; the exact simulated wire bytes decode in Python. The supplied Urbana pins are captured in a reduced XDC, and Vivado 2026.1 successfully builds both the traced and baseline designs for `xc7s50csga324-1`.

The current demonstration design meets the 100 MHz constraint with +2.903 ns post-route setup slack, +0.036 ns hold slack, zero timing failures, zero unrouted nets, and zero DRC violations. Measured paired utilization is recorded in [the Vivado results](results/vivado-results.md). The bitstream was programmed into an Urbana board and its physical 160-byte UART output decoded into the expected ten-event trace; see [the hardware validation](results/hardware-validation.md).

For demonstrations, the current bitstream also queues genuine retired control-flow events and replays them slowly on the four LEDs without changing the UART trace. See [the video demonstration guide](docs/video-demo.md).

Start with [the implementation guide](docs/implementation-guide.md), [packet specification](docs/packet-format.md), and [FPGA bring-up guide](docs/fpga-bringup.md).

Re-run the local tool inventory with:

```sh
make env
```

## Reproduce the verified flow

```sh
git submodule update --init
make test
make evaluate
```

The end-to-end test also prints the decoded simulated trace. For FPGA generation:

```sh
make VIVADO=/home/rithams/Vivado/2026.1/Vivado/bin/vivado bitstreams
```

With the powered Urbana board connected, program the traced image with:

```sh
make VIVADO=/home/rithams/Vivado/2026.1/Vivado/bin/vivado program
```

For live reception after programming the board, install pyserial and pass the actual enumerated device:

```sh
python3 tools/serial_trace.py /dev/your-device --baud 115200
```

The device name is never hardcoded.

## Important boundaries

- RV32I only, one hart, bare metal, 32-bit aligned instructions.
- Calls/returns are ABI-convention annotations.
- PicoRV32 exposes trap occurrence but not trap cause.
- Retirement cannot be backpressured; overflow is detected, reported, and followed by SYNC.
- This prototype is E-Trace-inspired and is not officially E-Trace compliant.
