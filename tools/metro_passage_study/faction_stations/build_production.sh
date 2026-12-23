#!/usr/bin/env bash
# Reproducible, offline-at-runtime authoring workflow; use an empty external staging root.
set -euo pipefail
SOURCE="$(cd "$(dirname "$0")/../../.." && pwd)"; : "${GODOT:?Set absolute path to pinned Godot 4.7.2}" "${BM_METRO_STAGE:?Set empty external staging directory}"
if [[ -d "$BM_METRO_STAGE" && -n "$(ls -A "$BM_METRO_STAGE")" ]]; then echo "Choose an empty staging directory" >&2;exit 2;fi
mkdir -p "$BM_METRO_STAGE/tools" "$BM_METRO_STAGE/assets/metro/station_surfaces"; ROOT="$(cd "$BM_METRO_STAGE" && pwd)"
cp -r "$SOURCE/tools/metro_passage_study" "$ROOT/tools/"; cp "$SOURCE/assets/metro/station_surfaces/neutral.png" "$ROOT/assets/metro/station_surfaces/"
T="$ROOT/tools/metro_passage_study/faction_stations"; cd "$T/.."; npm ci --ignore-scripts --no-audit --no-fund
cd "$ROOT"; mkdir -p buildlogs source_stage; export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 SCULTA="$T/../node_modules/.bin/sculta" HULLYEAH="$T/../node_modules/.bin/hullyeah"
"$GODOT" --version | grep -q '^4\.7\.2\.' || { echo 'Wrong Godot version';exit 2; }
for s in beaver redneck spacex outcast neutral;do
 (if [[ $s == neutral ]];then export RUIN_STAGE="$ROOT/source_stage/neutral3"; bash "$T/build_neutral_annex.sh"; METRO_LOD=far bash "$T/build_neutral_annex.sh";else export RUIN_STAGE="$ROOT/source_stage/$s";bash "$T/build.sh" "$s";PACK_ONLY=1 METRO_LOD=far bash "$T/build.sh" "$s";fi;
 export RUIN_STAGE="$ROOT/extra_stage/$s" METRO_STAGING="$ROOT/extra_stage/$s" METRO_MODELS="$ROOT/extra_stage/$s/near" CRAFT_BAYS=1; mkdir -p "$RUIN_STAGE";python3 "$T/production_variants.py" "$s" interchange_west;python3 "$T/production_extra.py" "$s";orig="$ROOT/source_stage/$s";[[ $s != neutral ]]||orig="$ROOT/source_stage/neutral3";python3 "$T/production_shell.py" "$s" "$orig";bash "$T/pack_production.sh" "$s") >"$ROOT/buildlogs/$s.log" 2>&1 || { tail -60 "$ROOT/buildlogs/$s.log";exit 1; }
done
mkdir -p "$ROOT/assets/metro/production/spacex"
cp "$SOURCE/assets/metro/production/spacex/transfer_wayfinding.tres" "$ROOT/assets/metro/production/spacex/"
cat > "$ROOT/project.godot" <<'EOF'
config_version=5
[application]
config/name="BM approved station native export"
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
EOF
"$GODOT" --headless --path "$ROOT" --script "$T/bake_native.gd" -- "$ROOT/packed" | tee "$ROOT/buildlogs/bake.log"
"$GODOT" --headless --path "$ROOT" --script "$T/verify_native.gd" | tee "$ROOT/buildlogs/verify.log"
echo "Finished native station catalog: $ROOT/assets/metro/production"
