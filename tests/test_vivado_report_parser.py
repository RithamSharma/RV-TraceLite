import sys
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from analyze_vivado_reports import utilization, worst_slack


class VivadoReportParserTests(unittest.TestCase):
    def test_extracts_utilization(self):
        text = """
| Slice LUTs*       | 1,234 | 32,600 | 3.79 |
| Slice Registers   | 567   | 65,200 | 0.87 |
| Block RAM Tile    | 4.5   | 75     | 6.00 |
"""
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "util.rpt"
            path.write_text(text)
            self.assertEqual(utilization(path), {
                "slice_luts": 1234.0,
                "slice_registers": 567.0,
                "block_ram_tiles": 4.5,
            })

    def test_extracts_wns_table(self):
        text = "WNS(ns)      TNS(ns)\n-------      -------\n  0.123        0.000\n"
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "timing.rpt"
            path.write_text(text)
            self.assertEqual(worst_slack(path), 0.123)


if __name__ == "__main__":
    unittest.main()
