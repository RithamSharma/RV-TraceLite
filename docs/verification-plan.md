# Verification plan

## Strategy

Every RTL milestone uses an executable, self-checking testbench with explicit pass/fail output. Waveforms are diagnostic evidence, not the correctness criterion. Directed tests establish ISA and boundary semantics; randomized tests explore handshake sequences, FIFO wraparound, resets, and event ordering. Integration tests pass exact bytes between RTL simulation and Python rather than recreating them manually.

A small reference model will transform retirement records into expected classifications and, later, packets. Scoreboards compare accepted input events with accepted outputs. Assertions or equivalent procedural checks cover:

- output packet stability while `valid && !ready`;
- no FIFO write when full and no read when empty;
- legal packet types and reset state;
- packet ordering and no duplicate event;
- no loss except within the explicitly activated overflow policy;
- initial, periodic, and post-overflow synchronization;
- occupancy and high-watermark bounds.

## Evidence ladder

1. Compile and lint original RTL.
2. Run directed unit tests.
3. Run deterministic-seed randomized tests and retain failing seeds.
4. Run integration scoreboards against an independent model.
5. Decode exact RTL-produced bytes with Python.
6. Decode reconstructed UART waveforms/bytes.
7. Compare integrated-core RVFI records to an ELF listing.
8. Run Vivado synthesis, implementation, timing, and paired baseline builds.
9. Capture and archive a physical UART stream.

## Reproducibility rules

- Each milestone adds one top-level Make target or documented command.
- Test commands return nonzero on failure.
- Tool and third-party versions are recorded.
- Random tests print their seed.
- Generated reports and measurements identify their source command and configuration.
- Hardware claims require a saved report or capture; analytical estimates are labeled as estimates.

## Milestone 0 evidence

Run:

```sh
make env
```

The command inventories required and optional executables and Python modules without installing or modifying them. Documentation review and a clean Git status are the remaining M0 checks.

## Implemented regression

Run the complete verified path with:

```sh
make test
make evaluate
```

The regression includes directed classifier and encoder tests, randomized FIFO testing, UART timing, reset conditioning, Python decoding/framing/report parsing, PicoRV32 retirement-to-image comparison, exact UART-wire decoding, and elaboration of traced and baseline Urbana top levels.

Known Icarus messages are retained rather than hidden: Icarus reports that constant part-select sensitivity in `always_comb` is conservatively expanded to all instruction bits, and it warns that upstream PicoRV32 register-file combinational reads are sensitive to every array word. Neither message indicates a failed check. Vivado warnings must be reviewed independently because Vivado was not available here.
