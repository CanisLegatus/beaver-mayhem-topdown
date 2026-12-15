#!/usr/bin/env python3
"""Insert the official ELF as a package-owned executable, before zipalign/sign.

Stockfish is a process, not a dlopen library. Android only extracts native
members named lib*.so into ApplicationInfo.nativeLibraryDir. It is not safe to
copy an executable to user storage and rely on exec there on modern Android.
The provided Godot template already has the extractNativeLibs manifest flag;
fail clearly if a newer template changes that contract.
"""
import argparse
from pathlib import Path
import struct
import zipfile


TYPE_STRING_POOL = 1
START_ELEMENT = 0x0102
UTF8_FLAG = 0x100
TYPE_INT_BOOLEAN = 0x12
NO_INDEX = 0xFFFFFFFF
ANDROID_NS = "http://schemas.android.com/apk/res/android"
ELF_PATH = "lib/arm64-v8a/libchess_stockfish.so"


def pool_string(blob, start, index):
    count, _, flags, strings, _ = struct.unpack_from("<5I", blob, start + 8)
    if index == NO_INDEX or index >= count:
        return ""
    header = struct.unpack_from("<H", blob, start + 2)[0]
    offset = struct.unpack_from("<I", blob, start + header + index * 4)[0]
    at = start + strings + offset
    if flags & UTF8_FLAG:
        # UTF-8 pool stores UTF-16 character count and UTF-8 byte count.
        at += 2 if blob[at] & 0x80 else 1
        length = blob[at]
        at += 1
        if length & 0x80:
            length = ((length & 0x7F) << 8) | blob[at]
            at += 1
        return blob[at:at+length].decode("utf-8")
    n = struct.unpack_from("<H", blob, at)[0]
    at += 2
    if n & 0x8000:
        n = ((n & 0x7FFF) << 16) | struct.unpack_from("<H", blob, at)[0]
        at += 2
    return blob[at:at+n*2].decode("utf-16le")


def set_native_extraction(manifest: bytes) -> bytes:
    blob = bytearray(manifest)
    kind, header, size = struct.unpack_from("<HHI", blob)
    if kind != 0x0003 or size != len(blob):
        raise SystemExit("Unexpected Android binary manifest header")
    pool = None
    at = header
    while at < size:
        tag, hsize, csize = struct.unpack_from("<HHI", blob, at)
        if csize < hsize or hsize < 8 or at + csize > size:
            raise SystemExit("Malformed Android manifest chunk")
        if tag == TYPE_STRING_POOL:
            pool = at
        if tag == START_ELEMENT and pool is not None:
            extension = at + hsize
            _, element, attr_start, attr_size, attr_count = struct.unpack_from("<IIHHH", blob, extension)
            if pool_string(blob, pool, element) == "application":
                for i in range(attr_count):
                    attribute = extension + attr_start + attr_size * i
                    namespace, name, raw, _, _, data_type, _ = struct.unpack_from("<IIIHBBI", blob, attribute)
                    if pool_string(blob, pool, namespace) != ANDROID_NS:
                        continue
                    if pool_string(blob, pool, name) != "extractNativeLibs":
                        continue
                    if raw != NO_INDEX or data_type != TYPE_INT_BOOLEAN:
                        raise SystemExit("Unexpected extractNativeLibs attribute encoding")
                    struct.pack_into("<I", blob, attribute + 16, 0xFFFFFFFF)
                    return bytes(blob)
        at += csize
    raise SystemExit("Template no longer declares application android:extractNativeLibs")


def native_elf_is_aligned(executable: Path) -> bool:
    with executable.open("rb") as stream:
        elf = stream.read(64)
        if len(elf) != 64 or elf[:6] != b"\x7fELF\x02\x01" or struct.unpack_from("<H", elf, 18)[0] != 183:
            return False
        stream.seek(struct.unpack_from("<Q", elf, 32)[0])
        entry_size, count = struct.unpack_from("<HH", elf, 54)
        if entry_size != 56 or not 1 <= count <= 64:
            return False
        loads = 0
        for _ in range(count):
            entry = stream.read(entry_size)
            if len(entry) != entry_size:
                return False
            kind, _, offset, address, _, _, _, align = struct.unpack("<IIQQQQQQ", entry)
            if kind == 1: # PT_LOAD
                loads += 1
                if align < 16384 or offset % 16384 != address % 16384:
                    return False
        return loads > 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("engine_dir", type=Path)
    args = parser.parse_args()
    executable = args.engine_dir / Path(ELF_PATH).name
    if args.input.resolve() == args.output.resolve():
        parser.error("output APK must not overwrite input")
    if not native_elf_is_aligned(executable):
        parser.error("engine package requires a 16 KiB aligned Android ARM64 ELF")
    notices = args.engine_dir / "notices"
    expected_notices = [notices / f"Stockfish-{name}" for name in ("Copying.txt", "AUTHORS", "Source.txt")]
    if not all(path.is_file() for path in expected_notices):
        parser.error("Stockfish license, authors and source notices are required")
    with zipfile.ZipFile(args.input) as original:
        manifest = set_native_extraction(original.read("AndroidManifest.xml"))
        existing = original.namelist()
        if ELF_PATH in existing:
            parser.error("APK already includes the engine")
        with zipfile.ZipFile(args.output, "w") as output:
            for info in original.infolist():
                name = info.filename
                if name.startswith("META-INF/") and name.rsplit(".", 1)[-1].upper() in {"RSA", "SF", "DSA", "EC", "MF"}:
                    continue
                binary = manifest if name == "AndroidManifest.xml" else original.read(info)
                output.writestr(info, binary)
            output.write(executable, ELF_PATH, compress_type=zipfile.ZIP_DEFLATED)
            for path in expected_notices:
                output.write(path, f"assets/stockfish-notices/{path.name}", compress_type=zipfile.ZIP_DEFLATED)


if __name__ == "__main__":
    main()
