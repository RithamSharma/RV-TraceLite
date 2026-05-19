# RVTrace-Lite repository rules

- Trace architecturally retired instructions, never fetched instructions.
- Keep imported processor code and its license under `third_party/`; keep our adapters separate.
- Describe the prototype as E-Trace-inspired, never officially E-Trace compliant.
- Give every synthesizable RTL module a self-checking testbench.
- Give every milestone a documented, reproducible command.
- Never invent measurements; cite simulation, synthesis, implementation, hardware, or clearly labeled analytical results.
- Never guess FPGA pins, clock properties, or UART routing. Use the official Boolean Board master XDC.
- Prefer small, reviewable changes and explain architecture before major implementation.
- Preserve synthesizability in production RTL and keep test-only constructs in testbenches.
- Avoid vendor primitives until FPGA integration specifically requires them.
- Preserve ready/valid data stability under backpressure and make all event-loss behavior explicit.
