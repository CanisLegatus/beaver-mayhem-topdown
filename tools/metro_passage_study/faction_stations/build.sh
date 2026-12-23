#!/usr/bin/env bash
# Outputs only the model candidate, outside the installed game.
set -euo pipefail
cd "$(dirname "$0")"; ROOT="$(cd .. && pwd)"; ST="${1:?beaver, redneck, spacex, outcast}"
case "$ST" in beaver|redneck|spacex|outcast);;*) exit 2;;esac
export SCULTA="${SCULTA:-$ROOT/node_modules/.bin/sculta}" HULLYEAH="${HULLYEAH:-$ROOT/node_modules/.bin/hullyeah}"
if ! test -x "$SCULTA" || ! test -x "$HULLYEAH"; then (cd "$ROOT" && npm ci --ignore-scripts --no-audit --no-fund); fi
export RUIN_STAGE="${RUIN_STAGE:-$(mktemp -d)}"; mkdir -p "$RUIN_STAGE"
export METRO_STAGING="$RUIN_STAGE" METRO_LOD="${METRO_LOD:-near}" CRAFT_BAYS=1
export RUIN_OUT="${RUIN_OUT:-$RUIN_STAGE/$METRO_LOD}" METRO_MODELS="$RUIN_STAGE/$METRO_LOD"
if [ "${PACK_ONLY:-0}" != 1 ]; then
 python3 station.py "$ST"
 python3 gallery_joint.py "$ST"
 for p in bridge interchange city; do python3 "$ROOT/author.py" "$ST" "$p"; done
fi
python3 pack_faction.py "$ST"; python3 views.py "$ST" "$RUIN_STAGE/views.json"
echo "Preview: FACTION=$ST RUIN_MODELS=$RUIN_OUT godot --path $PWD/preview"
