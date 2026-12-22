#!/usr/bin/env bash
# Assemble a disposable read-only view of the existing imported game; never alter its project, assets, main or the player's save.
set -euo pipefail
A="$(cd "$(dirname "$0")" && pwd)";GAME="$(cd "${1:?actual imported Beaver Mayhem candidate incl. metro_platform_flow}" && pwd)"; : "${RUIN_MODELS:?real packed station near folder}" "${FACTION:?set real station artwork style}" "${MIXED_OUT:?new empty evidence folder}"
test -f "$GAME/scripts/transit/metro_platform_flow.gd" || exit 2
P="$(mktemp -d)";mkdir "$P/.godot" "$P/bm_station_review" "$P/test-user"
for name in project.godot assets scripts scenes tests native ui_concept.png ui_concept.png.import default_bus_layout.tres;do test ! -e "$GAME/$name" || ln -s "$GAME/$name" "$P/$name";done
ln -s "$GAME/.godot/imported" "$P/.godot/imported";cp "$GAME/.godot/global_script_class_cache.cfg" "$P/.godot/"
if test -f "$GAME/.godot/uid_cache.bin";then cp "$GAME/.godot/uid_cache.bin" "$P/.godot/";fi
for name in fixture hinged_leaf platform_props station_lighting material_bank section_visibility;do sed 's@res://@res://bm_station_review/@g' "$A/preview/$name.gd" >"$P/bm_station_review/$name.gd";done
cp "$A/mixed_benchmark.gd" "$P/bm_station_review/";mkdir -p "$MIXED_OUT";echo "$P" >"$MIXED_OUT/disposable-project.txt"
export XDG_DATA_HOME="$P/test-user";G="${GODOT:-godot}";OPTIONS=(--path "$P" --audio-driver Dummy --script res://bm_station_review/mixed_benchmark.gd)
if test "${NATIVE_MIXED:-0}" = 1;then OPTIONS+=(--display-driver x11 --rendering-method gl_compatibility --resolution 960x540 --disable-vsync);else OPTIONS+=(--headless --fixed-fps 60);fi
"$G" "${OPTIONS[@]}" -- --world-30x-metropolis --seed=60
