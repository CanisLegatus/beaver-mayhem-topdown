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
cargo +1.94.0 build --locked --release --manifest-path "$manifest"
cargo +1.94.0 build --locked --release --manifest-path "$manifest" --target aarch64-linux-android
install -D -m 755 "$repo/native/foolfish/target/release/libbeaver_foolfish.so" "$out/linux-x86_64/libbeaver_foolfish.so"
install -D -m 755 "$repo/native/foolfish/target/aarch64-linux-android/release/libbeaver_foolfish.so" "$out/arm64-v8a/libbeaver_foolfish.so"
readelf -h "$out/arm64-v8a/libbeaver_foolfish.so" | grep 'AArch64'
readelf -Ws "$out/arm64-v8a/libbeaver_foolfish.so" | grep 'gdext_rust_init'
