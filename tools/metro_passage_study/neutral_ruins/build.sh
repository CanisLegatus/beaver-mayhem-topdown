#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"; ROOT="$(cd .. && pwd)"; export RUIN_STAGE="${RUIN_STAGE:-$(mktemp -d)}"
export SCULTA="${SCULTA:-$ROOT/node_modules/.bin/sculta}" HULLYEAH="${HULLYEAH:-$ROOT/node_modules/.bin/hullyeah}"
if ! test -x "$SCULTA" || ! test -x "$HULLYEAH"; then (cd "$ROOT" && npm ci --ignore-scripts --no-audit --no-fund); fi
modelroot="${V3_MODELS:-$ROOT/preview/models-near}"
# Rebuild only the neutral donor paths when the isolated host has no art binaries.
if ! test -f "$modelroot/neutral_city.glb"; then
 export METRO_STAGING="$RUIN_STAGE/base-batches" METRO_MODELS="$RUIN_STAGE/base-models";mkdir -p "$METRO_STAGING" "$METRO_MODELS"
 for p in bridge interchange city; do python3 "$ROOT/author.py" neutral "$p"; done
 METRO_LOD="${METRO_LOD:-near}" python3 "$ROOT/pack.py";modelroot="$METRO_MODELS"
fi
export METRO_LOD="${METRO_LOD:-near}" V3_MODELS="$modelroot" RUIN_OUT="${RUIN_OUT:-$RUIN_STAGE/$METRO_LOD}"
python3 author_ruins.py; python3 finish.py
