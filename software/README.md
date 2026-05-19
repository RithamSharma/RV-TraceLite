# Bare-metal software flow

`tests/trace_demo.S` is an understandable RV32I program with a three-iteration loop, two nested calls/returns, a direct jump, a result store, and an illegal-instruction trap. The expected result written to address `0x300` is 9.

The currently reproducible simulation flow is:

```sh
make software
```

It uses `tools/build_demo_image.py`, a deliberately tiny deterministic encoder for exactly this program, and writes a 32-bit-word `$readmemh` image plus a listing under the ignored `software/build/` directory. This fallback is not presented as a general assembler.

When a RISC-V GNU bare-metal toolchain is available, run:

```sh
make software-gnu RISCV_PREFIX=riscv64-unknown-elf-
```

The GNU command uses RV32I and ILP32 explicitly. A tool named `riscv64-unknown-elf-gcc` can produce RV32I binaries; the prefix describes the compiler host package, while `-march` and `-mabi` select the target ISA and ABI.
