# RVTrace-Lite

RVTrace-Lite is an undergraduate FPGA research project that observes retired RV32I instructions, emits compact control-flow trace packets, buffers them, sends them over UART, and reconstructs execution on a host computer.

The trace design is an original, processor-independent prototype inspired by instruction-trace ideas. It is **not** an implementation claiming official RISC-V E-Trace compliance.

## Current status

Milestone 0 is complete: the initial architecture, verification strategy, environment inventory, risk register, milestone acceptance criteria, and ten-week schedule are documented. No RTL or FPGA constraints have been created.

Read [the architecture and execution plan](docs/architecture.md) and [the verification plan](docs/verification-plan.md).

Re-run the local tool inventory with:

```sh
make env
```

Development stops at each milestone for review and approval.
