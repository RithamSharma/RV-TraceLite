#!/usr/bin/env python3
"""Build the trace demo with a tiny deterministic RV32I encoder.

This is a local fallback for simulation when a RISC-V GNU toolchain is absent;
it deliberately supports only the instructions used by trace_demo.S.
"""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "software" / "build"

REG = {"zero": 0, "ra": 1, "sp": 2, "t0": 5, "s0": 8, "a0": 10, "a1": 11}


def i_type(imm, rs1, funct3, rd, opcode=0x13):
    return ((imm & 0xFFF) << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode


def s_type(imm, rs2, rs1, funct3=2):
    return (((imm >> 5) & 0x7F) << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | ((imm & 0x1F) << 7) | 0x23


def b_type(offset, rs2, rs1, funct3):
    imm = offset & 0x1FFF
    return (((imm >> 12) & 1) << 31) | (((imm >> 5) & 0x3F) << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (((imm >> 1) & 0xF) << 8) | (((imm >> 11) & 1) << 7) | 0x63


def j_type(offset, rd):
    imm = offset & 0x1FFFFF
    return (((imm >> 20) & 1) << 31) | (((imm >> 1) & 0x3FF) << 21) | (((imm >> 11) & 1) << 20) | (((imm >> 12) & 0xFF) << 12) | (rd << 7) | 0x6F


PROGRAM = [
    ("_start", "addi", "sp", "zero", 1024),
    (None, "addi", "a0", "zero", 0),
    (None, "addi", "t0", "zero", 3),
    ("loop", "addi", "a0", "a0", 1),
    (None, "blt", "a0", "t0", "loop"),
    (None, "jal", "ra", "function"),
    (None, "addi", "a1", "zero", 7),
    (None, "jal", "zero", "done"),
    ("function", "addi", "sp", "sp", -4),
    (None, "sw", "ra", "sp", 0),
    (None, "addi", "a0", "a0", 5),
    (None, "jal", "ra", "nested"),
    (None, "lw", "ra", "sp", 0),
    (None, "addi", "sp", "sp", 4),
    (None, "addi", "a0", "a0", -1),
    (None, "jalr", "zero", "ra", 0),
    ("nested", "addi", "a0", "a0", 2),
    (None, "jalr", "zero", "ra", 0),
    ("done", "sw", "a0", "zero", 0x300),
    (None, "word", 0xFFFFFFFF),
]


def build():
    labels = {label: index * 4 for index, (label, *_rest) in enumerate(PROGRAM) if label}
    words = []
    listing = []
    for index, (_label, op, *args) in enumerate(PROGRAM):
        pc = index * 4
        if op == "addi":
            rd, rs1, imm = args
            word = i_type(imm, REG[rs1], 0, REG[rd])
        elif op == "lw":
            rd, rs1, imm = args
            word = i_type(imm, REG[rs1], 2, REG[rd], 0x03)
        elif op == "jalr":
            rd, rs1, imm = args
            word = i_type(imm, REG[rs1], 0, REG[rd], 0x67)
        elif op == "sw":
            rs2, rs1, imm = args
            word = s_type(imm, REG[rs2], REG[rs1])
        elif op == "blt":
            rs1, rs2, label = args
            word = b_type(labels[label] - pc, REG[rs2], REG[rs1], 4)
        elif op == "jal":
            rd, label = args
            word = j_type(labels[label] - pc, REG[rd])
        elif op == "word":
            (word,) = args
        else:
            raise ValueError(op)
        words.append(word)
        listing.append(f"{pc:08x}: {word:08x}  {op} {' '.join(map(str, args))}")
    OUT.mkdir(parents=True, exist_ok=True)
    padded_words = words + [0] * (1024 - len(words))
    (OUT / "trace_demo.hex").write_text("".join(f"{word:08x}\n" for word in padded_words), encoding="ascii")
    (OUT / "trace_demo.lst").write_text("\n".join(listing) + "\n", encoding="ascii")


if __name__ == "__main__":
    build()
