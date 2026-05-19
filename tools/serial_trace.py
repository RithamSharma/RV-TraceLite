#!/usr/bin/env python3
"""Receive and decode a live RVTrace-Lite UART byte stream."""

from __future__ import annotations

import argparse
import sys
import time

from trace_format import MAGIC, PACKET_SIZE, decode_packet, format_packet


class StreamFramer:
    def __init__(self):
        self.buffer = bytearray()
        self.packet_count = 0
        self.trace_bytes = 0
        self.discarded_bytes = 0
        self.malformed_candidates = 0

    def feed(self, data: bytes):
        self.buffer.extend(data)
        packets = []
        while len(self.buffer) >= 2:
            marker = self.buffer.find(MAGIC)
            if marker < 0:
                keep = 1 if self.buffer[-1:] == MAGIC[:1] else 0
                self.discarded_bytes += len(self.buffer) - keep
                del self.buffer[:len(self.buffer) - keep]
                break
            if marker:
                self.discarded_bytes += marker
                del self.buffer[:marker]
            if len(self.buffer) < PACKET_SIZE:
                break
            candidate = bytes(self.buffer[:PACKET_SIZE])
            try:
                packet = decode_packet(candidate)
            except ValueError:
                self.malformed_candidates += 1
                self.discarded_bytes += 1
                del self.buffer[0]
                continue
            del self.buffer[:PACKET_SIZE]
            self.packet_count += 1
            self.trace_bytes += PACKET_SIZE
            packets.append(packet)
        return packets


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("port", help="serial device, for example /dev/ttyUSB1")
    parser.add_argument("--baud", type=int, default=115200)
    parser.add_argument("--stats-interval", type=float, default=5.0)
    args = parser.parse_args()
    try:
        import serial
    except ImportError:
        print("error: pyserial is required for live capture (Python module 'serial')", file=sys.stderr)
        return 2

    framer = StreamFramer()
    last_stats = time.monotonic()
    try:
        with serial.Serial(args.port, args.baud, timeout=0.25) as connection:
            print(f"listening on {args.port} at {args.baud} baud; Ctrl+C exits")
            while True:
                for packet in framer.feed(connection.read(256)):
                    print(format_packet(packet), flush=True)
                now = time.monotonic()
                if now - last_stats >= args.stats_interval:
                    print(f"[stats packets={framer.packet_count} bytes={framer.trace_bytes} "
                          f"discarded={framer.discarded_bytes} malformed={framer.malformed_candidates}]",
                          file=sys.stderr)
                    last_stats = now
    except KeyboardInterrupt:
        print(f"\npackets={framer.packet_count} trace_bytes={framer.trace_bytes} "
              f"discarded={framer.discarded_bytes} malformed={framer.malformed_candidates}")
        return 0
    except serial.SerialException as error:
        print(f"serial error: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
