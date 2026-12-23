#!/usr/bin/env bash
# Run only in a developer checkout; no dependency or temporary input in the APK.
set -euo pipefail
tool="$(cd "$(dirname "$0")" && pwd)"; root="$(cd "$tool/../.." && pwd)"
export METRO_SOURCE="${METRO_SOURCE:-$root/tools/metro_passage_study}"
export SCULTA="${SCULTA:-$METRO_SOURCE/node_modules/.bin/sculta}" HULLYEAH="${HULLYEAH:-$METRO_SOURCE/node_modules/.bin/hullyeah}"
test -x "$SCULTA" && test -x "$HULLYEAH" || { echo "Install the project's locked metro_passage_study dependencies, or set SCULTA and HULLYEAH." >&2; exit 2; }
work="$(mktemp -d)"; trap 'rm -rf -- "$work"' EXIT
export STAGE="$work/src" OUT="$work/glb" METRO_LOD=near PYTHONDONTWRITEBYTECODE=1
python3 "$tool/sump.py"
"${GODOT:-godot}" --headless --path "$root" -s "$tool/bake_native.gd" -- "$OUT" res://assets/basement
