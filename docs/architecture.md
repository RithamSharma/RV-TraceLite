# Architecture and execution plan

## 1. Purpose and boundary

RVTrace-Lite will demonstrate retirement-based control-flow tracing around a small RV32I soft processor. The original contribution is the processor-independent classifier, packet encoder, buffering and overflow behavior, UART transport, decoder, verification environment, and quantitative evaluation. PicoRV32 is a separately licensed device under test, not part of the claimed original RTL.

The first version is deliberately limited to one hart, RV32I 32-bit instructions, machine-mode bare metal, aligned accesses, one main clock domain, and no caches or MMU. It will recognize conditional branches, JAL, JALR, ABI-conventional calls and returns, and traps only to the extent that the selected core exposes dependable information. It will not support compressed instructions, speculation, an operating system, or claim E-Trace compliance.

This scope is appropriate for an undergraduate project because each block has a small, testable contract while the completed path still spans ISA semantics, microarchitecture, streaming RTL, verification, FPGA implementation, serial communication, and experimental evaluation. Reusing a published CPU prevents processor construction from overwhelming the actual research question. Writing the trace path ourselves preserves a clear original engineering contribution.

## 2. System data flow

```text
bare-metal program -> PicoRV32 + memory -> RVFI-style adapter
    -> retirement-event classifier -> packet encoder -> trace FIFO
    -> byte serializer -> UART TX -> Python framer/decoder -> live display
```

The adapter presents a generic observation record:

- `retire_valid`: one retired instruction is present.
- `retire_pc`: address of that instruction.
- `retire_instruction`: its 32-bit encoding.
- `retire_next_pc`: architectural PC after it retires.
- `retire_trap`: the retirement is associated with a trap when reliably available.
- `retire_cause_valid` and `retire_cause`: optional, because PicoRV32 RVFI does not currently expose a cause value.

The classifier is initially combinational and reports the instruction class and runtime facts, including whether a branch was taken. For RV32I, ordinary sequential execution has `next_pc == pc + 4`; a conditional branch is taken when its retired next PC differs from `pc + 4`. Instruction class and branch outcome remain separate.

The encoder is a stateful ready/valid producer. It emits an initial SYNC, selected control-flow events, periodic SYNCs, and recovery information; it suppresses normal sequential retirements. It must keep packet data unchanged while `valid` is high and `ready` is low.

The FIFO absorbs downstream UART latency and measures occupancy/high-watermark. PicoRV32's RVFI observation interface has no `ready`, so the design must not claim that retirement itself accepts backpressure. Milestone 3 will choose and test a concrete overflow policy. The planned safe baseline is loss detection with a sticky overflow condition, followed by an OVERFLOW indication and fresh SYNC as soon as output capacity returns. Whether controlled memory-response throttling can prevent most overflows will be evaluated separately and cannot replace explicit loss handling without proof.

## 3. Conceptual packet format

The prototype begins with one fixed number of bytes per packet. Exact byte count and bit positions are intentionally deferred to Milestone 2, after classifier behavior is tested.

Each packet will conceptually contain:

- a recognizable framing/version field so a byte-stream decoder can reject implausible alignment;
- a packet type: SYNC, BRANCH, JUMP, CALL, RETURN, TRAP, or OVERFLOW;
- flags such as branch taken and cause-valid;
- source PC;
- target/next PC, or a type-specific payload such as trap cause;
- optionally a small integrity or sequence field if the fixed-width budget and resynchronization tests justify it.

SYNC carries an absolute PC and is generated after reset, periodically, and after known loss. BRANCH records both the branch address and architectural next PC so taken and not-taken outcomes are explicit. CALL and RETURN are helpful annotations based on documented ABI conventions (`JAL` writing `x1`, and canonical `JALR x0, 0(x1)`); they are not universal semantic proof of a function call or return.

## 4. Clocking and flow-control assumptions

- Original RTL uses SystemVerilog and one primary FPGA clock initially.
- Reset behavior is synchronous within core logic; asynchronous board inputs will be synchronized at the top level.
- Classifier inputs represent an already retired instruction, never fetch or speculative state.
- At most one retirement observation arrives per cycle.
- Encoder-to-FIFO and FIFO-to-serializer boundaries use ready/valid semantics.
- UART is orders of magnitude slower than the CPU in adverse workloads, so finite buffering cannot guarantee lossless continuous trace without throttling, filtering, compression, or an explicit overflow policy.
- Board clock frequency, reset polarity, UART pins, LEDs, and button pins remain unknown until checked against the official Boolean Board master XDC.

## 5. Repository structure

Directories are created only when they gain real content.

```text
rvtrace-lite/
|-- AGENTS.md
|-- README.md
|-- Makefile
|-- docs/
|   |-- architecture.md
|   `-- verification-plan.md
|-- rtl/{trace,fifo,uart,adapters,top}/       # introduced by relevant milestones
|-- tb/{unit,integration}/                    # introduced with tested RTL
|-- third_party/picorv32/                     # pinned source + license at M5
|-- software/{tests,startup,linker}/           # introduced at M6
|-- tools/                                    # decoder/serial/analysis programs
|-- constraints/                              # only after official XDC is supplied
|-- scripts/check_environment.sh
`-- results/                                  # measured outputs, never invented data
```

## 6. Milestones and acceptance criteria

### M0 - planning and environment

Pass when the repository is initialized, environment inventory is reproducible, architecture/verification plans exist, risks and schedule are explicit, and no RTL or guessed constraint exists.

### M1 - standalone classifier

Pass when a processor-independent module correctly decodes relevant RV32I BRANCH/JAL/JALR encodings; separates class from branch outcome; recognizes documented call/return conventions; gives trap priority under an explicit contract; and a self-checking test covers taken/not-taken, direct/indirect jumps, calls, returns, sequential and malformed/irrelevant inputs.

### M2 - packet encoder

Pass when the byte/field specification is frozen; initial and periodic SYNC work; sequential events are suppressed; all supported events are encoded; consecutive events and reset are correct; and self-checking backpressure tests prove valid/data stability.

### M3 - trace FIFO

Pass when a parameterized synchronous FIFO passes directed and randomized tests for boundaries, wraparound, simultaneous push/pop, occupancy, high-watermark, and protected under/overflow; the non-stallable-retirement overflow policy is documented and tested end to end.

### M4 - file-based host decoder

Pass when Python decodes every packet type from hexadecimal files, rejects malformed types/lengths, reports statistics, passes unit tests, and correctly consumes the exact packet bytes produced by RTL simulation.

### M5 - PicoRV32 integration

Pass when a pinned upstream revision and license are stored separately; an original thin adapter exposes retirement observations; a small RV32I image runs; retired PCs/instructions match its listing; and compressed trace agrees with an uncompressed retirement reference. Any core modification must be minimal and documented.

### M6 - bare-metal software flow

Pass when documented commands reproducibly build ELF, listing, and memory image from understandable startup/linker/test sources containing loops, calls, returns, and both branch outcomes. Trap testing is conditional on reliable core support.

### M7 - UART transport

Pass when parameterized 8-N-1 TX and packet serializer pass self-checking timing/byte-order tests and an end-to-end simulation converts retirement events to UART bytes that the Python decoder accepts.

### M8 - Boolean Board integration

Pass only after the official master XDC is obtained and reviewed, then synthesis, implementation, timing, and bitstream generation succeed for XC7S50; resource/timing numbers and important warnings are captured honestly. This milestone is not physically complete until programming and basic UART electrical behavior are checked on the board.

### M9 - live serial decoder

Pass when a configurable port/baud CLI receives partial reads, frames fixed packets, recovers at a SYNC/framing marker after corruption, prints live events/statistics, handles Ctrl+C, and is demonstrated with a saved physical FPGA capture.

### M10 - evaluation

Pass when three specified workload styles run through automated experiments; CSVs and plots report instruction/control-flow counts, bytes, ratios, packet rate, FIFO high-watermark, loss/stalls, resources, and timing with every number traceable to a test or tool report. With/without-trace builds use comparable settings.

### M11 - one optional research extension

Pass only after basic completion and approval of one question, hypothesis, method, and success metric. The extension then needs baseline comparison and tests; it must not destabilize the working baseline.

## 7. Ten-week schedule

This assumes roughly 8-12 focused hours per week and timely access to required tools and the board.

| Week | Work and learning focus | Review gate |
|---|---|---|
| 1 | M0; M1 design, RV32I encodings, retirement vs fetch | Classifier tests pass |
| 2 | Finish M1; M2 packet/framing decisions and encoder | Backpressure tests pass |
| 3 | M3 FIFO plus randomized verification; begin M4 | FIFO policy/tests approved |
| 4 | Finish M4; import/pin PicoRV32 and build M5 adapter | RTL bytes decode correctly |
| 5 | Finish M5; M6 startup, linker, assembly/C flow | Retire log matches listing |
| 6 | Finish M6; M7 UART and end-to-end serial simulation | Simulated UART decodes |
| 7 | Obtain official XDC; M8 top-level, synthesis, implementation, timing | Valid bitstream/report review |
| 8 | Hardware bring-up; M9 robust live receiver and capture | Physical live trace captured |
| 9 | M10 three workloads, baseline/trace builds, CSVs and plots | Reproducible measured results |
| 10 | Documentation, reproducibility audit, presentation; scope one M11 extension if time remains | Basic-project completion audit |

The schedule has little slack if Vivado, a RISC-V compiler, the board cable, or official constraints arrive late. An optional extension is the first item to defer; the verified physical baseline is not.

## 8. Technical risk register

| Risk | Consequence | Planned mitigation/evidence |
|---|---|---|
| PicoRV32 RVFI is guarded by `RISCV_FORMAL` and has no retirement `ready` | Integration or synthesis surprises; trace producer cannot stop retirement | Pin a revision at M5; compile a minimal RVFI-enabled synthesis experiment; use a thin adapter; test loss policy |
| RVFI exposes trap but not trap cause | Requested cause may be unavailable | Carry cause-valid in generic interface; emit cause only when proven; document unsupported cause rather than infer it |
| UART bandwidth is far below worst-case event rate | FIFO overflow and incomplete paths | Measure rates; explicit OVERFLOW + SYNC recovery; size FIFO from evidence; use finite demos; evaluate safe throttling only if proven |
| Ambiguous call/return semantics | Misleading annotations | Decode exact instruction fields and label ABI-based heuristic in format/decoder docs |
| Periodic SYNC interaction with a busy output | Duplication, reordering, or starvation | Single registered output contract, assertions, consecutive-event/backpressure reference-model tests |
| Fixed framing marker can occur in payload | False resynchronization after corruption | Validate type/version and packet structure; assess checksum/sequence or byte stuffing before finalizing M2/M9 framing |
| Icarus SystemVerilog/assertion support differs from Vivado/Verilator | Tests pass in one tool and fail elsewhere | Use a conservative synthesizable subset; make self-checking procedural tests primary; add Verilator lint when available |
| Core memory/RVFI timing misunderstood | Fetch or execution events mistaken for retirement | Compare RVFI order/PC/instruction against a known program listing and uncompressed retire log |
| FPGA pins/clock guessed | Hardware damage or nonfunctional bitstream | No XDC/top assumptions until official board master XDC is supplied and reviewed |
| Toolchain/reproducibility drift | Builds cannot be repeated | Record exact versions, pin third-party revision, keep one documented command per milestone |
| Resource/timing comparison is unfair | Invalid research conclusions | Identical Vivado settings and constraints for paired builds; retain reports and scripts |

## 9. Tool plan

Minimum for M1-M3 is a SystemVerilog simulator, Make, Git, and Python. Icarus Verilog is sufficient to begin. Verilator is strongly recommended for independent lint and faster randomized tests but is not a prerequisite for M1. GTKWave is optional because tests must be self-checking.

M5-M6 require a bare-metal RISC-V GCC/binutils toolchain. A `riscv64-unknown-elf-*` toolchain is acceptable when invoked for `-march=rv32i -mabi=ilp32`; the filename need not say rv32. M8 requires Vivado with Spartan-7/XC7S50 device support and working board cable drivers. M9 requires Python's pyserial package. Python's built-in `unittest` can be used, so pytest is convenient rather than mandatory. Plotting for M10 can use the installed matplotlib/pandas packages.

No package installation is part of M0.

## 10. Why PicoRV32 is the sensible, honest choice

PicoRV32 is compact, mature, Verilog-based, permissively licensed, and exposes RVFI-style retirement information in its upstream source. That makes it a practical XC7S50 device under test and lets the project focus on trace architecture instead of presenting someone else's CPU as original work. Academic ownership stays clear: cite and preserve the core and license, pin its upstream revision, make no originality claim for it, and evaluate the trace system as our separate RTL and software contribution.

The choice remains conditional on an M5 synthesis and retirement-interface proof. If its guarded RVFI ports cannot be cleanly enabled in the FPGA build, the project will first document the exact failure and seek approval for either a minimal, reviewable exposure patch or a different core; it will not silently switch processors.
