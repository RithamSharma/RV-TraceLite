# Third-party processor

`third_party/picorv32` is the upstream YosysHQ PicoRV32 repository pinned as a Git submodule at commit `a473fc8fca393771d83b0ffcf0b14db3393339d8` (2026-07-31). Its ISC-style license is preserved in `third_party/picorv32/COPYING` and at the top of `picorv32.v`.

No PicoRV32 source file is modified. The Vivado flow generates an ignored compile wrapper that defines `RISCV_FORMAL` and includes the pinned upstream source, exposing its RVFI observation outputs without patching third-party RTL. All adapter, memory, classifier, packet, FIFO, UART, and top-level RTL outside the submodule is original RVTrace-Lite code.

PicoRV32's own `trace_valid`/`trace_data` feature is disabled and unused; it is not the RVTrace-Lite encoder.
