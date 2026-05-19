"""Shared RVTrace-Lite version-1 packet definitions."""

from __future__ import annotations

from dataclasses import dataclass
from enum import IntEnum
import struct

MAGIC = b"\xA5\x5A"
PACKET_SIZE = 16


class PacketType(IntEnum):
    SYNC = 1
    BRANCH = 2
    JUMP = 3
    CALL = 4
    RETURN = 5
    TRAP = 6
    OVERFLOW = 7


@dataclass(frozen=True)
class Packet:
    packet_type: PacketType
    flags: int
    source_pc: int
    target_pc: int
    metadata: int

    @property
    def branch_taken(self) -> bool:
        return bool(self.flags & 1)

    @property
    def cause_valid(self) -> bool:
        return bool(self.flags & 2)


def decode_packet(raw: bytes) -> Packet:
    if len(raw) != PACKET_SIZE:
        raise ValueError(f"packet is {len(raw)} bytes; expected {PACKET_SIZE}")
    magic, type_value, flags, source, target, metadata = struct.unpack("<2sBBIII", raw)
    if magic != MAGIC:
        raise ValueError(f"bad magic {magic.hex()}")
    try:
        packet_type = PacketType(type_value)
    except ValueError as error:
        raise ValueError(f"unknown packet type {type_value}") from error
    if flags & ~0x03:
        raise ValueError(f"reserved flag bits set: 0x{flags:02x}")
    if packet_type != PacketType.BRANCH and flags & 1:
        raise ValueError("taken flag is legal only for BRANCH")
    if packet_type != PacketType.TRAP and flags & 2:
        raise ValueError("cause-valid flag is legal only for TRAP")
    return Packet(packet_type, flags, source, target, metadata)


def encode_packet(packet: Packet) -> bytes:
    return struct.pack("<2sBBIII", MAGIC, int(packet.packet_type), packet.flags,
                       packet.source_pc, packet.target_pc, packet.metadata)


def format_packet(packet: Packet) -> str:
    source = f"0x{packet.source_pc:08x}"
    target = f"0x{packet.target_pc:08x}"
    if packet.packet_type == PacketType.SYNC:
        return f"SYNC    PC={source}"
    if packet.packet_type == PacketType.BRANCH:
        outcome = "TAKEN" if packet.branch_taken else "NOT-TAKEN"
        return f"BRANCH  PC={source} TARGET={target} {outcome}"
    if packet.packet_type == PacketType.JUMP:
        return f"JUMP    PC={source} TARGET={target}"
    if packet.packet_type == PacketType.CALL:
        return f"CALL    PC={source} TARGET={target}"
    if packet.packet_type == PacketType.RETURN:
        return f"RETURN  PC={source} TARGET={target}"
    if packet.packet_type == PacketType.TRAP:
        cause = str(packet.metadata) if packet.cause_valid else "unavailable"
        return f"TRAP    PC={source} TARGET={target} CAUSE={cause}"
    return f"OVERFLOW PC={source} DROPPED={packet.metadata}"
