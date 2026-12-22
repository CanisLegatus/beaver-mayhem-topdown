#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
npm ci --ignore-scripts --no-audit --no-fund
export SCULTA="$PWD/node_modules/.bin/sculta"
export METRO_STAGING="$(mktemp -d)"
export METRO_MODELS="$PWD/preview/models"
for style in beaver redneck spacex outcast neutral; do
  for route in bridge interchange city; do python3 author.py "$style" "$route"; done
done
export HULLYEAH="$PWD/node_modules/.bin/hullyeah"
[ "$(find "$METRO_STAGING" -maxdepth 1 -name '*_batches.txt' | wc -l)" = 15 ]
METRO_LOD=master python3 pack.py
if [[ "${MOBILE_LODS:-0}" = "1" ]]; then
 for lod in near far; do
  METRO_LOD="$lod" METRO_MODELS="$PWD/preview/models-$lod" python3 pack.py
 done
fi
