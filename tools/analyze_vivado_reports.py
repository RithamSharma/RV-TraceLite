#!/usr/bin/env python3
"""Extract paired utilization and timing values from Vivado text reports."""

from __future__ import annotations

import csv
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]


def utilization(path: Path):
    text = path.read_text(encoding="utf-8", errors="replace")
    values = {}
    patterns = {
        "slice_luts": r"\|\s*Slice LUTs\*?\s*\|\s*([0-9,]+)",
        "slice_registers": r"\|\s*Slice Registers\s*\|\s*([0-9,]+)",
        "block_ram_tiles": r"\|\s*Block RAM Tile\s*\|\s*([0-9.,]+)",
    }
    for key, pattern in patterns.items():
        match = re.search(pattern, text)
        if not match:
            raise ValueError(f"cannot find {key} in {path}")
        values[key] = float(match.group(1).replace(",", ""))
    return values


def worst_slack(path: Path):
    text = path.read_text(encoding="utf-8", errors="replace")
    match = re.search(r"WNS\(ns\).*?\n[-\s]+\n\s*(-?[0-9.]+)", text, re.DOTALL)
    if not match:
        match = re.search(r"Slack\s*\(MET\)\s*:\s*(-?[0-9.]+)ns", text)
    if not match:
        raise ValueError(f"cannot find WNS in {path}")
    return float(match.group(1))


def main():
    base_dir = ROOT / "build" / "vivado_baseline"
    trace_dir = ROOT / "build" / "vivado"
    base = utilization(base_dir / "post_route_utilization.rpt")
    trace = utilization(trace_dir / "post_route_utilization.rpt")
    row = {
        "metric": "post_route",
        "constraint_clock_mhz": 100.0,
        **{f"baseline_{key}": value for key, value in base.items()},
        **{f"trace_{key}": value for key, value in trace.items()},
        **{f"overhead_{key}": trace[key] - base[key] for key in base},
        **{
            f"overhead_{key}_percent":
            round(100.0 * (trace[key] - base[key]) / base[key], 6)
            for key in base
        },
        "baseline_wns_ns": worst_slack(base_dir / "post_route_timing.rpt"),
        "trace_wns_ns": worst_slack(trace_dir / "post_route_timing.rpt"),
    }
    output = ROOT / "results" / "vivado_comparison.csv"
    with output.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=row.keys(), lineterminator="\n")
        writer.writeheader()
        writer.writerow(row)
    print(output)


if __name__ == "__main__":
    main()
