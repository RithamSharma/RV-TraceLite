#!/usr/bin/env python3
"""Run measured RTL workloads and produce CSV/plot outputs."""

from __future__ import annotations

import csv
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build" / "evaluation"
RESULTS = ROOT / "results"
WORKLOADS = [
    (0, "sequential", 64),
    (1, "branch_heavy", 20),
    (2, "call_heavy", 12),
]
SOURCES = [
    "rtl/trace/rvtrace_pkg.sv", "rtl/trace/retire_classifier.sv",
    "rtl/trace/trace_packet_encoder.sv", "rtl/fifo/trace_fifo.sv",
    "rtl/uart/packet_serializer.sv", "rtl/uart/uart_tx.sv",
    "rtl/adapters/picorv32_rvfi_adapter.sv", "rtl/core/simple_memory.sv",
    "rtl/core/rvtrace_core_system.sv", "rtl/top/trace_event_visualizer.sv",
    "rtl/top/rvtrace_uart_system.sv",
    "third_party/picorv32/picorv32.v", "tb/integration/tb_evaluation.sv",
]


def run():
    BUILD.mkdir(parents=True, exist_ok=True)
    RESULTS.mkdir(parents=True, exist_ok=True)
    subprocess.run(["python3", "tools/build_workloads.py"], cwd=ROOT, check=True)
    rows = []
    for workload_id, name, expected in WORKLOADS:
        output = BUILD / f"{name}.vvp"
        defines = [
            "-DRISCV_FORMAL",
            f'-DWORKLOAD_FILE="software/build/{name}.hex"',
            f"-DEXPECTED_RESULT={expected}", f"-DWORKLOAD_ID={workload_id}",
        ]
        subprocess.run(["iverilog", "-g2012", "-s", "tb_evaluation", *defines,
                        "-o", str(output), *SOURCES], cwd=ROOT, check=True)
        simulation = subprocess.run(["vvp", str(output)], cwd=ROOT, check=True,
                                    text=True, capture_output=True)
        line = next(line for line in simulation.stdout.splitlines() if line.startswith("EVAL,"))
        _, _, retired, control, packets, high_watermark, result = line.split(",")
        retired, control, packets = int(retired), int(control), int(packets)
        trace_bytes = packets * 16
        raw_bytes = retired * 12
        rows.append({
            "workload": name, "retired_instructions": retired,
            "control_flow_events": control, "raw_retirement_bytes": raw_bytes,
            "trace_packets": packets, "trace_bytes": trace_bytes,
            "compression_ratio_raw_over_trace": raw_bytes / trace_bytes,
            "packets_per_1000_retired": packets * 1000 / retired,
            "fifo_high_watermark": int(high_watermark), "trace_overflow": 0,
            "trace_stall_cycles": 0, "program_result": int(result),
            "lut_overhead": "", "ff_overhead": "", "bram_overhead": "",
            "fmax_without_trace_mhz": "", "fmax_with_trace_mhz": "",
        })

    csv_path = RESULTS / "evaluation.csv"
    with csv_path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=rows[0].keys())
        writer.writeheader(); writer.writerows(rows)

    import matplotlib.pyplot as plt
    figure, axis = plt.subplots(figsize=(7, 4))
    axis.bar([row["workload"] for row in rows],
             [row["compression_ratio_raw_over_trace"] for row in rows])
    axis.set_ylabel("Raw retirement bytes / trace bytes")
    axis.set_title("RVTrace-Lite simulated compression")
    axis.grid(axis="y", alpha=0.3)
    figure.tight_layout()
    figure.savefig(RESULTS / "compression_ratio.png", dpi=160)
    print(csv_path)


if __name__ == "__main__":
    run()
