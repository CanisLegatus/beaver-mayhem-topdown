#!/usr/bin/env bash
set -euo pipefail
dest=${1:?directory for packaged models required}
mkdir -p "$dest"
place(){
 local path="$dest/$1" hash="$2" url="$3"
 if [[ ! -f "$path" ]] || ! printf '%s  %s\n' "$hash" "$path" | sha256sum -c --status; then
  curl -fLsS --retry 3 "$url" -o "$path.part"
  printf '%s  %s\n' "$hash" "$path.part" | sha256sum -c
  mv "$path.part" "$path"
 fi
}
place main.txt.gz 48d6754de3c4754f95bf6a5ca40957a49e5e915aaaeede133a17b9ccf8fa5fcb \
  https://media.katagotraining.org/uploaded/networks/models/kata1/kata1-b6c96-s175395328-d26788732.txt.gz
place human.bin.gz 637746e44f0efe00ad1245a50aa9bbf0716efe364c43965ead97bd6835d84ab5 \
  https://github.com/lightvector/KataGo/releases/download/v1.15.0/b18c384nbt-humanv0.bin.gz
curl -fLsS --retry 3 https://katagotraining.org/network_license/ -o "$dest/LICENSE-KataGo-Networks.html"
cat > "$dest/MODELS.txt" <<'NOTICE'
KataGo network from the kata1 public training run:
https://katagotraining.org/networks/
kata1-b6c96-s175395328-d26788732.txt.gz
KataGo Human SL model b18c384nbt-humanv0.bin.gz:
https://github.com/lightvector/KataGo/releases/tag/v1.15.0
Use the original publisher's attribution and licensing notices.
NOTICE
