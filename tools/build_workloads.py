#!/usr/bin/env python3
"""Generate three deterministic RV32I evaluation workload images."""

from pathlib import Path
from build_demo_image import REG, b_type, i_type, j_type, s_type

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "software" / "build"


def encode(program):
    labels = {label: index * 4 for index, (label, *_rest) in enumerate(program) if label}
    words, listing = [], []
    for index, (_label, op, *args) in enumerate(program):
        pc = index * 4
        if op == "addi":
            rd, rs1, imm = args; word = i_type(imm, REG[rs1], 0, REG[rd])
        elif op == "sw":
            rs2, rs1, imm = args; word = s_type(imm, REG[rs2], REG[rs1])
        elif op == "blt":
            rs1, rs2, label = args; word = b_type(labels[label] - pc, REG[rs2], REG[rs1], 4)
        elif op == "jal":
            rd, label = args; word = j_type(labels[label] - pc, REG[rd])
        elif op == "jalr":
            rd, rs1, imm = args; word = i_type(imm, REG[rs1], 0, REG[rd], 0x67)
        elif op == "word":
            (word,) = args
        else:
            raise ValueError(op)
        words.append(word)
        listing.append(f"{pc:08x}: {word:08x}  {op} {' '.join(map(str, args))}")
    return words, listing


def write(name, program):
    words, listing = encode(program)
    words += [0] * (1024 - len(words))
    (OUT / f"{name}.hex").write_text("".join(f"{word:08x}\n" for word in words), encoding="ascii")
    (OUT / f"{name}.lst").write_text("\n".join(listing) + "\n", encoding="ascii")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    sequential = [("_start", "addi", "a0", "zero", 0)]
    sequential += [(None, "addi", "a0", "a0", 1) for _ in range(64)]
    sequential += [(None, "sw", "a0", "zero", 0x300), (None, "word", 0xffffffff)]

    branch_heavy = [
        ("_start", "addi", "a0", "zero", 0),
        (None, "addi", "t0", "zero", 20),
        ("loop", "addi", "a0", "a0", 1),
        (None, "blt", "a0", "t0", "loop"),
        (None, "sw", "a0", "zero", 0x300),
        (None, "word", 0xffffffff),
    ]

    call_heavy = [("_start", "addi", "a0", "zero", 0)]
    call_heavy += [(None, "jal", "ra", "function") for _ in range(12)]
    call_heavy += [
        (None, "jal", "zero", "done"),
        ("function", "addi", "a0", "a0", 1),
        (None, "jalr", "zero", "ra", 0),
        ("done", "sw", "a0", "zero", 0x300),
        (None, "word", 0xffffffff),
    ]

    write("sequential", sequential)
    write("branch_heavy", branch_heavy)
    write("call_heavy", call_heavy)


if __name__ == "__main__":
    main()
