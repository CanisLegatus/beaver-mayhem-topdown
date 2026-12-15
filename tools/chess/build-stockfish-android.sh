#!/usr/bin/env bash
# Build the genuine upstream Stockfish 19 ARM64 engine with 16 KiB ELF pages.
# The separate native process speaks UCI to the game; no Stockfish code changes.
set -euo pipefail
source_archive=${1:?stockfish-source.sh output required}
destination=${2:?destination directory required}
ndk=${3:-${ANDROID_NDK_HOME:-}}
: "${ndk:?pass an Android NDK r28c directory or set ANDROID_NDK_HOME}"
export PATH="$(realpath "$ndk")/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH"
command -v aarch64-linux-android24-clang++ >/dev/null
mkdir -p "$destination"
destination=$(realpath "$destination")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tar -xzf "$source_archive" -C "$tmp"
source="$tmp/stockfish-19-source"
test -f "$source/src/Makefile"
test -f "$source/src/nn-1a298aa575a0.nnue"
# Use the conservative ARMv8 baseline on every supported ARM64 Android
# device. The official evaluation network and playing algorithm are unchanged.
# The NDK uses a PIE executable with the platform linker and static libc++.
make -C "$source/src" -j "${STOCKFISH_BUILD_JOBS:-4}" build ARCH=armv8 COMP=ndk \
  COMPCXX=aarch64-linux-android24-clang++ \
  EXTRALDFLAGS="-Wl,-z,max-page-size=16384,-z,common-page-size=16384"
test -x "$source/src/stockfish"
llvm-strip "$source/src/stockfish"
python3 - "$source/src/stockfish" <<'PY'
import struct
import sys
with open(sys.argv[1], "rb") as stream:
    h = stream.read(64)
    assert h[:6] == b"\x7fELF\x02\x01"
    assert struct.unpack_from("<H", h, 18)[0] == 183
    stream.seek(struct.unpack_from("<Q", h, 32)[0])
    size, count = struct.unpack_from("<HH", h, 54)
    loads = 0
    for _ in range(count):
        raw = stream.read(size)
        kind, _, offset, address, _, _, _, align = struct.unpack_from("<IIQQQQQQ", raw)
        if kind == 1: # PT_LOAD
            loads += 1
            assert align >= 16384 and offset % 16384 == address % 16384, (offset, address, align)
    assert loads > 0
    print(f"Android ARM64: {loads} ELF LOAD segments pass 16 KiB alignment")
PY
install -m 755 "$source/src/stockfish" "$destination/libchess_stockfish.so"
mkdir -p "$destination/notices"
install -m 644 "$source/Copying.txt" "$destination/notices/Stockfish-Copying.txt"
install -m 644 "$source/AUTHORS" "$destination/notices/Stockfish-AUTHORS"
cat > "$destination/notices/Stockfish-Source.txt" <<'NOTE'
Stockfish 19 by the Stockfish developers (see Stockfish-AUTHORS).
Unmodified Stockfish source, rebuilt for Android ARM64 / 16 KiB alignment.
Stockfish is distributed under the GNU GPL version 3 (Stockfish-Copying.txt).
The matching source and network are offered alongside the executable game
release as stockfish-19-source.tar.gz. The source archive can be recreated
with tools/chess/stockfish-source.sh in the corresponding game source tree.
Official upstream: https://github.com/official-stockfish/Stockfish/tree/sf_19
NOTE
