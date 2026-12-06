"""Reference codec and independent instruction-image decoder for RVTrace v2."""
import binascii
from dataclasses import dataclass
from pathlib import Path

MASK = (1 << 32) - 1
FLAG, ESC = 0x7e, 0x7d


def sext(value, bits):
    return (value ^ (1 << (bits - 1))) - (1 << (bits - 1))


def branch_delta(w):
    return sext(((w >> 31) << 12) | (((w >> 7) & 1) << 11)
                | (((w >> 25) & 63) << 5) | (((w >> 8) & 15) << 1), 13)


def jump_delta(w):
    return sext(((w >> 31) << 20) | (((w >> 12) & 255) << 12)
                | (((w >> 20) & 1) << 11) | (((w >> 21) & 1023) << 1), 21)


def load_image(path):
    return {i*4: int(w, 16) for i, w in enumerate(Path(path).read_text().split())}


def frame(kind, ordinal, pc, count, outcomes, delta=0):
    body = bytes([kind]) + ordinal.to_bytes(4, 'little') + pc.to_bytes(4, 'little')
    body += bytes([count, len(outcomes)])
    bitmap = sum(int(bit) << i for i, bit in enumerate(outcomes))
    body += bitmap.to_bytes((len(outcomes)+7)//8, 'little')
    if 1 <= kind <= 6:
        width = (1, 2, 4)[(kind-1)%3]
        body += (delta & ((1 << (8*width))-1)).to_bytes(width, 'little')
    body += binascii.crc_hqx(body, 0xffff).to_bytes(2, 'little')
    return bytes([FLAG]) + b''.join(bytes([ESC, b^0x20]) if b in (FLAG, ESC)
                                   else bytes([b]) for b in body) + bytes([FLAG])


def encode_model(retirements):
    """Golden wire model; input tuples (pc, instruction, next_pc, trap)."""
    out = bytearray()
    start, n, outcomes, last_next = 0, 0, [], 0
    for ordinal, (pc, insn, next_pc, trap) in enumerate(retirements):
        if not n:
            start = pc
        n += 1
        last_next = next_pc
        op = insn & 127
        allowed = [(pc+4)&MASK]
        if op == 0x63:
            allowed.append((pc+branch_delta(insn))&MASK)
        elif op == 0x6f:
            allowed = [(pc+jump_delta(insn))&MASK]
        override = trap or op == 0x67 or next_pc not in allowed
        kind = 0
        delta = sext((next_pc-pc)&MASK, 32)
        if override:
            kind = 1 if -128 <= delta <= 127 else 2 if -32768 <= delta <= 32767 else 3
            if trap or op != 0x67:
                kind += 3
        elif op == 0x63:
            outcomes.append(next_pc != allowed[0])
        if override or n == 64:
            out += frame(kind, ordinal+1-n, start, n, outcomes, delta)
            n, outcomes = 0, []
    total = len(retirements)
    if n:
        out += frame(0, total-n, start, n, outcomes)
    out += frame(7, total, last_next, 0, [])
    return bytes(out)


@dataclass
class Decoded:
    records: list
    gaps: list
    errors: list
    ended: bool
    frames: int


def decode(stream, image):
    """Strict per-frame validation; recover at next absolute PC/ordinal.
    Records are (ordinal, pc, next_pc); incomplete traces are NOT lossless.
    """
    records, gaps, errors = [], [], []
    expected, previous_next, ended, frames = 0, None, False, 0
    if not stream or stream[0] != FLAG or stream[-1] != FLAG:
        errors.append("unframed or truncated stream")
    for raw in stream.split(bytes([FLAG]))[1:-1]:
        if not raw:
            continue
        if ended:
            errors.append("data after END")
            continue
        try:
            body = bytearray()
            i = 0
            while i < len(raw):
                b = raw[i]
                i += 1
                if b == ESC:
                    if i == len(raw) or raw[i] not in (FLAG^0x20, ESC^0x20):
                        raise ValueError("invalid escape")
                    b = raw[i]^0x20
                    i += 1
                body.append(b)
            if not 13 <= len(body) <= 25 or binascii.crc_hqx(body[:-2], 0xffff) != int.from_bytes(body[-2:], 'little'):
                raise ValueError("length/CRC")
            body = body[:-2]
            kind, ordinal, pc, n, b = body[0], int.from_bytes(body[1:5], 'little'), int.from_bytes(body[5:9], 'little'), body[9], body[10]
            if kind > 7 or n > 64 or b > n or (kind == 7) != (n == 0):
                raise ValueError("invalid header")
            width = (1, 2, 4)[(kind-1)%3] if 1 <= kind <= 6 else 0
            bmbytes = (b+7)//8
            if len(body) != 11+bmbytes+width:
                raise ValueError("payload length")
            bitmap = int.from_bytes(body[11:11+bmbytes], 'little')
            if bitmap >> b:
                raise ValueError("bitmap padding")
            delta = int.from_bytes(body[11+bmbytes:], 'little', signed=True)
            if ordinal < expected:
                raise ValueError("overlap/reordered frame")
            if ordinal == expected and previous_next is not None and pc != previous_next:
                raise ValueError("PC discontinuity")
            local, used = [], 0
            for j in range(n):
                insn = image[pc]
                op = insn & 127
                if j == n-1 and width:
                    if kind <= 3 and op != 0x67:
                        raise ValueError("indirect target at non-JALR")
                    npc = (pc+delta)&MASK
                elif op == 0x63:
                    if used == b:
                        raise ValueError("missing branch outcome")
                    npc = (pc+(branch_delta(insn) if bitmap & (1<<used) else 4))&MASK
                    used += 1
                elif op == 0x6f:
                    npc = (pc+jump_delta(insn))&MASK
                elif op == 0x67:
                    raise ValueError("missing indirect target")
                else:
                    npc = (pc+4)&MASK
                local.append((ordinal+j, pc, npc))
                pc = npc
            if used != b:
                raise ValueError("unused branch outcomes")
            if ordinal > expected:
                gaps.append((expected, ordinal))
            records.extend(local)
            expected, previous_next = ordinal+n, pc
            frames += 1
            ended = kind == 7
        except (ValueError, KeyError) as exc:
            errors.append(str(exc))
    if not ended:
        errors.append("missing END")
    return Decoded(records, gaps, errors, ended, frames)


def require_lossless(decoded, retirements):
    expected = [(i,p,n) for i,(p,_,n,_) in enumerate(retirements)]
    if decoded.errors or decoded.gaps or not decoded.ended or decoded.records != expected:
        raise AssertionError(f"trace mismatch: {decoded.errors}, gaps={decoded.gaps}, "
                             f"decoded={len(decoded.records)}, expected={len(expected)}")
