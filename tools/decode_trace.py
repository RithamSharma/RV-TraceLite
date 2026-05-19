#!/usr/bin/env python3
"""Decode one hexadecimal RVTrace-Lite packet per input line."""

from __future__ import annotations

import argparse
from pathlib import Path
import sys

from trace_format import PACKET_SIZE, decode_packet, format_packet


def read_hex_packets(path: Path):
    for line_number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        text = "".join(line.split())
        if not text or text.startswith("#"):
            continue
        try:
            raw = bytes.fromhex(text)
        except ValueError as error:
            raise ValueError(f"line {line_number}: invalid hexadecimal") from error
        if len(raw) != PACKET_SIZE:
            raise ValueError(
                f"line {line_number}: {len(raw)} bytes; expected {PACKET_SIZE}"
            )
        yield decode_packet(raw)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("input", type=Path, help="file with one 16-byte hex packet per line")
    args = parser.parse_args()
    try:
        packets = list(read_hex_packets(args.input))
    except (OSError, ValueError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 2
    for packet in packets:
        print(format_packet(packet))
    print(f"packets={len(packets)} trace_bytes={len(packets) * PACKET_SIZE}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
