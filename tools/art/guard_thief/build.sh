#!/usr/bin/env bash
# Author-only build. No vendor data or runtime compiler is shipped to the game.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
tier="${1:-far}"
target="${2:?usage: build.sh far|mid|high /absolute/output.glb}"
target="$(realpath -m "$target")"
case "$tier" in
 far) export RAINCOAT_MOBILE=far;;
 mid) export RAINCOAT_MOBILE=1;;
 high) export RAINCOAT_MOBILE=0;;
 *) exit 2;;
esac
SCULTA="${SCULTA:-sculta}"
BONEDRY="${BONEDRY:-bonedry}"
"${SCULTA}" --version | grep -Fx 'sculta 0.4.7'
"${BONEDRY}" --version | grep -Fx 'bonedry 0.2.0'
build_dir="$(mktemp -d)"
trap 'rm -rf -- "$build_dir"' EXIT
cd "$root"
if [ "$tier" = far ]; then
 python3 model.py "$build_dir/raincoat.sculta"
else
 python3 model.py "$build_dir/cut-base.sculta"
 "${SCULTA}" eval --strict --scene --out "$build_dir/own-cut-base.glb" "$build_dir/cut-base.sculta"
 python3 model.py "$build_dir/raincoat.sculta" "$build_dir/own-cut-base.glb"
fi
"${SCULTA}" eval --strict --scene --out "$build_dir/sculta.glb" "$build_dir/raincoat.sculta"
"${BONEDRY}" eval --strict --out "$build_dir/bind.glb" "$root/walk.bd"
python3 pack.py "$build_dir/sculta.glb" "$build_dir/bind.glb" "$target"
sha256sum "$target"
