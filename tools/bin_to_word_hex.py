#!/usr/bin/env python3
"""Convert a little-endian flat binary into padded 32-bit readmemh words."""

from pathlib import Path
import argparse


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("binary", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--words", type=int, default=1024)
    args = parser.parse_args()
    data = args.binary.read_bytes()
    if len(data) > args.words * 4:
        raise SystemExit("binary is larger than requested memory")
    data += bytes((-len(data)) % 4)
    words = [int.from_bytes(data[offset:offset + 4], "little")
             for offset in range(0, len(data), 4)]
    words += [0] * (args.words - len(words))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text("".join(f"{word:08x}\n" for word in words), encoding="ascii")


if __name__ == "__main__":
    main()
