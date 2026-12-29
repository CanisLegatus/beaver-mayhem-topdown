#!/usr/bin/env python3
"""Packaging regression using real pinned Linux artifact and optional Android.

No release, no signing, no Android execution. Without --android-root the
positive ARM64 input is explicitly a synthetic structural ELF fixture only.
"""
import argparse
import hashlib
from pathlib import Path
import runpy
import shutil
import stat
import struct
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
PACK = runpy.run_path(str(ROOT / "tools/strategy/package-strategy-android.py"))
ELFS = PACK["LIBS"]
PREFIX = PACK["NOTICE_PREFIX"]


def fixture_elf():
    """A synthetic ELF program-header/dynamic-table fixture; not runnable."""
    blob = bytearray(0x4400)
    blob[:7] = b"\x7fELF\x02\x01\x01"
    struct.pack_into("<HHIQQQIHHHHHH", blob, 16, 3, 183, 1, 0x1000, 64, 0,
                     0, 64, 56, 4, 0, 0, 0)
    interp = b"/system/bin/linker64\0"
    for i, ph in enumerate([
        (1, 5, 0, 0, 0, 0x4000, 0x4000, 0x4000),
        (1, 6, 0x4000, 0x4000, 0, 0x400, 0x400, 0x4000),
        (3, 4, 0x200, 0x200, 0, len(interp), len(interp), 1),
        (2, 6, 0x4100, 0x4100, 0, 64, 64, 8),
    ]):
        struct.pack_into("<IIQQQQQQ", blob, 64+56*i, *ph)
    blob[0x200:0x200+len(interp)] = interp
    strings = b"\0libc.so\0"
    blob[0x4200:0x4200+len(strings)] = strings
    for i, pair in enumerate([(1, 1), (5, 0x4200), (10, len(strings)), (0, 0)]):
        struct.pack_into("<qQ", blob, 0x4100+16*i, *pair)
    return blob


def write_build_manifest(root):
    files = sorted(p for p in root.rglob("*") if p.is_file() and p.name != "SHA256SUMS")
    (root / "SHA256SUMS").write_text("".join(
        f"{hashlib.sha256(p.read_bytes()).hexdigest()}  ./{p.relative_to(root).as_posix()}\n"
        for p in files), encoding="utf-8")


def rejects(fn):
    try:
        fn()
    except (ValueError, KeyError, OSError):
        return
    raise AssertionError("Invalid native packaging accepted")


def check_package(archive, manifest):
    with zipfile.ZipFile(archive) as z:
        assert all(name in z.namelist() for name in manifest)
        for row in z.read(manifest[0]).decode().splitlines():
            sha, path = row.split("  ", 1)
            assert hashlib.sha256(z.read(path)).hexdigest() == sha, path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--linux-root", type=Path, required=True)
    parser.add_argument("--template-apk", type=Path, required=True)
    parser.add_argument("--android-root", type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        companion = tmp / "strategy-native-source.zip"
        stage = tmp / "linux"
        PACK["stage_linux"](args.linux_root, stage, companion)
        assert all((stage / n).stat().st_mode & stat.S_IXUSR for n in PACK["NAMES"])
        assert not list((stage/"strategy-native-sources").glob("*.tar.gz"))
        assert (stage/"strategy-native-sources"/"Fairy-Stockfish-AUTHORS").is_file()
        assert (stage/"strategy-native-sources"/"YaneuraOu-README.md").is_file()
        rejects(lambda: PACK["stage_linux"](args.linux_root, stage, companion))
        # Verify structural Android fixture and negative ELF variants even
        # when actual Android CI artifact is not yet available.
        synthetic = tmp / "synthetic-android"
        bin_dir = synthetic/"android"/"arm64-v8a"
        bin_dir.mkdir(parents=True)
        for name in PACK["SOURCE_FILES"]:
            shutil.copyfile(args.linux_root/name, synthetic/name)
        (synthetic/"YaneuraOu-android.patch").write_text("explicit synthetic test patch\n")
        for lib in ELFS:
            (bin_dir/lib).write_bytes(fixture_elf())
        write_build_manifest(synthetic)
        assert PACK["native_android_elf"](bin_dir/ELFS[0]) == ["libc.so"]
        for offset, fmt, value in [(18,"<H",62),(16,"<H",2),(64+48,"<Q",4096),(24,"<Q",0)]:
            data=fixture_elf();struct.pack_into(fmt,data,offset,value)
            altered=tmp/"bad.so";altered.write_bytes(data)
            rejects(lambda: PACK["native_android_elf"](altered))
        data=fixture_elf();data[0x200:0x200+len(b"/system/bin/linker64\0")]=b"/bad/interpreterXXX\0"
        altered.write_bytes(data);rejects(lambda: PACK["native_android_elf"](altered))
        data=fixture_elf();data[0x4201:0x4208]=b"evil.so"
        altered.write_bytes(data);rejects(lambda: PACK["native_android_elf"](altered))
        android = args.android_root or synthetic
        with zipfile.ZipFile(args.template_apk) as real:
            manifest = real.read("AndroidManifest.xml")
        unsigned=tmp/"unsigned.apk";output=tmp/"out.apk"
        with zipfile.ZipFile(unsigned,"w") as z:
            z.writestr("AndroidManifest.xml",manifest)
            z.writestr("assets/keep",b"preserve me",compress_type=zipfile.ZIP_STORED)
            z.writestr("META-INF/CERT.SF",b"old signature")
            z.writestr("META-INF/LICENSE.txt",b"not a signature")
            z.writestr("lib/arm64-v8a/libexisting.so",b"unrelated")
        PACK["package"](unsigned,output,android,companion)
        helper=runpy.run_path(str(ROOT/"tools/chess/package-android-engine.py"))
        with zipfile.ZipFile(output) as z:
            names=z.namelist()
            assert z.read("assets/keep")==b"preserve me"
            assert z.getinfo("assets/keep").compress_type==zipfile.ZIP_STORED
            assert "META-INF/CERT.SF" not in names and z.read("META-INF/LICENSE.txt")==b"not a signature"
            assert z.read("AndroidManifest.xml")==helper["set_native_extraction"](manifest)
            assert not any(n.startswith(PREFIX) and n.endswith(".tar.gz") for n in names)
            assert all(z.read("lib/arm64-v8a/"+lib)==(android/"android/arm64-v8a"/lib).read_bytes() for lib in ELFS)
            assert companion.name in z.read(PREFIX+"SOURCE-ACCOMPANIMENT.txt").decode()
        check_package(output,[PREFIX+"PACKAGE-SHA256SUMS"])
        check_package(companion,["SOURCE-SHA256SUMS","YaneuraOu-android.patch","reproduce-build-android.sh","reproduce-build-linux.sh"])
        with zipfile.ZipFile(companion) as z:
            assert sum(name.endswith(".tar.gz") for name in z.namelist())==2
        rejects(lambda: PACK["package"](output,tmp/"duplicate.apk",android,companion))
        with zipfile.ZipFile(unsigned,"a") as z:z.writestr("lib/x86_64/libbad.so",b"wrong ABI")
        rejects(lambda: PACK["package"](unsigned,tmp/"foreign.apk",android,companion))
        (bin_dir/ELFS[0]).write_bytes(b"corrupt")
        rejects(lambda: PACK["source_notices"](synthetic,"android"))
        print("PASS: verified Linux artifact, both licenses/authors, canonical source companion, APK manifest/signature/ABI/mismatches")
        print("Android ELF input:", "REAL WORKFLOW ARTIFACT (not executed)" if args.android_root else "SYNTHETIC STRUCTURAL FIXTURE ONLY")


if __name__=="__main__":
    main()
