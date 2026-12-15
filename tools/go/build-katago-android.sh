#!/usr/bin/env bash
# Build upstream KataGo's CPU backend as a local ARM64 executable.
set -euo pipefail
out=${1:?output directory required}
ndk=${2:-${ANDROID_NDK_HOME:-}}
: "${ndk:?pass Android NDK r28c or set ANDROID_NDK_HOME}"
cmake=${CMAKE_BIN:-cmake}
cache=${KATAGO_DOWNLOADS:-"$out/.downloads"}
mkdir -p "$out" "$cache"
out="$(cd "$out" && pwd)"
cache="$(cd "$cache" && pwd)"
grab() {
 local name="$1" sha="$2" url="$3"
 if ! printf '%s  %s\n' "$sha" "$cache/$name" | sha256sum -c --status; then
  curl --fail --location --retry 3 "$url" -o "$cache/$name.part"
  printf '%s  %s\n' "$sha" "$cache/$name.part" | sha256sum -c
  mv "$cache/$name.part" "$cache/$name"
 fi
}
grab katago-1.18.0.tgz e6deda07ba926d9813bfcb56eac78f207fc206caff93fbaddc139a1f599d1827 \
 https://codeload.github.com/lightvector/KataGo/tar.gz/refs/tags/v1.18.0
grab eigen-3.4.0.tgz 8586084f71f9bde545ee7fa6d00288b264a2b7ac3607b974e54d13e7162c1c72 \
 https://gitlab.com/libeigen/eigen/-/archive/3.4.0/eigen-3.4.0.tar.gz
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tar -xzf "$cache/katago-1.18.0.tgz" -C "$work" KataGo-1.18.0/cpp KataGo-1.18.0/LICENSE
tar -xzf "$cache/eigen-3.4.0.tgz" -C "$work" eigen-3.4.0/Eigen eigen-3.4.0/unsupported eigen-3.4.0/COPYING.MPL2
toolchain="$ndk/build/cmake/android.toolchain.cmake"
flags="-Wl,-z,max-page-size=16384,-z,common-page-size=16384"
if [[ ! -f "$toolchain" ]]; then
 # A sparse NDK extraction can use the same pinned Android API compiler,
 # sysroot and libc++ without the optional Android CMake wrapper.
 llvm="$ndk/toolchains/llvm/prebuilt/linux-x86_64"
 toolchain="$work/android-sparse.cmake"
 cat > "$toolchain" <<TOOLCHAIN
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)
set(CMAKE_C_COMPILER "$llvm/bin/aarch64-linux-android24-clang")
set(CMAKE_CXX_COMPILER "$llvm/bin/aarch64-linux-android24-clang++")
set(CMAKE_SYSROOT "$llvm/sysroot")
set(CMAKE_FIND_ROOT_PATH "$llvm/sysroot")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
TOOLCHAIN
 flags="$flags -static-libstdc++"
fi
"$cmake" -S "$work/KataGo-1.18.0/cpp" -B "$work/build" -G "Unix Makefiles" \
 -DCMAKE_TOOLCHAIN_FILE="$toolchain" \
 -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-24 -DANDROID_STL=c++_static \
 -DCMAKE_CXX_FLAGS="-DBYTE_ORDER=1234 -DLITTLE_ENDIAN=1234 -DBIG_ENDIAN=4321" \
 -DCMAKE_BUILD_TYPE=Release -DUSE_BACKEND=EIGEN -DNO_GIT_REVISION=1 \
 -DKATAGO_AUTO_FETCH_DEPS=0 -DBUILD_DISTRIBUTED=0 -DUSE_TCMALLOC=0 \
 -DEIGEN3_INCLUDE_DIRS="$work/eigen-3.4.0" \
 -DCMAKE_EXE_LINKER_FLAGS="$flags"
"$cmake" --build "$work/build" --target katago --parallel "${KATAGO_BUILD_JOBS:-3}"
strip="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"
install -m 755 "$work/build/katago" "$out/libgo_katago.so"
"$strip" "$out/libgo_katago.so"
python3 - "$out/libgo_katago.so" <<'PY'
import struct,sys
with open(sys.argv[1],"rb") as f:
    header=f.read(64)
    assert header[:6]==b"\x7fELF\x02\x01" and struct.unpack_from("<H",header,18)[0]==183
    f.seek(struct.unpack_from("<Q",header,32)[0])
    size,count=struct.unpack_from("<HH",header,54)
    loads=0
    for _ in range(count):
        kind,_,offset,address,_,_,_,align=struct.unpack("<IIQQQQQQ",f.read(size))
        if kind==1:
            assert align>=16384 and offset%16384==address%16384
            loads+=1
    assert loads
    print(f"Verified {loads} ARM64 load segments at 16 KiB alignment")
PY
install -m 644 "$work/KataGo-1.18.0/LICENSE" "$out/LICENSE-KataGo.txt"
install -m 644 "$work/eigen-3.4.0/COPYING.MPL2" "$out/LICENSE-Eigen-MPL2.txt"

cat > "$out/BUILD-SOURCE.txt" <<'NOTICE'
KataGo v1.18.0, https://github.com/lightvector/KataGo/tree/v1.18.0
Eigen v3.4.0 headers from https://gitlab.com/libeigen/eigen/-/archive/3.4.0/eigen-3.4.0.tar.gz
This ARM64 CPU build uses the upstream sources without source edits.
Reproduce using tools/go/build-katago-android.sh in the game repository.
NOTICE
