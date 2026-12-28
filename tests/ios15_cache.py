"""Exercise both image table layouts without firmware."""
from pathlib import Path
import struct
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts/modern/relink27'))
from dsc import Cache


class CacheTests(unittest.TestCase):
    def read_cache(self, table, count=1):
        data = bytearray(1024)
        data[:7] = b'dyld_v1'
        struct.pack_into('<I', data, 16, 512)
        struct.pack_into('<II', data, table, 640, count)
        struct.pack_into('<QQQII', data, 640, 1234, 0, 0, 800, 0)
        data[800:806] = b'UIKit\0'
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'dyld_shared_cache_arm64'
            path.write_bytes(data)
            return Cache(str(path)).by_path['UIKit'].addr

    def test_legacy(self):
        self.assertEqual(self.read_cache(24), 1234)

    def test_current(self):
        self.assertEqual(self.read_cache(0x1C0), 1234)

    def test_invalid(self):
        for count in (0, 999):
            with self.assertRaises(ValueError):
                self.read_cache(24, count)


if __name__ == '__main__':
    unittest.main()
