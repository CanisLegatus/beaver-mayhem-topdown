#!/usr/bin/env bash
set -euo pipefail
out="${1:?output directory}"
repo="$(git rev-parse --show-toplevel)"
rustup toolchain install 1.94.0 --profile minimal
rustup target add --toolchain 1.94.0 aarch64-linux-android
: "${ANDROID_NDK_HOME:?}"
bin="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin"
export CLANG_PATH="$bin/clang"
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$bin/aarch64-linux-android24-clang"
manifest="$repo/native/foolfish/Cargo.toml"
cargo +1.94.0 build --locked --release --lib --manifest-path "$manifest"
cargo +1.94.0 build --locked --release --no-default-features --bin durak-worker --manifest-path "$manifest"
export CARGO_TARGET_AARCH64_LINUX_ANDROID_RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384"
cargo +1.94.0 build --locked --release --no-default-features --bin durak-worker --manifest-path "$manifest" --target aarch64-linux-android
install -D -m 755 "$repo/native/foolfish/target/release/libbeaver_foolfish.so" "$out/linux-x86_64/libbeaver_foolfish.so"
install -D -m 755 "$repo/native/foolfish/target/release/durak-worker" "$out/linux-x86_64/durak-worker"
install -D -m 755 "$repo/native/foolfish/target/aarch64-linux-android/release/durak-worker" "$out/arm64-v8a/libdurak_foolfish.so"
readelf -hl "$out/arm64-v8a/libdurak_foolfish.so" > "$out/worker-elf.txt"
grep -Fq 'AArch64' "$out/worker-elf.txt"
grep -Fq '/system/bin/linker64' "$out/worker-elf.txt"
