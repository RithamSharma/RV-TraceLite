import sys
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from decode_trace import read_hex_packets
from trace_format import Packet, PacketType, decode_packet, encode_packet, format_packet


class TraceFormatTests(unittest.TestCase):
    def test_round_trip_all_types(self):
        for packet_type in PacketType:
            flags = 1 if packet_type == PacketType.BRANCH else 0
            packet = Packet(packet_type, flags, 0x100, 0x120, 7)
            self.assertEqual(decode_packet(encode_packet(packet)), packet)

    def test_human_readable_branch(self):
        packet = Packet(PacketType.BRANCH, 1, 0x118, 0x130, 0)
        self.assertEqual(format_packet(packet),
                         "BRANCH  PC=0x00000118 TARGET=0x00000130 TAKEN")

    def test_rejects_bad_length_magic_type_and_flags(self):
        valid = bytearray(encode_packet(Packet(PacketType.SYNC, 0, 0, 0, 0)))
        with self.assertRaises(ValueError): decode_packet(valid[:-1])
        valid[0] = 0
        with self.assertRaisesRegex(ValueError, "magic"): decode_packet(valid)
        valid = bytearray(encode_packet(Packet(PacketType.SYNC, 0, 0, 0, 0)))
        valid[2] = 0xff
        with self.assertRaisesRegex(ValueError, "type"): decode_packet(valid)
        valid[2] = PacketType.SYNC
        valid[3] = 0x80
        with self.assertRaisesRegex(ValueError, "flag"): decode_packet(valid)

    def test_hex_file_errors_include_line(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "bad.hex"
            path.write_text("zz\n", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "line 1"):
                list(read_hex_packets(path))


if __name__ == "__main__":
    unittest.main()
