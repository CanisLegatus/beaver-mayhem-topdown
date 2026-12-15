#!/usr/bin/env bash
set -euo pipefail
out="${1:-builds/go/katago}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
cache="${KATAGO_DOWNLOADS:-$out/.downloads}"
mkdir -p "$cache"
fetch(){
 local dir="$1" name="$2" sha="$3" url="$4"
 if [[ ! -f "$dir/$name" ]] || ! printf '%s  %s\n' "$sha" "$dir/$name" | sha256sum --check --status; then
  curl --retry 3 --max-time 180 -fsSL "$url" -o "$dir/$name.part"
  printf '%s  %s\n' "$sha" "$dir/$name.part" | sha256sum --check
  mv "$dir/$name.part" "$dir/$name"
 fi
}
fetch "$cache" engine.zip a98c0a2d8f76fcf06722b7fb789b47df2b21dd2255e72c62735f88ddcbd90bc5 \
 https://github.com/lightvector/KataGo/releases/download/v1.18.0/katago-v1.18.0-eigenavx2-linux-x64.zip
fetch "$out" main.txt.gz 48d6754de3c4754f95bf6a5ca40957a49e5e915aaaeede133a17b9ccf8fa5fcb \
 https://media.katagotraining.org/uploaded/networks/models/kata1/kata1-b6c96-s175395328-d26788732.txt.gz
fetch "$out" human.bin.gz 637746e44f0efe00ad1245a50aa9bbf0716efe364c43965ead97bd6835d84ab5 \
 https://github.com/lightvector/KataGo/releases/download/v1.15.0/b18c384nbt-humanv0.bin.gz
bundle="$(mktemp -d "$cache/extract.XXXXXX")"
trap 'rm -rf -- "$bundle"' EXIT
unzip -qp "$cache/engine.zip" katago >"$bundle/katago.AppImage"
chmod +x "$bundle/katago.AppImage"
(cd "$bundle"; ./katago.AppImage --appimage-extract >/dev/null)
rm -rf -- "$out/squashfs-root"
mv "$bundle/squashfs-root" "$out/"
cat >"$out/katago" <<'WRAPPER'
#!/bin/sh
set -eu
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
exec "$here/squashfs-root/AppRun" "$@"
WRAPPER
chmod +x "$out/katago"
curl --retry 2 -fsSL https://raw.githubusercontent.com/lightvector/KataGo/v1.18.0/LICENSE -o "$out/LICENSE-KataGo.txt"
"$out/katago" version
