#!/usr/bin/env bash
# Release-candidate verification only. No signing, export, tag or upload.
set -euo pipefail
cd "$(dirname "$0")/.."
export GODOT_BIN="${GODOT_BIN:-$(command -v godot)}"
mkdir -p builds/qa
temp="$(mktemp -d "$PWD/builds/qa/local.XXXXXX")"
export XDG_DATA_HOME="$temp/data" XDG_CONFIG_HOME="$temp/config" XDG_CACHE_HOME="$temp/cache"
city='civic_dispatch_drive civic_precinct_apron civic_precinct_roundtrip civic_door_call civic_touch civic_law_recovery_playthrough civic_jobs_playthrough civic_walk_observation local_civic_crowd surface_bus_home interiors_transit_home'
metro='metro_station_journey metro_passengers metro_cabin metro_cabin_paced metro_map_transfer metro_return metro_pa transit_audio'
jobs='jobs_launch jobs_manuals jobs_guide_pause jobs_test jobs_bakery_input jobs_guard_interior guard_night_ui guard_lifecycle guard_payroll jobs_guard_sound jobs_testwalk jobs_badge_clock_probe jobs_courier_navigation jobs_teststore jobs_testretan jobs_sokoban jobs_sokoban_release_path jobs_city_boundary'
kitchen='kitchen_sim kitchen_touch kitchen_home kitchen_pancakes kitchen_soup kitchen_recovery kitchen_pc'
export CHECKS="${FAMILY_CHECKS:-$city $metro $jobs $kitchen}"
bash tools/check.sh
