#!/usr/bin/env bash
# For an isolated editor checkout. Does not install dependencies, export Android, or push.
# Uses npm ci in tools/metro_passage_study if build dependencies not already installed.
set -euo pipefail
tool="$(cd "$(dirname "$0")" && pwd)"; root="$(cd "$tool/../.." && pwd)"
export METRO_SOURCE="${METRO_SOURCE:-$root/tools/metro_passage_study}"
export SCULTA="${SCULTA:-$METRO_SOURCE/node_modules/.bin/sculta}" HULLYEAH="${HULLYEAH:-$METRO_SOURCE/node_modules/.bin/hullyeah}"
godot="${GODOT:-godot}"; export METRO_LOD=near
test -x "$SCULTA" && test -x "$HULLYEAH" || { echo "Install tools/metro_passage_study's locked dependencies (npm ci), or set SCULTA and HULLYEAH paths." >&2; exit 2; }
work="$(mktemp -d)"; trap 'rm -rf -- "$work"' EXIT
export STAGE="$work/src" OUT="$work/glb" PYTHONDONTWRITEBYTECODE=1
python3 "$tool/author.py"
"$godot" --headless --path "$root" -s "$tool/pack_shared.gd" -- "$OUT" res://assets/interior_craft
