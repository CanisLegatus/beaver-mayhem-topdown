#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-$HOME/.local/bin/godot}"
mkdir -p builds/qa
"$GODOT_BIN" --headless --editor --path . --quit > builds/qa/import.log 2>&1
for check in input_regression phase1 run reachability streaming playthrough; do
  args=()
  if [[ "$check" == streaming || "$check" == playthrough ]]; then args=(--fixed-fps 60); fi
  "$GODOT_BIN" --headless --path . "${args[@]}" --script "tests/$check.gd" > "builds/qa/$check.log" 2>&1
  if rg -n 'SCRIPT ERROR|ERROR:|FAIL ' "builds/qa/$check.log"; then exit 1; fi
  tail -n 2 "builds/qa/$check.log"
done
