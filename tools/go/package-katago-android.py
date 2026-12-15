#!/usr/bin/env python3
"""Stage KataGo in an unsigned Godot APK before normal alignment/signing."""
from pathlib import Path
import argparse
import runpy
import zipfile

STOCKFISH_HELPERS = Path(__file__).resolve().parent.parent / "chess/package-android-engine.py"
LIB = "lib/arm64-v8a/libgo_katago.so"


def package(apk, output, engine):
    verify = runpy.run_path(str(STOCKFISH_HELPERS))
    binary = engine / Path(LIB).name
    if not verify["native_elf_is_aligned"](binary):
        raise ValueError("KataGo is not an aligned 16 KiB ARM64 executable.")
    notices = [engine / name for name in ("LICENSE-KataGo.txt", "LICENSE-Eigen-MPL2.txt", "BUILD-SOURCE.txt")]
    with zipfile.ZipFile(apk) as original:
        names = original.namelist()
        for model in ("main.txt.gz", "human.bin.gz"):
            if not any(name.endswith("/go-katago/" + model) for name in names):
                raise ValueError(f"Export must include assets/go-katago/{model}.")
        if LIB in names:
            raise ValueError("APK already has KataGo.")
        manifest = verify["set_native_extraction"](original.read("AndroidManifest.xml"))
        with zipfile.ZipFile(output, "w") as final:
            for info in original.infolist():
                if info.filename.startswith("META-INF/") and info.filename.rsplit(".", 1)[-1].upper() in {"RSA", "SF", "DSA", "EC", "MF"}:
                    continue
                final.writestr(info, manifest if info.filename == "AndroidManifest.xml" else original.read(info))
            final.write(binary, LIB, compress_type=zipfile.ZIP_DEFLATED)
            for notice in notices:
                final.write(notice, "assets/katago-notices/" + notice.name, compress_type=zipfile.ZIP_DEFLATED)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("unsigned", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("engine_dir", type=Path)
    args = parser.parse_args()
    if args.unsigned.resolve() == args.output.resolve():
        parser.error("Output must not replace input APK.")
    package(args.unsigned, args.output, args.engine_dir)
