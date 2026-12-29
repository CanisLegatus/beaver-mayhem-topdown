#!/usr/bin/env bash
# Exact GPLv3 sources; open classic/material evaluations, no proprietary/NC NNUE.
# Usage: bash docs/intellectual/strategy_native_build.sh linux|android OUTPUT_DIR
set -euo pipefail
mode="${1:?linux or android}"
out="$(mkdir -p "${2:?output directory}"; cd "$2"; pwd)"
jobs="${JOBS:-2}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
yane_sha=2ec59dbca662fe1ff37eff0935cbd53259f0e912
fairy_sha=76510e7209c9d37a31c74d69c6cb41c6eb50bd6e
fetch() {
  local name="$1" url="$2" commit="$3"
  git init -q "$work/$name"
  git -C "$work/$name" remote add origin "$url"
  git -C "$work/$name" fetch -q --depth 1 origin "$commit"
  git -C "$work/$name" checkout --detach -q FETCH_HEAD
  test "$(git -C "$work/$name" rev-parse HEAD)" = "$commit"
  git -C "$work/$name" archive --format=tar.gz --prefix="$name/" --output="$out/$name-source-$commit.tar.gz" "$commit"
}
fetch YaneuraOu https://github.com/yaneurao/YaneuraOu.git "$yane_sha"
fetch Fairy-Stockfish https://github.com/fairy-stockfish/Fairy-Stockfish.git "$fairy_sha"
cp "$work/YaneuraOu/LICENSE" "$out/YANEURAOU-GPL-3.0.txt"
cp "$work/Fairy-Stockfish/Copying.txt" "$out/FAIRY-STOCKFISH-GPL-3.0.txt"
cp "$0" "$out/reproduce-build.sh"
if [[ "$mode" == linux ]]; then
  mkdir -p "$out/linux-x86_64"
  make -C "$work/YaneuraOu/source" -j "$jobs" normal COMPILER=g++ YANEURAOU_EDITION=YANEURAOU_ENGINE_MATERIAL TARGET_CPU=SSE2 MATERIAL_LEVEL=1
  make -C "$work/Fairy-Stockfish/src" -j "$jobs" build ARCH=x86-64-sse41-popcnt COMP=gcc largeboards=yes nnue=no
  install -m755 "$work/YaneuraOu/source/YaneuraOu-by-gcc" "$out/linux-x86_64/yaneuraou"
  install -m755 "$work/Fairy-Stockfish/src/stockfish" "$out/linux-x86_64/fairy_stockfish"
elif [[ "$mode" == android ]]; then
  ndk="${ANDROID_NDK_ROOT:?set to NDK 28.2.13676358 root}"
  bin="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin"
  test -x "$bin/aarch64-linux-android29-clang++"
  export PATH="$bin:$PATH"
  mkdir -p "$out/android/arm64-v8a"
  # Bionic contains pthread APIs in libc, not separate libpthread. Record
  # exact source change and provide it alongside corresponding GPL source.
  sed -i 's/^LDFLAGS += -lpthread$/LDFLAGS += -pthread/' "$work/YaneuraOu/source/Makefile"
  git -C "$work/YaneuraOu" diff > "$out/YaneuraOu-android.patch"
  make -C "$work/YaneuraOu/source" -j "$jobs" normal COMPILER="$bin/aarch64-linux-android29-clang++" YANEURAOU_EDITION=YANEURAOU_ENGINE_MATERIAL TARGET_CPU=ARMV8 MATERIAL_LEVEL=1 EXTRA_CPPFLAGS="-fPIE" EXTRA_LDFLAGS="-pie -static-libstdc++ -Wl,-z,max-page-size=16384"
  make -C "$work/Fairy-Stockfish/src" -j "$jobs" build ARCH=armv8 COMP=ndk largeboards=yes nnue=no EXTRACXXFLAGS="-fPIE" EXTRALDFLAGS="-pie -static-libstdc++ -Wl,-z,max-page-size=16384"
  install -m755 "$work/YaneuraOu/source/YaneuraOu-by-gcc" "$out/android/arm64-v8a/libstrategy_yaneuraou.so"
  install -m755 "$work/Fairy-Stockfish/src/stockfish" "$out/android/arm64-v8a/libstrategy_fairy_stockfish.so"
  # AndroidNativeEngine.resolve finds these package-owned executable PIEs
  # by JNI library name; check dynamic interpreter, AArch64, no shared
  # libc++ dependency, and 16KiB page compatibility for every LOAD segment.
  for f in "$out"/android/arm64-v8a/*.so; do
    "$bin/llvm-readelf" -h -l -d "$f" | tee "$f.elf.txt"
    grep -Eq 'Machine:.*AArch64' "$f.elf.txt"
    grep -Eq 'Type:.*DYN' "$f.elf.txt"
    grep -q 'ld-android.so\|linker64' "$f.elf.txt"
    if grep -q 'NEEDED.*libc++_shared' "$f.elf.txt"; then echo "Unbundled C++ runtime"; exit 1; fi
    awk '/^[[:space:]]*LOAD[[:space:]]/ {if($NF!="0x4000" && $NF!="0x10000") {print "Unexpected LOAD alignment",$NF; exit 1}}' "$f.elf.txt"
  done
else
  echo "Unknown platform: $mode"; exit 2
fi
printf 'YaneuraOu %s\nFairy-Stockfish %s\nEvaluation: YaneuraOu material level 1; Fairy-Stockfish classical, nnue=no.\nNo Pikafish NNUE is bundled.\n' "$yane_sha" "$fairy_sha" > "$out/SOURCES.txt"
(cd "$out"; find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS)
