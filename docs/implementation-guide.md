# Implementation and learning guide

## Retirement classifier

`retire_classifier` is combinational because all required facts are present in one retirement record. Trap has priority. Legal RV32I BRANCH funct3 values produce EVENT_BRANCH, and `next_pc != pc + 4` supplies the runtime taken outcome. JAL writing x1 is annotated CALL; other JAL is a direct jump. Canonical `JALR x0, 0(x1)` is RETURN; other legal JALR is indirect jump. Invalid branch/JALR encodings fall back to sequential, so malformed opcodes cannot create plausible trace events.

## Packet encoder and overflow

The encoder has one registered output slot. This is what guarantees packet bits stay stable while downstream ready is low. Sequential retirement updates synchronization bookkeeping but normally emits nothing. Event packets contain absolute source and next PC values. A periodic SYNC is deferred until a sequential retirement if a control event has priority.

PicoRV32 has no retirement-ready input. If a new trace event arrives while the encoder output cannot advance, it increments `dropped_event_count` and sets a sticky overflow status. Once space returns, OVERFLOW reports the count and a SYNC supplies a new absolute recovery PC. Loss is visible rather than silently corrupting reconstruction.

## FIFO

The FIFO stores fixed 128-bit packets. Push and pop are independently defined by ready/valid handshakes. On a simultaneous transaction, occupancy is unchanged and both pointers advance. At full occupancy a simultaneous pop permits a push, avoiding an unnecessary bubble. The count never exceeds DEPTH or goes below zero, and a separate high-watermark register supports experiments.

## UART path

The serializer latches one packet and presents bytes from index 0 through 15, so the framing magic appears on the wire first and all multibyte fields are little-endian. It advances only when the transmitter accepts a byte. The UART transmitter holds a start bit, eight LSB-first data bits, and one stop bit for the rounded integer clocks-per-bit value. At 100 MHz and 115200 baud this is 868 clocks per bit, an actual rate close to 115207 baud.

## PicoRV32 integration

The upstream core is compiled with RVFI exposed, but its native trace feature is disabled. `picorv32_rvfi_adapter` renames the observed instruction, source PC, next PC, and trap into the generic interface. Cause-valid is always false because this core port does not provide mcause. `simple_memory` supplies a one-cycle native-memory handshake and infers a small initialized FPGA memory.

The integrated test compares every RVFI instruction against the generated word at its retired PC. This is stronger than checking that the CPU merely reaches a trap: it proves the adapter is observing architectural retirement in program order.

## Physical top-level

`urbana_rvtrace_top` uses the 100 MHz oscillator directly, synchronizes and debounces button 0, holds reset during power-up, drives the USB-UART TX pin, and exposes heartbeat/activity/overflow/trap status. All logic uses one clock domain. No vendor primitive is required.

The demonstration build also feeds retired control-flow kinds into `trace_event_visualizer`. Its independent 16-entry queue captures fast CPU events and replays them at human-visible speed: branch `0001`, jump `0010`, call `0100`, return `1000`, and trap `1111`. Each pattern is shown for 300 ms followed by a 100 ms dark gap. This display path cannot backpressure or modify retirement or UART tracing; display-queue overflow is sticky and visibly reported as `1010`.

The demo's final illegal instruction intentionally asserts trap. Its observable live trace should match the end-to-end simulation output shown by `make test-e2e`.

## What each verification layer proves

- Classifier tests prove opcode and runtime-outcome semantics.
- Encoder tests prove suppression, SYNC, backpressure stability, reset, and visible loss recovery.
- Random FIFO tests prove ordering, wraparound, simultaneous operations, boundaries, and watermark.
- UART tests prove bit timing and LSB-first 8-N-1 framing.
- Core tests prove RVFI records against the program image and result.
- End-to-end tests independently sample the UART wire and feed its exact bytes to Python.
- Serial-framer tests prove partial-read and corruption recovery.
- Evaluation runs prove measured counts and compression for three workload styles.
- Vivado scripts, when run, establish device utilization, timing, DRC, and bitstream validity.
