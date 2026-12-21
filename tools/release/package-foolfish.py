"""Package an Android executable, never a GDExtension, before alignment/signing."""
import argparse
import importlib.util
import shutil
import struct
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

APK_PATH = 'lib/arm64-v8a/libdurak_foolfish.so'

def android_pie(path):
    spec = importlib.util.spec_from_file_location('engine_pack', Path(__file__).resolve().parents[1] / 'chess/package-android-engine.py')
    helper = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(helper)
    if not helper.native_elf_is_aligned(path):
        raise SystemExit('Not a 16K-aligned aarch64 ELF')
    with path.open('rb') as f:
        hdr = f.read(64)
        if struct.unpack_from('<H', hdr, 16)[0] != 3:
            raise SystemExit('Expected PIE (ET_DYN)')
        f.seek(struct.unpack_from('<Q', hdr, 32)[0])
        phdrs = [struct.unpack('<IIQQQQQQ', f.read(56)) for _ in range(struct.unpack_from('<H', hdr, 56)[0])]
        interp = [e for e in phdrs if e[0] == 3]
        if len(interp) != 1 or interp[0][5] != len(b'/system/bin/linker64\0'):
            raise SystemExit('Expected Android executable PT_INTERP, not shared library')
        f.seek(interp[0][2])
        if f.read(interp[0][5]) != b'/system/bin/linker64\0':
            raise SystemExit('Expected Android linker64')
    return helper

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('input', 'output', 'worker', 'license'):
        parser.add_argument(name, type=Path)
    p = parser.parse_args()
    helper = android_pie(p.worker)
    if p.input.resolve() == p.output.resolve() or not p.license.is_file():
        parser.error('Separate files and upstream license required')
    with ZipFile(p.input) as src:
        names = src.namelist()
        if len(names) != len(set(names)) or APK_PATH in names or any(Path(n).name in {
            'libbeaver_foolfish.so','beaver_foolfish.gdextension','beaver_foolfish.gdextension.remap'} for n in names):
            raise SystemExit('Duplicate worker, old extension or duplicate APK entries')
        manifest = helper.set_native_extraction(src.read('AndroidManifest.xml'))
        with ZipFile(p.output, 'w') as dst:
            for info in src.infolist():
                if info.filename == 'AndroidManifest.xml':
                    dst.writestr(info, manifest)
                else:
                    with src.open(info) as r, dst.open(info, 'w') as w:
                        shutil.copyfileobj(r, w, length=1<<20)
            dst.write(p.worker, APK_PATH, compress_type=ZIP_DEFLATED)
            dst.write(p.license, 'assets/foolfish-notices/LICENSE-Foolfish', compress_type=ZIP_DEFLATED)

if __name__ == '__main__':
    main()
