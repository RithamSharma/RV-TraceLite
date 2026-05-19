# RVTrace-Lite

RVTrace-Lite is an undergraduate FPGA research project that observes retired RV32I instructions, emits compact control-flow trace packets, buffers them, sends them over UART, and reconstructs execution on a host computer.

The trace design is an original, processor-independent prototype inspired by instruction-trace ideas. It is **not** an implementation claiming official RISC-V E-Trace compliance.

## Current status

The complete simulation-to-UART design is implemented and self-checking. PicoRV32 executes a nested-call/branch demo; RVTrace-Lite emits fixed-width packets through a FIFO and 8-N-1 UART; the exact simulated wire bytes decode in Python. The supplied Urbana pins are captured in a reduced XDC and paired Vivado batch scripts build the traced and baseline designs.

Vivado and a connected FPGA are not available in the current development environment, so bitstream generation, post-route measurements, programming, and a physical UART capture remain hardware-side steps. No FPGA measurement is invented.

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
make bitstreams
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
