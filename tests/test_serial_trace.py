import sys
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from serial_trace import StreamFramer
from trace_format import Packet, PacketType, encode_packet


class StreamFramerTests(unittest.TestCase):
    def packet(self, packet_type=PacketType.SYNC, source=0x100):
        return encode_packet(Packet(packet_type, 0, source, source, 0))

    def test_partial_reads_and_multiple_packets(self):
        framer = StreamFramer()
        raw = self.packet() + self.packet(PacketType.CALL, 0x120)
        self.assertEqual(framer.feed(raw[:7]), [])
        packets = framer.feed(raw[7:])
        self.assertEqual([packet.packet_type for packet in packets],
                         [PacketType.SYNC, PacketType.CALL])

    def test_recovers_after_noise_and_corrupt_candidate(self):
        framer = StreamFramer()
        bad = bytearray(self.packet())
        bad[2] = 0xff
        packets = framer.feed(b"noise" + bytes(bad) + b"junk" + self.packet(source=0x200))
        self.assertEqual(len(packets), 1)
        self.assertEqual(packets[0].source_pc, 0x200)
        self.assertGreater(framer.discarded_bytes, 0)
        self.assertEqual(framer.malformed_candidates, 1)

    def test_split_magic(self):
        framer = StreamFramer()
        raw = self.packet()
        framer.feed(b"bad" + raw[:1])
        packets = framer.feed(raw[1:])
        self.assertEqual(len(packets), 1)


if __name__ == "__main__":
    unittest.main()
