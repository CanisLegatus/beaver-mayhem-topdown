#!/usr/bin/env bash
# Runs only for the isolated Guard Shift Lab package. No game phone/save interaction.
set -euo pipefail
project=${1:?pass the archived project directory}
engine=${GODOT_TEST_BIN:-godot}
logs=$(mktemp -d)
check() {
  local name=$1 marker=$2
  shift 2
  timeout 260 "$engine" --headless --audio-driver Dummy --max-fps 60 --path "$project" -s "res://tests/$name.gd" "$@" 2>&1 | tee "$logs/$name.log"
  grep -Fq "$marker" "$logs/$name.log"
  if grep -Eq 'SCRIPT ERROR|Parse Error|^ERROR:|^FAIL( |:)' "$logs/$name.log"; then return 1; fi
}
check guard_night '0 failures'
check guard_chase_cast 'same=true returned=true'
check guard_blender_g3_neck "Blender G3 DIRECT neck geometry acceptance: 0 threshold breaches"
check check_skinned_paws "tolerance breaches: 0"
check zhuchka_release_face "26/26" -- --require-g3-direct
check guard_thief_sack "Guard pickup 255 checks, 0 failures"
check guard_kettle_batch '11/11'
check guard_cozy_integration '0 failures'
check guard_lab_entry 'feature=false'
check guard_lab_entry 'feature=true' -- --guard-shift-lab-proof
check guard_yard_3d_stage '0 failures'
check guard_drink_sound '0 failures'
check guard_night_ui '0 failures'
check guard_durak_turn_resume '4/4'
check guard_durak_source "feature=false]: 1/1"
check guard_durak_source "feature=true]: 15/15" -- --guard-shift-lab-proof
check zhuchka_guard_runtime 'Zhuchka guard runtime:'
check guard_shift_foley 'failures=0'
check jobs_guard_sound 'GUARD SOUND '

