# Architecture

RVTrace-Lite is a retirement-based control-flow trace prototype for a single-hart RV32I PicoRV32 system. PicoRV32 is a separately licensed processor under `third_party/`; the adapter, classifier, packet encoder, FIFO, UART transport, host decoder, and verification environment are project code.

The prototype is inspired by instruction-trace concepts but is not an official RISC-V E-Trace implementation. It supports aligned 32-bit RV32I instructions, bare-metal execution, conditional branches, direct and indirect jumps, ABI-conventional calls and returns, and the trap indication exposed by PicoRV32 RVFI.

## Data path

```text
program memory -> PicoRV32 -> RVFI adapter -> retirement classifier
    -> packet encoder -> trace FIFO -> serializer -> UART TX
    -> Python stream decoder
```

`picorv32_rvfi_adapter` exposes the retired instruction, its PC, architectural next PC, and trap status. The classifier uses those architectural values, never fetch or speculative state. Normal sequential instructions are suppressed, while control-flow events and traps become the fixed 16-byte packets defined in [packet-format.md](packet-format.md).

The encoder produces an initial SYNC and periodic SYNC packets. Since PicoRV32 retirement cannot be backpressured, an event that arrives while the encoder is blocked is explicitly counted as lost. Once output space returns, the encoder emits OVERFLOW followed by a new SYNC. Packet data remains stable while `valid` is asserted without `ready`.

The FIFO absorbs short UART stalls and records its high-watermark. The serializer transmits each packet little-endian through an 8-N-1, 115200-baud UART. The host decoder validates framing and packet fields and can recover by scanning for a structurally valid marker.

## FPGA integration

The Urbana top level uses the board's 100 MHz oscillator, synchronizes and debounces `BTN0`, and drives the FTDI bridge receive input from the FPGA UART transmitter. Four LEDs replay retired control-flow event types at a human-visible rate. The replay queue is observational: it cannot alter processor execution or UART packets, and its overflow is displayed explicitly.

The baseline top uses the same processor, memory image, device, clock, and implementation flow without the trace path. This provides the paired utilization and timing comparison recorded under `results/`.

## Design boundaries

- One RV32I hart with no compressed instructions, caches, MMU, or operating system.
- Calls and returns are annotations based on documented ABI instruction patterns.
- PicoRV32 exposes trap occurrence through RVFI but not an architectural trap cause.
- Finite buffering cannot guarantee lossless trace for an unlimited event stream at UART speed; loss is detected and reported.
- All production RTL is synthesizable SystemVerilog; test-only behavior remains in self-checking testbenches.

## Repository layout

```text
constraints/   Urbana pin and timing constraints
docs/          architecture, protocol, verification, and bring-up guides
results/       measured simulation, Vivado, and physical-board evidence
rtl/           project RTL grouped by function
scripts/       environment, Vivado build, and programming scripts
software/      bare-metal demo source and linker script
tb/            self-checking SystemVerilog tests
tests/         Python unit tests
third_party/   pinned PicoRV32 Git submodule and license
tools/         image builders, decoders, receiver, and analysis utilities
```
