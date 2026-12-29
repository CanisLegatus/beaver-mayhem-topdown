#!/usr/bin/env python3
"""Stage two pinned GPL native engines in an unsigned APK or Linux staging dir.

Use:
  package-strategy-android.py INPUT.apk OUTPUT.apk ANDROID_ARTIFACT_ROOT --source-output strategy-native-source.zip
  package-strategy-android.py linux-stage LINUX_ARTIFACT_ROOT OUTPUT_DIR --source-output strategy-native-source.zip

The output APK is NOT signed. Existing zipalign/apksigner steps must run next.
Both packages carry GPL notices and immutable source hashes. Complete matching
GPL source archives, build recipes and Android patch are in ONE companion ZIP
which MUST accompany every distribution of these binaries. No NNUE weights.
"""
import argparse
import hashlib
import os
from pathlib import Path, PurePosixPath
import re
import runpy
import shutil
import stat
import struct
import sys
import tarfile
import tempfile
import zipfile

STOCKFISH_HELPERS = Path(__file__).resolve().parent.parent / "chess/package-android-engine.py"
YANE_SHA = "2ec59dbca662fe1ff37eff0935cbd53259f0e912"
FAIRY_SHA = "76510e7209c9d37a31c74d69c6cb41c6eb50bd6e"
ARCHIVES = {
    "YaneuraOu": f"YaneuraOu-source-{YANE_SHA}.tar.gz",
    "Fairy-Stockfish": f"Fairy-Stockfish-source-{FAIRY_SHA}.tar.gz",
}
NAMES = ("yaneuraou", "fairy_stockfish")
LIBS = tuple(f"libstrategy_{name}.so" for name in NAMES)
SOURCE_FILES = (
    "YANEURAOU-GPL-3.0.txt", "FAIRY-STOCKFISH-GPL-3.0.txt",
    "SOURCES.txt", "reproduce-build.sh", *ARCHIVES.values(),
)
ANDROID_FILES = ("YaneuraOu-android.patch",)
NOTICE_PREFIX = "assets/strategy-native-sources/"
ALLOWED_ANDROID_LIBS = {"libc.so", "libm.so", "libdl.so", "liblog.so", "libandroid.so"}
COPY_CHUNK = 1024 * 1024


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def safe_path(root, relative):
    path = root / relative
    if not path.is_file() or path.is_symlink() or not path.resolve().is_relative_to(root.resolve()):
        raise ValueError(f"Missing/unsafe native artifact file: {relative}")
    return path


def verify_manifest(root, paths):
    manifest = safe_path(root, "SHA256SUMS")
    entries = {}
    for line in manifest.read_text(encoding="utf-8").splitlines():
        match = re.fullmatch(r"([0-9a-fA-F]{64}) [ *](.+)", line)
        if not match:
            raise ValueError("Invalid artifact SHA256SUMS line")
        raw = match.group(2).removeprefix("./")
        name = PurePosixPath(raw)
        if name.is_absolute() or ".." in name.parts or raw in entries:
            raise ValueError(f"Invalid or duplicate manifest path: {raw}")
        entries[raw] = match.group(1).lower()
    for rel in paths:
        path = safe_path(root, rel)
        if entries.get(rel) != digest(path):
            raise ValueError(f"Artifact manifest missing/mismatch: {rel}")


def read_at(stream, offset, count, size):
    if offset < 0 or count < 0 or offset + count > size:
        raise ValueError("Truncated or out-of-range ELF field")
    stream.seek(offset)
    result = stream.read(count)
    if len(result) != count:
        raise ValueError("Truncated ELF read")
    return result


def native_android_elf(path):
    """ELF64 little-endian AArch64 Android executable-PIE, not a dlopen DSO."""
    size = path.stat().st_size
    with path.open("rb") as stream:
        header = read_at(stream, 0, 64, size)
        if header[:7] != b"\x7fELF\x02\x01\x01" or struct.unpack_from("<HH", header, 16) != (3, 183):
            raise ValueError(f"{path.name}: not AArch64 ELF64 ET_DYN")
        entry, offset = struct.unpack_from("<QQ", header, 24)
        ehsize, phsize, phnum = struct.unpack_from("<HHH", header, 52)
        if ehsize != 64 or phsize != 56 or not 1 <= phnum <= 64 or entry == 0:
            raise ValueError(f"{path.name}: invalid executable program header")
        table = read_at(stream, offset, phsize * phnum, size)
        loads, dynamic, interp = [], None, None
        for fields in struct.iter_unpack("<IIQQQQQQ", table):
            kind, flags, at, addr, _, filesz, memsz, align = fields
            if at + filesz > size:
                raise ValueError(f"{path.name}: program header outside file")
            if kind == 1:  # PT_LOAD
                if filesz > memsz or align < 16384 or align & (align - 1) or at % align != addr % align:
                    raise ValueError(f"{path.name}: LOAD not properly 16 KiB aligned")
                loads.append((flags, at, addr, filesz, memsz))
            elif kind == 2:  # PT_DYNAMIC
                if dynamic is not None or filesz > 1024 * 1024:
                    raise ValueError(f"{path.name}: invalid PT_DYNAMIC")
                dynamic = (at, filesz)
            elif kind == 3:  # PT_INTERP
                if interp is not None or not 1 <= filesz <= 128:
                    raise ValueError(f"{path.name}: invalid PT_INTERP")
                interp = read_at(stream, at, filesz, size)
        if not loads or not any(flags & 1 and addr <= entry < addr + memsz for flags, _, addr, _, memsz in loads):
            raise ValueError(f"{path.name}: no executable entry segment")
        if interp != b"/system/bin/linker64\0" or dynamic is None:
            raise ValueError(f"{path.name}: not an Android linker64 executable")
        data = read_at(stream, *dynamic, size)
        if len(data) % 16:
            raise ValueError(f"{path.name}: malformed dynamic table")
        needed, strtab, strsz, terminated = [], None, None, False
        for tag, value in struct.iter_unpack("<qQ", data):
            if tag == 0:
                terminated = True
                break
            if tag == 1:
                needed.append(value)
            elif tag == 5:
                strtab = value
            elif tag == 10:
                strsz = value
        if not terminated or strtab is None or strsz is None or not 1 <= strsz <= 16 * 1024 * 1024:
            raise ValueError(f"{path.name}: invalid dynamic string table")
        mapped = [at + strtab - addr for _, at, addr, filesz, _ in loads
                  if addr <= strtab and strtab + strsz <= addr + filesz]
        if len(mapped) != 1:
            raise ValueError(f"{path.name}: dynamic strings not uniquely in LOAD")
        strings = read_at(stream, mapped[0], strsz, size)
        libraries = []
        for ix in needed:
            if ix >= len(strings) or b"\0" not in strings[ix:]:
                raise ValueError(f"{path.name}: invalid DT_NEEDED")
            library = strings[ix:].split(b"\0", 1)[0].decode("ascii")
            if library not in ALLOWED_ANDROID_LIBS:
                raise ValueError(f"{path.name}: unbundled/non-NDK library {library}")
            libraries.append(library)
        if "libc.so" not in libraries:
            raise ValueError(f"{path.name}: missing Bionic libc")
        return libraries


def verify_linux_elf(path):
    with path.open("rb") as stream:
        header = stream.read(64)
    if len(header) != 64 or header[:7] != b"\x7fELF\x02\x01\x01":
        raise ValueError(f"{path.name}: not little-endian ELF64")
    kind, machine = struct.unpack_from("<HH", header, 16)
    if kind not in (2, 3) or machine != 62 or not struct.unpack_from("<Q", header, 24)[0]:
        raise ValueError(f"{path.name}: not x86-64 executable")


def source_notices(root, platform):
    required = list(SOURCE_FILES)
    if platform == "android":
        required += ANDROID_FILES
        binaries = [f"android/arm64-v8a/{name}" for name in LIBS]
    elif platform == "linux":
        binaries = [f"linux-x86_64/{name}" for name in NAMES]
    else:
        raise ValueError("Unknown strategy platform")
    verify_manifest(root, required + binaries)
    sources = safe_path(root, "SOURCES.txt").read_text(encoding="utf-8")
    if (f"YaneuraOu {YANE_SHA}" not in sources
        or f"Fairy-Stockfish {FAIRY_SHA}" not in sources
        or "nnue=no" not in sources):
        raise ValueError("Wrong pinned source/evaluation provenance")
    authors = {}
    for name, archive in ARCHIVES.items():
        required_source = ("source/Makefile", "source/engine.cpp", "LICENSE", "README.md") if name == "YaneuraOu" else ("src/Makefile", "src/search.cpp", "Copying.txt", "AUTHORS")
        # No extraction of untrusted archive paths. These are exact complete
        # git archives; read only notices and check required source files.
        with tarfile.open(safe_path(root, archive), "r:gz") as src:
            members = {}
            for entry in src.getmembers():
                path = PurePosixPath(entry.name)
                if path.is_absolute() or ".." in path.parts or not path.parts or path.parts[0] != name:
                    raise ValueError(f"Unsafe/unexpected source archive member: {entry.name}")
                if path.suffix.lower() in {".nnue", ".pt", ".pth", ".onnx"}:
                    raise ValueError(f"Network weights forbidden in package: {entry.name}")
                if entry.isfile():
                    members[entry.name] = entry
            # A complete source tree must contain more than token license files.
            expected = [f"{name}/{filename}" for filename in required_source]
            if len(members) < 30 or not all(path in members for path in expected):
                raise ValueError(f"Incomplete matching source archive: {archive}")
            license_name = "LICENSE" if name == "YaneuraOu" else "Copying.txt"
            disk_license = "YANEURAOU-GPL-3.0.txt" if name == "YaneuraOu" else "FAIRY-STOCKFISH-GPL-3.0.txt"
            upstream_license = src.extractfile(members[f"{name}/{license_name}"]).read()
            if upstream_license != safe_path(root, disk_license).read_bytes() or b"GNU GENERAL PUBLIC LICENSE" not in upstream_license:
                raise ValueError(f"License mismatch: {name}")
            notice = "README.md" if name == "YaneuraOu" else "AUTHORS"
            authors[f"{name}-{notice}"] = src.extractfile(members[f"{name}/{notice}"]).read()
    files = {path: safe_path(root, path) for path in required}
    files["BUILD-SHA256SUMS"] = safe_path(root, "SHA256SUMS")
    return files, authors, [safe_path(root, path) for path in binaries]


def _source_accompaniment(files, source_output):
    rows = [
        "COMPLETE CORRESPONDING SOURCE: " + source_output.name,
        "Distribute the accompanying archive with the binaries under GPLv3.",
        "YaneuraOu: https://github.com/yaneurao/YaneuraOu/tree/" + YANE_SHA,
        "Fairy-Stockfish: https://github.com/fairy-stockfish/Fairy-Stockfish/tree/" + FAIRY_SHA,
        "Upstream archives (exact SHA256):",
    ]
    for name in ARCHIVES.values():
        rows.append(f"{digest(files[name])}  {name}")
    rows += ["Companion includes all source archive members, GPL notices, authors,",
             "platform build recipe and build SHA256 manifest; Android includes its patch."]
    return ("\n".join(rows) + "\n").encode()


def write_source_bundle(files, authors, platform, source_output):
    """Merge matching Linux and Android provenance without duplicating tarballs.

    Refuse to combine unlike archived source or incompatible content. The
    original build instructions and manifests are platform-labelled so a
    consumer can reproduce the exact distributed binary.
    """
    source_output = Path(source_output)
    source_output.parent.mkdir(parents=True, exist_ok=True)
    desired = {}
    for name, path in files.items():
        dest = name
        if name == "reproduce-build.sh":
            dest = f"reproduce-build-{platform}.sh"
        elif name == "BUILD-SHA256SUMS":
            dest = f"BUILD-SHA256SUMS-{platform}"
        desired[dest] = path.read_bytes()
    desired.update(authors)
    if source_output.exists():
        with zipfile.ZipFile(source_output) as old:
            if len(old.namelist()) != len(set(old.namelist())):
                raise ValueError("Duplicate entries in existing source companion")
            for name in old.namelist():
                if name == "SOURCE-SHA256SUMS":
                    continue
                path = PurePosixPath(name)
                if path.is_absolute() or ".." in path.parts or len(path.parts) != 1:
                    raise ValueError("Unsafe companion source entry")
                data = old.read(name)
                if name in desired and desired[name] != data:
                    raise ValueError(f"Incompatible source provenance: {name}")
                desired[name] = data
    hashes = [f"{hashlib.sha256(data).hexdigest()}  {name}" for name,data in sorted(desired.items())]
    desired["SOURCE-SHA256SUMS"] = ("\n".join(hashes) + "\n").encode()
    fd,temp_name = tempfile.mkstemp(prefix=".strategy-source-", dir=source_output.parent)
    os.close(fd)
    try:
        with zipfile.ZipFile(temp_name,"w",compression=zipfile.ZIP_DEFLATED) as out:
            for name,data in sorted(desired.items()):
                out.writestr(name,data)
        os.replace(temp_name, source_output)
    finally:
        if os.path.exists(temp_name):
            os.unlink(temp_name)


def _signature(name):
    upper = name.upper()
    return upper.startswith("META-INF/") and upper.rsplit(".", 1)[-1] in {"RSA", "SF", "DSA", "EC", "MF"}


def package(apk: Path, output: Path, engine: Path, source_output=None):
    apk, output, engine = map(Path, (apk, output, engine))
    source_output = Path(source_output or output.parent / "strategy-native-source.zip")
    if apk.resolve() == output.resolve() or source_output.resolve() in {apk.resolve(), output.resolve()}:
        raise ValueError("APK, output and source accompaniment must be different files")
    files, authors, binaries = source_notices(engine, "android")
    for binary in binaries:
        native_android_elf(binary)
    helper = runpy.run_path(str(STOCKFISH_HELPERS))
    # With extractNativeLibs=true the package manager extracts compressed
    # entries to nativeLibraryDir. ELF page compatibility was independently
    # checked above; normal zipalign -P 16 and signing happen afterwards.
    package_manifest = []
    output.parent.mkdir(parents=True, exist_ok=True)
    fd, temp_name = tempfile.mkstemp(prefix=".strategy-apk-", dir=output.parent)
    os.close(fd)
    try:
        with zipfile.ZipFile(apk) as original:
            names = original.namelist()
            if len(names) != len(set(names)):
                raise ValueError("Duplicate APK entries")
            if any(name.startswith(NOTICE_PREFIX) or PurePosixPath(name).name in LIBS for name in names):
                raise ValueError("APK already includes a strategy engine")
            # This build has exactly one ABI; never mix in another ABI.
            for name in names:
                if name.startswith("lib/") and name.endswith(".so") and not name.startswith("lib/arm64-v8a/"):
                    raise ValueError(f"Unexpected APK native ABI: {name}")
            manifest = helper["set_native_extraction"](original.read("AndroidManifest.xml"))
            with zipfile.ZipFile(temp_name, "w") as final:
                final.comment = original.comment
                for info in original.infolist():
                    name = info.filename
                    if _signature(name):
                        continue
                    if name == "AndroidManifest.xml":
                        final.writestr(info, manifest)
                    elif info.is_dir():
                        final.writestr(info, b"")
                    else:
                        # Keep compression and external attributes, without
                        # reading hundreds of MB of unrelated assets at once.
                        with original.open(info) as inp, final.open(info, "w", force_zip64=info.file_size >= 2**31) as out:
                            shutil.copyfileobj(inp, out, COPY_CHUNK)
                for binary in binaries:
                    name = f"lib/arm64-v8a/{binary.name}"
                    final.write(binary, name, compress_type=zipfile.ZIP_DEFLATED)
                    package_manifest.append(f"{digest(binary)}  {name}")
                for name, path in files.items():
                    if name in ARCHIVES.values() or name == "YaneuraOu-android.patch" or name == "reproduce-build.sh":
                        continue
                    dest = NOTICE_PREFIX + name
                    final.write(path, dest, compress_type=zipfile.ZIP_DEFLATED)
                    package_manifest.append(f"{digest(path)}  {dest}")
                for name, data in authors.items():
                    dest = NOTICE_PREFIX + name
                    final.writestr(dest, data, compress_type=zipfile.ZIP_DEFLATED)
                    package_manifest.append(f"{hashlib.sha256(data).hexdigest()}  {dest}")
                source_notice = _source_accompaniment(files, source_output)
                final.writestr(NOTICE_PREFIX + "SOURCE-ACCOMPANIMENT.txt", source_notice)
                package_manifest.append(f"{hashlib.sha256(source_notice).hexdigest()}  {NOTICE_PREFIX}SOURCE-ACCOMPANIMENT.txt")
                final.writestr(NOTICE_PREFIX + "PACKAGE-SHA256SUMS", "\n".join(package_manifest) + "\n")
        # Only commit the output after all requested files have been validated.
        write_source_bundle(files, authors, "android", source_output)
        os.replace(temp_name, output)
    finally:
        if os.path.exists(temp_name):
            os.unlink(temp_name)


def stage_linux(engine, stage, source_output=None):
    engine, stage = map(Path, (engine, stage))
    source_output = Path(source_output or stage.parent / "strategy-native-source.zip")
    files, authors, binaries = source_notices(engine, "linux")
    for binary in binaries:
        verify_linux_elf(binary)
    notices = stage / "strategy-native-sources"
    if notices.exists() or any((stage / name).exists() for name in NAMES):
        raise ValueError("Linux stage already contains strategy engines")
    write_source_bundle(files, authors, "linux", source_output)
    notices.mkdir(parents=True)
    rows = []
    for binary in binaries:
        dest = stage / binary.name
        shutil.copy2(binary, dest)
        dest.chmod(0o755)
        rows.append(f"{digest(dest)}  {binary.name}")
    for name, path in files.items():
        if name in ARCHIVES.values() or name == "reproduce-build.sh":
            continue
        dest = notices / name
        shutil.copy2(path, dest)
        rows.append(f"{digest(dest)}  strategy-native-sources/{name}")
    for name, data in authors.items():
        dest = notices / name
        dest.write_bytes(data)
        rows.append(f"{digest(dest)}  strategy-native-sources/{name}")
    notice = notices / "SOURCE-ACCOMPANIMENT.txt"
    notice.write_bytes(_source_accompaniment(files, source_output))
    rows.append(f"{digest(notice)}  strategy-native-sources/{notice.name}")
    (notices / "PACKAGE-SHA256SUMS").write_text("\n".join(rows) + "\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    if len(sys.argv) > 1 and sys.argv[1] == "linux-stage":
        parser.add_argument("command")
        parser.add_argument("engine_dir", type=Path)
        parser.add_argument("stage", type=Path)
        parser.add_argument("--source-output", type=Path)
        args = parser.parse_args()
        try:
            stage_linux(args.engine_dir, args.stage, args.source_output)
        except (ValueError, OSError, tarfile.TarError) as exc:
            parser.error(str(exc))
    else:
        parser.add_argument("input", type=Path)
        parser.add_argument("output", type=Path)
        parser.add_argument("engine_dir", type=Path)
        parser.add_argument("--source-output", type=Path)
        args = parser.parse_args()
        try:
            package(args.input, args.output, args.engine_dir, args.source_output)
        except (ValueError, OSError, tarfile.TarError, zipfile.BadZipFile) as exc:
            parser.error(str(exc))


if __name__ == "__main__":
    main()
