"""Host checks for APK ABI contract. Headers are deliberately synthetic, not a device test."""
import importlib.util
import struct
import tempfile
import unittest
from pathlib import Path

path = Path(__file__).with_name('package-foolfish.py')
spec = importlib.util.spec_from_file_location('pack', path)
pack = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pack)

def elf(*, machine=183, alignment=16384, interp=b'/system/bin/linker64\0', interp_type=3):
    header = bytearray(64)
    header[:7] = b'\x7fELF\x02\x01\x01'
    struct.pack_into('<HH', header, 16, 3, machine)
    struct.pack_into('<Q', header, 32, 64)
    struct.pack_into('<HH', header, 54, 56, 2)
    load = struct.pack('<IIQQQQQQ', 1, 5, 0, 0, 0, 176+len(interp), 176+len(interp), alignment)
    ld = struct.pack('<IIQQQQQQ', interp_type, 4, 176, 176, 0, len(interp), len(interp), 1)
    return bytes(header) + load + ld + interp

class Package(unittest.TestCase):
    def test_pie(self):
        with tempfile.TemporaryDirectory() as d:
            binary = Path(d)/'worker'
            binary.write_bytes(elf())
            self.assertIsNotNone(pack.android_pie(binary))
            for opts in ({'machine':62}, {'alignment':4096}, {'interp_type':4},
                         {'interp':b'/system/bin/linker32\0'}, {'interp':b''}):
                binary.write_bytes(elf(**opts))
                with self.subTest(**opts), self.assertRaises(SystemExit):
                    pack.android_pie(binary)

if __name__ == '__main__':
    unittest.main()
