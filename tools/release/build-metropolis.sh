#!/usr/bin/env bash
set -euo pipefail
out="$(mkdir -p "${1:-dist}" && realpath "${1:-dist}")"
repo="$(git rev-parse --show-toplevel)"
commit="$(git -C "$repo" rev-parse HEAD)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
umask 077
qa_mode="${BEAVER_QA_MODE:-full}"
case "$qa_mode" in smoke|full) ;; *) echo "Invalid BEAVER_QA_MODE: $qa_mode" >&2; exit 2 ;; esac
printf '%s\n' "$qa_mode" > "$out/QA_MODE.txt"
echo "QA profile: $qa_mode"
package='org.canislegatus.beavermayhem.world30.metropolis.v4'
apk='beaver-mayhem-metropolis-v4-arm64.apk'
stockfish_source='stockfish-19-source.tar.gz'
strategy_source='strategy-native-source.zip'
# Do not mix provenance from previous output directories.
[[ ! -e "$out/$strategy_source" ]] || { echo 'Use a fresh output directory for strategy source.' >&2; exit 1; }
: "${ANDROID_HOME:?}" "${JAVA_HOME:?}" "${GODOT_TEMPLATES_HOME:?}"
tool="$ANDROID_HOME/build-tools/35.0.1"
ndk="${ANDROID_NDK_HOME:-$ANDROID_HOME/ndk/28.2.13676358}"
if [[ -n "${BEAVER_MAYHEM_SIGNING_BUNDLE:-}" ]]; then
  printf '%s' "$BEAVER_MAYHEM_SIGNING_BUNDLE" | env -u BEAVER_MAYHEM_SIGNING_BUNDLE python3 -c '
import base64, json, pathlib, sys
target = pathlib.Path(sys.argv[1])
data = json.load(sys.stdin)
target.joinpath("key.p12").write_bytes(base64.b64decode(data["keystore"], validate=True))
for key, value in (("password", data["password"]), ("key_password", data.get("key_password", data["password"])), ("alias", data["alias"])):
    if not value or "\n" in value or "\r" in value:
        raise SystemExit("Invalid signing bundle field")
    target.joinpath(key).write_text(value + "\n")
' "$tmp"
  printf '%s\n' registered > "$out/SIGNING.txt"
else
  # Same isolated-channel policy as the shipped ×30 build; not an update to another package.
  openssl rand -hex 32 > "$tmp/password"
  cp "$tmp/password" "$tmp/key_password"
  printf '%s\n' beaver-metropolis-v4 > "$tmp/alias"
  keytool -genkeypair -storetype PKCS12 -keystore "$tmp/key.p12" -storepass:file "$tmp/password" \
    -keypass:file "$tmp/key_password" -alias beaver-metropolis-v4 -keyalg RSA -keysize 2048 -validity 3650 \
    -dname 'CN=Beaver Mayhem Metropolis V4'
  printf '%s\n' standalone > "$out/SIGNING.txt"
fi
unset BEAVER_MAYHEM_SIGNING_BUNDLE
mkdir -p "$tmp/project" "$tmp/config/godot" "$tmp/cache" "$tmp/data/godot"
ln -s "$(realpath "$GODOT_TEMPLATES_HOME")" "$tmp/data/godot/export_templates"
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
(cd "$repo" && git archive "$commit") | tar -xf - -C "$tmp/project"
project="$tmp/project"
python3 "$project/tools/release/release-identity.py" --root "$project" --commit "$commit" > "$tmp/RELEASE.json"
release_version="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$tmp/RELEASE.json")"
release_code="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["android_code"])' "$tmp/RELEASE.json")"
: "${BEAVER_FOOLFISH_BIN_DIR:?provide both locked FoolFish native binaries}"
if [[ "${BEAVER_REQUIRE_NEW_ZHUCHKA:-0}" == 1 ]]; then
  test -s "$project/tests/zhuchka_release_face.gd" || { echo 'Missing new Zhuchka gameplay acceptance test.' >&2; exit 1; }
fi
features='district_world_preview,world_30x_metropolis'
zhuchka_proof_args=()
if [[ "${BEAVER_GUARD_SHIFT_LAB:-0}" == 1 ]]; then
  package="$package.lab"
  features="$features,guard_shift_lab"
  apk='beaver-guard-shift-lab-arm64.apk'
  zhuchka_proof_args=(-- --require-g3-direct)
  # Only mutate the disposable git-archive copy of this exact preset.
  sed -i -e 's/^custom_features="district_world_preview,world_30x_metropolis"$/custom_features="district_world_preview,world_30x_metropolis,guard_shift_lab"/' \
    -e 's|^package/unique_name="org\.canislegatus\.beavermayhem\.world30\.metropolis\.v4"$|package/unique_name="org.canislegatus.beavermayhem.world30.metropolis.v4.lab"|' \
    -e 's|^package/name="Beaver Mayhem: Metropolis V4"$|package/name="Guard Shift Lab"|' "$project/export_presets.cfg"
  grep -Fxq 'package/name="Guard Shift Lab"' "$project/export_presets.cfg"
fi
grep -Fxq "custom_features=\"$features\"" "$project/export_presets.cfg"
grep -Fxq "package/unique_name=\"$package\"" "$project/export_presets.cfg"
sed -i 's|^package/signed=.*|package/signed=false|' "$project/export_presets.cfg"
cat > "$tmp/config/godot/editor_settings-4.7.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
SETTINGS
export STOCKFISH_ARCHIVE_CACHE="$tmp/stockfish-cache"
export KATAGO_DOWNLOADS="$tmp/katago-cache"
export KATAGO_DIR="$tmp/katago"
bash "$project/tools/go/prepare-katago.sh" "$KATAGO_DIR"
bash "$project/tools/go/prepare-katago-models.sh" "$KATAGO_DIR"
bash "$project/tools/chess/stockfish-source.sh" "$out/$stockfish_source"
mkdir -p "$project/assets/go-katago"
cp "$KATAGO_DIR"/{main.txt.gz,human.bin.gz,MODELS.txt,LICENSE-KataGo-Networks.html} "$project/assets/go-katago/"
godot --headless --path "$project" -e --import >"$tmp/import.log" 2>&1 || { cat "$tmp/import.log"; exit 1; }
if grep -Eq 'SCRIPT ERROR|Parse Error' "$tmp/import.log"; then cat "$tmp/import.log"; exit 1; fi
install -D -m 755 "$BEAVER_FOOLFISH_BIN_DIR/linux-x86_64/libbeaver_foolfish.so" "$project/native/foolfish/bin/linux-x86_64/libbeaver_foolfish.so"
cp "$project/native/foolfish/beaver_foolfish.gdextension.in" "$project/native/foolfish/beaver_foolfish.gdextension"
mkdir -p "$project/.godot"
{ if test -f "$project/.godot/extension_list.cfg"; then cat "$project/.godot/extension_list.cfg"; fi; printf '%s\n' res://native/foolfish/beaver_foolfish.gdextension; } | sort -u > "$tmp/runtime-extensions.cfg"
cp "$tmp/runtime-extensions.cfg" "$project/.godot/extension_list.cfg"
check() {
  local name="$1" log="$2"; shift 2
  timeout 300 godot --headless --max-fps 30 --path "$project" -s "tests/$name.gd" "$@" 2>&1 | tee "$log"
  if grep -Eq 'FAILED|^FAIL |SCRIPT ERROR' "$log"; then echo 'Game smoke did not pass.' >&2; return 1; fi
}
# Verify the actual main menu against the same metadata used for APK and publication.
BEAVER_RELEASE_IDENTITY="$tmp/RELEASE.json" check release_identity "$tmp/release-identity.log"
grep -Fq 'Release identity OK:' "$tmp/release-identity.log"
# Use the exact shipped base pack. Rebuild only the two overlays from this commit.
mkdir -p "$project/assets/world30"
if [[ -n "${METROPOLIS_WORLD_BASE:-}" ]]; then
  cp "$METROPOLIS_WORLD_BASE" "$project/assets/world30/world.bmw"
else
  previous='https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/download/v0.21.0-world30x-preview.1/beaver-mayhem-world-30x-experiment-arm64.apk'
  curl -fLsS --retry 3 "$previous" -o "$tmp/released.apk"
  printf '%s  %s\n' b15fb00786fbec7bed59a7b64904065af0c3feb29a8ab38952f4f4dfb018fe95 "$tmp/released.apk" | sha256sum -c
  mapfile -t baked_entries < <(unzip -Z1 "$tmp/released.apk" | grep -E '^assets/(.*/)?world30/world\.bmw$')
  [[ ${#baked_entries[@]} == 1 ]]
  unzip -p "$tmp/released.apk" "${baked_entries[0]}" > "$project/assets/world30/world.bmw"
fi
printf '%s  %s\n' 5229ce146560aa945b6fc23d32c2fc5ec6d7672b47981715de2cd4ff87409773 "$project/assets/world30/world.bmw" | sha256sum -c
export WORLD30_ISOLATED_QA=1
for baker in bake_metropolis bake_frontier_transit; do
  timeout 300 godot --headless --path "$project" --script "res://tools/$baker.gd" 2>&1 | tee "$tmp/$baker.log"
  if grep -Eq 'SCRIPT ERROR|^ERROR:' "$tmp/$baker.log"; then exit 1; fi
done
# Fail early if off-tree cabin construction or the accepted dog face breaks.
if [[ -f "$project/tests/zhuchka_release_face.gd" ]]; then
  check zhuchka_release_face "$tmp/zhuchka-release-face.log" "${zhuchka_proof_args[@]}"
fi
if [[ "$qa_mode" == full ]]; then
check metropolis_frontier_roads "$tmp/roads.log"
DISTRICT_V7_METRICS="$tmp/district-identity-v7.csv" check district_identity "$tmp/district-identity-v7.log"
grep -Eq "^V7_ASSERT ([0-9]+)/\1 people=41552" "$tmp/district-identity-v7.log"
# Northern Harbor real-world, port, maritime and content checks. Use actual
# wall-time pacing, no rendering/capture or timing thresholds on CI hosts.
harbor_check() {
  local name="$1" log="$tmp/harbor-$1.log"; shift
  local stage="$tmp/harbor-$name"
  mkdir -p "$stage/data" "$stage/config" "$stage/cache"
  XDG_DATA_HOME="$stage/data" XDG_CONFIG_HOME="$stage/config" XDG_CACHE_HOME="$stage/cache" \
    timeout 300 godot --headless --max-fps 30 --path "$project" -s "tests/$name.gd" "$@" 2>&1 | tee "$log"
  if grep -Eq '^ERROR:|^SCRIPT ERROR|Parse Error|^FAIL( |:)' "$log"; then return 1; fi
}
for name in north_coast north_coast_roads port_hub_preview port_waterfront_redesign port_exterior_entry port_enclave_runtime tidefolk_visual port_navigation_book maritime_audio maritime_navigation maritime_berth_collision maritime_market_bridge maritime_streaming maritime_offshore; do
  harbor_check "$name"
done
harbor_check north_coast_live -- --north-coast-preview
harbor_check north_harbor_handoff -- --north-coast-preview
for test_name in metropolis_parking metropolis_frontier_transit metropolis_personal_car metropolis_residence recovered_metropolis_hq_death metropolis_recovered_hotfix metropolis_metro_explorer; do
  check "$test_name" "$tmp/$test_name.log" -- --world-30x-metropolis --seed=60
done
# New story, equipment and full living-metro runtime acceptance on the exact packaged tree.
mkdir -p "$tmp/neighborhood-save-data" "$tmp/neighborhood-save-conf"
XDG_DATA_HOME="$tmp/neighborhood-save-data" XDG_CONFIG_HOME="$tmp/neighborhood-save-conf" \
 check neighborhood_save_campaign "$tmp/neighborhood-save.log" -- --world-30x-metropolis
check compact_dash "$tmp/compact-dash.log" -- --world-30x-metropolis
check district_story_contract "$tmp/district-story-contract.log"
check district_story_gameplay "$tmp/district-story-gameplay.log" -- --world-30x-metropolis --seed=60
# Validate the standard launcher as one of four real inventory slots, including legacy recovery.
for test_name in equipment_loadout field_relics field_relic_physics; do
  check "$test_name" "$tmp/$test_name.log"
done
timeout 300 godot --headless --fixed-fps 60 --path "$project" -s tests/field_relic_journey.gd -- --world-30x-metropolis 2>&1 | tee "$tmp/field-relic-journey.log"
if grep -Eq '^SCRIPT ERROR|^ERROR:|^FAIL ' "$tmp/field-relic-journey.log"; then exit 1; fi
mkdir -p "$tmp/equipment-test-data" "$tmp/equipment-test-config" "$tmp/equipment-test-cache"
XDG_DATA_HOME="$tmp/equipment-test-data" XDG_CONFIG_HOME="$tmp/equipment-test-config" XDG_CACHE_HOME="$tmp/equipment-test-cache" \
  check equipment_field "$tmp/equipment-field.log" -- --isolated-save-probe --world-30x-metropolis
for style in beaver redneck spacex outcast neutral; do
  check metro_authored_runtime "$tmp/metro-authored-$style.log" -- --world-30x-metropolis --seed=60 "style=$style"
  grep -q '49 checks, 0 failures' "$tmp/metro-authored-$style.log"
done
check civilian_crowd_profiles "$tmp/civilian-crowds.log"
check guard_yard_3d_stage "$tmp/guard-yard.log"
for test_name in guard_chase_voice guard_salt_public public_test_shift_entry guard_cozy_integration guard_weather_revision guard_attention_repair guard_kettle_batch guard_drip_coffee guard_solitaire_readability guard_power_audio guard_dark_yard guard_shift_startup_warm guard_durak_stakes guard_night; do
  check "$test_name" "$tmp/$test_name.log"
done
check guard_free_look "$tmp/guard-free-look.log"
# Deterministic active gameplay simulation clock, not a rendering FPS cap.
# Retain the full physical walk at normal and low presentation cadences.
check_fixed() {
  local name="$1" log="$2" clock="$3"; shift 3
  timeout 300 godot --headless --fixed-fps "$clock" --path "$project" -s "tests/$name.gd" "$@" 2>&1 | tee "$log"
  if grep -Eq 'FAILED|^FAIL |SCRIPT ERROR' "$log"; then echo 'Game smoke did not pass.' >&2; return 1; fi
}
check_fixed guard_checkin_runtime "$tmp/guard-checkin-runtime.log" 60
check_fixed guard_checkout_rules_r9 "$tmp/guard-checkout-rules-r9.log" 60
check_fixed guard_checkout_runtime_r9 "$tmp/guard-checkout-runtime-r9.log" 60
check_fixed guard_checkout_persistence_r9 "$tmp/guard-checkout-persistence-r9.log" 60 -- --world-30x-metropolis --seed=60
check_fixed guard_hud_runtime_r9 "$tmp/guard-hud-runtime-r9.log" 60
check_fixed guard_environment_r9 "$tmp/guard-environment-r9.log" 60
check_fixed guard_dog_cards_r8 "$tmp/guard-dog-cards-r8.log" 30
check_fixed guard_walk_runtime "$tmp/guard-walk-runtime-60.log" 60
check_fixed guard_repair_return_r29 "$tmp/guard-repair-return-r29-60.log" 60
check_fixed guard_repair_return_r29 "$tmp/guard-repair-return-r29-30.log" 30
check_fixed guard_flashlight_r29 "$tmp/guard-flashlight-r29.log" 60
check_fixed guard_flashlight_ledger_r29 "$tmp/guard-flashlight-ledger-r29.log" 60
check_fixed guard_night_light_r29 "$tmp/guard-night-light-r29.log" 60
check_fixed guard_walk_runtime "$tmp/guard-walk-runtime-12.log" 12
check guard_space_runtime "$tmp/guard-space-runtime.log"
check_fixed world_metro_economy_budget "$tmp/world-metro-economy-budget.log" 60 -- --world-30x-metropolis --seed=60
check_fixed frontier_exit_war_runtime "$tmp/frontier-exit-war-runtime.log" 60 -- --world-30x-metropolis --seed=60
check_fixed loader_retained_ui "$tmp/loader-retained-ui.log" 60 -- --world-30x-metropolis --seed=60
check_fixed world_hud_layout_budget "$tmp/world-hud-layout-budget.log" 60 -- --world-30x-metropolis --seed=60
check_fixed metro_hud_profile "$tmp/metro-hud-profile.log" 60 -- --world-30x-metropolis --seed=60
check_fixed guard_atmosphere_acceptance "$tmp/guard-atmosphere.log" 30
check digger_voxel_core "$tmp/digger-voxel.log"
check_fixed digger_runtime "$tmp/digger-runtime.log" 30
check_fixed digger_deep_runtime "$tmp/digger-deep-runtime.log" 30
check_fixed digger_descending_runtime "$tmp/digger-descending-runtime.log" 30
check digger_quarry_economy "$tmp/digger-quarry-economy.log"
check_fixed digger_excavator_r8 "$tmp/digger-excavator-r8.log" 60
check_fixed digger_quarry_entry "$tmp/digger-quarry-entry.log" 30 -- digger_seed=24681
check_fixed digger_quarry_service "$tmp/digger-quarry-service.log" 30 -- digger_seed=24681
check_fixed digger_zhuchka_r8 "$tmp/digger-zhuchka-r8.log" 30 -- digger_seed=24681
check_fixed fashion_model "$tmp/fashion-model.log" 30
check_fixed fashion_runtime "$tmp/fashion-runtime.log" 30
check_fixed fashion_walkthrough "$tmp/fashion-walkthrough.log" 30
check_fixed fashion_touch_rounds "$tmp/fashion-touch-rounds.log" 30
check_fixed fashion_venue_mesh "$tmp/fashion-venue-mesh.log" 30
check_fixed fashion_audience_runtime "$tmp/fashion-audience-runtime.log" 30
check_fixed fashion_audience_contact "$tmp/fashion-audience-contact.log" 30
check guard_shift_rhythm "$tmp/guard-shift-rhythm.log"
check guard_courier_runtime "$tmp/guard-courier-full.log" -- --brief full
check guard_courier_runtime "$tmp/guard-courier-claim.log" -- --brief claim
check ambient_dialogue_preview "$tmp/ambient-dialogue.log" -- --world-30x-metropolis --seed=60
check classic_log_playthrough "$tmp/classic-log.log" -- --world-30x-metropolis --seed=60
check metro_tunnel_preview "$tmp/metro-tunnel.log" -- --world-30x-metropolis --seed=60 style=spacex
for test_name in home_cutaway_3d jobs_guard_interior guard_drink_sound guard_shift_foley guard_durak_stage guard_supply guard_radio_wave guard_thief_sack; do
  check "$test_name" "$tmp/$test_name.log"
done
# New 0.23 gameplay gates, each with a fresh save sandbox.
preview_check() {
  local name="$1" suffix="$2"; shift 2
  local stage="$tmp/preview-$suffix"
  mkdir -p "$stage/data" "$stage/config" "$stage/cache"
  # The QTE uses a real monotonic opening-tap guard and simulation expiry.
  local -a clock=(--fixed-fps 60)
  if [[ "$name" == house_access_preview || "$name" == vehicle_camera_live || "$name" == basement_labyrinth_preview || "$name" == atlas_hidden_work ]]; then clock=(--max-fps 60); fi
  XDG_DATA_HOME="$stage/data" XDG_CONFIG_HOME="$stage/config" XDG_CACHE_HOME="$stage/cache" \
    timeout 300 godot --headless "${clock[@]}" --path "$project" -s "tests/$name.gd" "$@" 2>&1 | tee "$stage/check.log"
  if grep -Eq 'FAILED|^FAIL[: ]|SCRIPT ERROR|Parse Error' "$stage/check.log"; then return 1; fi
}
# Product gates: real routes and data, no synthetic screenshots or fake RPG counters.
for test_name in dossier_inventory dossier_factions character_dossier guard_fur_settings service_menu_overlay strategy_news_locale; do
  preview_check "$test_name" "menu-$test_name"
done
preview_check graphics_settings menu-graphics
preview_check dossier_integration menu-navigation -- --gallery
preview_check dossier_metropolis menu-physical-authority -- --world-30x-metropolis --seed=60
preview_check dialogue_conversation_contract dialogue-contract
preview_check dialogue_authored_cast dialogue-cast -- --world-30x-metropolis --seed=60
preview_check job_navigation job-navigation -- --world-30x-metropolis --seed=60
preview_check jobs_guard_interior map-v7-real-guard -- --world-30x-metropolis
preview_check atlas_hidden_work map-v7-close -- --world-30x-metropolis
preview_check station_actor_directional metro-art-direction
# 0.24.4: verify all authored gait cells and natural movement in the real metropolises.
preview_check octant_roster character-gait-roster -- --require-full
preview_check octant_runtime character-gait-metro -- --world-30x-metropolis --seed=60 --metro-stop=metro:zone-4-2
preview_check guard_manual_draw guard-manual
preview_check road_dynamics_metrics road-dynamics
preview_check road_contact_metrics road-contact
preview_check hero_directional hero-directions -- --world-30x-metropolis --seed=60
preview_check metro_wanted_response metro-wanted -- --world-30x-metropolis --seed=60
preview_check unified_3d unified-3d -- --world-30x-metropolis --seed=60
preview_check driving_axle_preview axle
preview_check civilian_ride_service service -- --world-30x-metropolis --seed=60
preview_check civilian_ride_preview civilian -- --world-30x-metropolis --seed=60
preview_check station_pursuit_preview station -- --world-30x-metropolis --seed=60 --check-save
preview_check station_pursuit_ride_preview train -- --world-30x-metropolis --seed=60
preview_check house_access_preview house -- --world-30x-metropolis --seed=60 officer-probe
preview_check police_siren_indoor siren -- --world-30x-metropolis --seed=60
preview_check outcast_camp_lifecycle camps
preview_check outcast_camp_runtime camp-runtime -- --world-30x-metropolis
preview_check observation_repeated_visits repeat-station -- --world-30x-metropolis --seed=60
preview_check civic_reinforcement_regression civic-reserves -- --world-30x-metropolis --seed=60
preview_check faction_combat_regression faction-combat -- --world-30x-metropolis --seed=60
preview_check shared_hero_locomotion hero-locomotion -- --world-30x-metropolis --seed=60
preview_check metro_feedback_preview metro-combat-feedback -- --world-30x-metropolis --seed=60 style=beaver
preview_check metro_feedback_preview metro-combat-civilians -- --world-30x-metropolis --seed=60 style=beaver --check-civilians
preview_check metro_feedback_preview metro-combat-miss -- --world-30x-metropolis --seed=60 style=beaver --check-miss
preview_check metro_feedback_preview metro-combat-backup -- --world-30x-metropolis --seed=60 style=beaver --check-backup
preview_check metro_feedback_preview metro-combat-spacex -- --world-30x-metropolis --seed=60 style=spacex --check-classes
preview_check metro_feedback_preview metro-combat-lumberjack -- --world-30x-metropolis --seed=60 style=redneck --check-classes
# 0.24.2: shared 3-D controls, authored kitchen, actual powered guard yard,
# procedural maze and a continuous streaming route, on the same release tree.
preview_check vehicle_camera camera-dynamic -- --world-30x-metropolis --seed=60
preview_check vehicle_camera_live camera-live -- --world-30x-metropolis --seed=60
preview_check kitchen_compact_hud kitchen-wide -- --family-touch-qa wide
preview_check kitchen_direct kitchen-desktop -- pc
for test_name in kitchen_stock_checks kitchen_support kitchen_workbench kitchen_sim; do
  preview_check "$test_name" "$test_name"
done
preview_check fps_fire_drag fps-drag -- --world-30x-metropolis --seed=60
preview_check fps_log_parity fps-shared -- --world-30x-metropolis --seed=60
preview_check basement_labyrinth_preview maze-labyrinth
preview_check basement_labyrinth_campaign maze-campaign -- --world-30x-metropolis --seed=60
preview_check basement_refresh_runtime maze-refresh -- --world-30x-metropolis --seed=60
preview_check basement_rail_audio maze-rail-audio
preview_check metro_washroom_aspect metro-wc-wide -- --world-30x-metropolis --seed=60
preview_check full_frame_all_3d all-3d-wide -- --family-touch-qa
check guard_repair_yard "$tmp/guard-repair-yard.log"
preview_check war_edges historical-war-edges
preview_check expanded_world historical-expanded-world
mkdir -p "$tmp/basement-impact-data" "$tmp/basement-impact-config"
XDG_DATA_HOME="$tmp/basement-impact-data" XDG_CONFIG_HOME="$tmp/basement-impact-config" \
  timeout 300 godot --headless --fixed-fps 60 --path "$project" -s tools/basement_study/impact_lift_proof.gd 2>&1 | tee "$tmp/basement-impact.log"
if grep -Eq "SCRIPT ERROR|Parse Error|^IMPACT .*: false" "$tmp/basement-impact.log"; then exit 1; fi
timeout 300 godot --headless --path "$project" -s tools/basement_study/maze_seed_test.gd 2>&1 | tee "$tmp/maze.log"
if grep -Eq 'SCRIPT ERROR|Parse Error|^FAIL' "$tmp/maze.log"; then exit 1; fi
mkdir -p "$tmp/observation-data" "$tmp/observation-config" "$tmp/observation-cache"
XDG_DATA_HOME="$tmp/observation-data" XDG_CONFIG_HOME="$tmp/observation-config" XDG_CACHE_HOME="$tmp/observation-cache" \
  timeout 300 godot --headless --fixed-fps 60 --path "$project" -s tools/basement_study/metro_observation_proof.gd -- "$tmp" 10 2>&1 | tee "$tmp/observation.log"
grep -Fq 'OBSERVATION PASS' "$tmp/observation.log"
if grep -Eq 'SCRIPT ERROR|Parse Error|ObjectDB instances were leaked' "$tmp/observation.log"; then exit 1; fi
# Preserve every previously mandatory extended smoke scenario in full QA.
check_fixed guard_portals_r14 "$tmp/extended-guard_portals_r14.log" 30
check_fixed guard_perimeter_r14 "$tmp/extended-guard_perimeter_r14.log" 30
check_fixed guard_sky_r14 "$tmp/extended-guard_sky_r14.log" 30
check_fixed guard_schedule_r15 "$tmp/extended-guard_schedule_r15.log" 30
check_fixed guard_power_runtime_r15 "$tmp/extended-guard_power_runtime_r15.log" 30
check_fixed guard_freecell_retry_r15 "$tmp/extended-guard_freecell_retry_r15.log" 30
check_fixed guard_foley_r15 "$tmp/extended-guard_foley_r15.log" 30
check_fixed guard_interaction_foley_r15 "$tmp/extended-guard_interaction_foley_r15.log" 30
check_fixed guard_raccoon_logic "$tmp/extended-guard_raccoon_logic.log" 30
check_fixed guard_raccoon_runtime "$tmp/extended-guard_raccoon_runtime.log" 30
check_fixed guard_raccoon_persistence "$tmp/extended-guard_raccoon_persistence.log" 30
check_fixed guard_raccoon_motion "$tmp/extended-guard_raccoon_motion.log" 30
check_fixed guard_raccoon_panic "$tmp/extended-guard_raccoon_panic.log" 30
check_fixed guard_raccoon_fight_runtime "$tmp/extended-guard_raccoon_fight_runtime.log" 30
check_fixed guard_raccoon_service_team "$tmp/extended-guard_raccoon_service_team.log" 30
check_fixed guard_raccoon_defeat "$tmp/extended-guard_raccoon_defeat.log" 30
check_fixed guard_raccoon_defeat_visual "$tmp/extended-guard_raccoon_defeat_visual.log" 30
check_fixed guard_raccoon_mass_runtime_r20 "$tmp/extended-guard_raccoon_mass_runtime_r20.log" 30
check_fixed guard_pest_payment_r21 "$tmp/extended-guard_pest_payment_r21.log" 30
check_fixed guard_world_isolation_r22 "$tmp/extended-guard_world_isolation_r22.log" 30
check_fixed guard_shift_weather_warm_r22 "$tmp/extended-guard_shift_weather_warm_r22.log" 30
check_fixed guard_cloud_transition_r26 "$tmp/extended-guard_cloud_transition_r26.log" 60
check_fixed guard_schedule_resume_r25 "$tmp/extended-guard_schedule_resume_r25.log" 60
check_fixed guard_loading_progress_r30 "$tmp/guard-loading-r30.log" 60
check_fixed guard_shift_duration_r34 "$tmp/guard-shift-duration-r34.log" 60

else
  # Internal tester releases: short real-entry smoke and recent regression
  # routes. All exhaustive scenarios above remain available in full mode.
  smoke_check() {
    local name="$1" cadence="$2"; shift 2
    local stage="$tmp/smoke-$name"
    local -a clock=(--fixed-fps "$cadence")
    if [[ "$cadence" == wall ]]; then clock=(--max-fps 30); fi
    mkdir -p "$stage/data" "$stage/config" "$stage/cache"
    XDG_DATA_HOME="$stage/data" XDG_CONFIG_HOME="$stage/config" XDG_CACHE_HOME="$stage/cache" \
      timeout 180 godot --headless "${clock[@]}" --path "$project" -s "tests/$name.gd" "$@" 2>&1 | tee "$stage/check.log"
    if grep -Eq 'FAILED|^FAIL[: ]|SCRIPT ERROR|Parse Error' "$stage/check.log"; then return 1; fi
  }
  # Focused internal-release smoke. The prior 42-scenario matrix remains
  # available under full QA, including all unique extended guard checks.
  smoke_check metropolis_frontier_roads wall
  smoke_check metro_authored_runtime wall -- --world-30x-metropolis --seed=60 style=spacex
  grep -q '49 checks, 0 failures' "$tmp/smoke-metro_authored_runtime/check.log"
  smoke_check digger_quarry_entry 30 -- digger_seed=24681
  smoke_check guard_loading_progress_r30 60
  smoke_check guard_flashlight_r29 60
  smoke_check guard_repair_return_r29 60
  smoke_check guard_shift_weather_warm_r22 30
  smoke_check guard_supply wall
  smoke_check guard_shift_duration_r34 60
  smoke_check guard_checkout_runtime_r9 60
fi
# Both profiles retain the native engine, actual packed boot/save, content,
# signing, archive and architecture verification below.
check foolfish_adapter "$tmp/foolfish-adapter.log"
check foolfish_native "$tmp/foolfish-native.log"
grep -Eq 'FoolFish native actual search: (28|29|30|31|32), fallbacks [0-4]' "$tmp/foolfish-native.log"
timeout 300 godot --headless --fixed-fps 60 --path "$project" -s tests/jigota.gd 2>&1 | tee "$tmp/jigota.log"
grep -Eq '^Jigota: [0-9]+ checks, 0 failures' "$tmp/jigota.log"
# End Linux-only GDExtension proof. Never register or export it on Android.
rm -f -- "$project/native/foolfish/beaver_foolfish.gdextension" "$project/native/foolfish/bin/linux-x86_64/libbeaver_foolfish.so"
sed -i '\|^res://native/foolfish/beaver_foolfish.gdextension$|d' "$project/.godot/extension_list.cfg"
python3 "$project/tools/release/test-foolfish-package.py"
# CI artifact downloads need not preserve executable modes.
install -m 755 "$BEAVER_FOOLFISH_BIN_DIR/linux-x86_64/durak-worker" "$tmp/host-durak-worker"
chmod 755 "$project/tests/fixtures/foolfish-process-probe.sh"
BEAVER_TEST_FOOLFISH_WORKER="$tmp/host-durak-worker" check foolfish_process "$tmp/foolfish-process.log"
if [[ -f "$project/tests/zhuchka_release_face.gd" ]]; then
  check zhuchka_release_face "$tmp/zhuchka-no-extension.log" "${zhuchka_proof_args[@]}"
fi
if [[ "${BEAVER_GUARD_SHIFT_LAB:-0}" == 1 ]]; then
  BEAVER_TEST_FOOLFISH_WORKER="$tmp/host-durak-worker" bash "$project/tools/release/check-guard-shift-lab.sh" "$project"
fi
godot --headless --path "$project" --export-pack 'Android Metropolis V4' "$tmp/content.zip"
python3 "$project/tools/release/check-metropolis-contents.py" --root "$project" "$tmp/content.zip"
# Start the actual packaged production feature (NO preview argument), using
# an external QA script so diagnostics are not shipped. Test real save/reload
# in isolated storage and ensure 0.28's slot remains byte-identical.
if [[ "${BEAVER_GUARD_SHIFT_LAB:-0}" != 1 ]]; then
  mkdir -p "$tmp/packed-harbor-run" "$tmp/packed-harbor-data" "$tmp/packed-harbor-config" "$tmp/packed-harbor-cache"
  (cd "$tmp/packed-harbor-run" && BEAVER_RELEASE_IDENTITY="$tmp/RELEASE.json" WORLD30_ISOLATED_QA=1 XDG_DATA_HOME="$tmp/packed-harbor-data" XDG_CONFIG_HOME="$tmp/packed-harbor-config" XDG_CACHE_HOME="$tmp/packed-harbor-cache" \
    timeout 300 godot --headless --max-fps 30 --main-pack "$tmp/content.zip" -s "$project/tests/north_harbor_release_boot.gd") 2>&1 | tee "$tmp/packed-harbor.log"
  grep -Fq 'PACK_NORTH_HARBOR_BOOT_OK' "$tmp/packed-harbor.log"
  grep -Fq 'PACK_NORTH_HARBOR_SAVE_OK' "$tmp/packed-harbor.log"
  if grep -Eq '^ERROR:|^SCRIPT ERROR|Parse Error|^FAIL( |:)' "$tmp/packed-harbor.log"; then exit 1; fi
fi
if [[ "${BEAVER_GUARD_SHIFT_LAB:-0}" == 1 ]]; then
  python3 "$project/tools/release/check-guard-recordings.py" "$project" "$tmp/content.zip"
  python3 "$project/tools/release/test-guard-body-art.py"
  python3 "$project/tools/release/check-guard-body-art.py" "$project" "$tmp/content.zip" "$project/tools/release/guard-body-art-accepted.json"
fi
godot --headless --path "$project" --export-release "Android Metropolis V4" "$tmp/unsigned.apk"
bash "$project/tools/chess/build-stockfish-android.sh" "$out/$stockfish_source" "$tmp/stockfish-android" "$ndk"
python3 "$project/tools/chess/package-android-engine.py" "$tmp/unsigned.apk" "$tmp/chess.apk" "$tmp/stockfish-android"
bash "$project/tools/go/build-katago-android.sh" "$tmp/katago-android" "$ndk"
python3 "$project/tools/go/package-katago-android.py" "$tmp/chess.apk" "$tmp/engines.apk" "$tmp/katago-android"
python3 "$project/tools/release/package-foolfish.py" "$tmp/engines.apk" "$tmp/durak.apk" "$BEAVER_FOOLFISH_BIN_DIR/arm64-v8a/libdurak_foolfish.so" "$project/native/foolfish/LICENSE-Foolfish"
# The two new board-game workers are Android package-owned executable PIEs,
# just like Stockfish and KataGo. Prefer a verified cached artifact for this
# internal release; every future runner can reproduce it from pinned GPL sources.
strategy_android="$tmp/strategy-android"
cached_strategy="${BEAVER_STRATEGY_NATIVE_ANDROID_ARTIFACT:-}"
if [[ -n "$cached_strategy" && -f "$cached_strategy/SHA256SUMS" ]] &&
  [[ "$(sha256sum "$cached_strategy/SHA256SUMS" | cut -d' ' -f1)" == 2f00b73bd8b149a588f735a2683d5f4999837ffbab0bd04247de706e1e1764f0 ]] &&
  cmp -s "$cached_strategy/reproduce-build.sh" "$project/docs/intellectual/strategy_native_build.sh" &&
  (cd "$cached_strategy" && sha256sum -c SHA256SUMS); then
  strategy_android="$cached_strategy"
  echo "Using immutable checked strategy native artifact."
else
  ANDROID_NDK_ROOT="$ndk" bash "$project/docs/intellectual/strategy_native_build.sh" android "$strategy_android"
fi
python3 "$project/tools/strategy/package-strategy-android.py" "$tmp/durak.apk" "$tmp/strategy.apk" "$strategy_android" \
  --source-output "$out/$strategy_source"
test -s "$out/$strategy_source"
python3 "$project/tools/release/world30-apk-asset.py" prepare "$tmp/strategy.apk" "$project/assets/world30/world.bmw" "$tmp/stored.apk" --companion "$project/assets/world30/neighborhood-streets.bms" --companion "$project/assets/world30/neighborhood-curbs.bmj"
"$tool/zipalign" -P 16 -f 4 "$tmp/stored.apk" "$tmp/aligned.apk"
"$tool/apksigner" sign --ks "$tmp/key.p12" --ks-key-alias "$(cat "$tmp/alias")" \
  --ks-pass "file:$tmp/password" --key-pass "file:$tmp/key_password" --v4-signing-enabled false --out "$out/$apk" "$tmp/aligned.apk"
unzip -tq "$out/$apk"
python3 "$project/tools/release/world30-apk-asset.py" verify "$out/$apk" "$project/assets/world30/world.bmw" --companion "$project/assets/world30/neighborhood-streets.bms" --companion "$project/assets/world30/neighborhood-curbs.bmj"
"$tool/zipalign" -c -P 16 4 "$out/$apk"
"$tool/apksigner" verify --print-certs "$out/$apk" > "$tmp/signature"
badging="$("$tool/aapt2" dump badging "$out/$apk")"
grep -Fq "package: name='$package'" <<< "$badging"
if [[ "${BEAVER_GUARD_SHIFT_LAB:-0}" == 1 ]]; then
  grep -Fq "application-label:'Guard Shift Lab'" <<< "$badging"
  python3 - "$out/$apk" <<'PYTHON'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    names = [n for n in z.namelist() if n.rsplit('/',1)[-1] == 'project.binary']
    if len(names) != 1 or b'guard_shift_lab' not in z.read(names[0]):
        raise SystemExit('Missing guard_shift_lab in packed project settings')
PYTHON
fi
grep -Fq "versionCode='$release_code' versionName='$release_version'" <<< "$badging"
python3 - "$out/$apk" "$tmp/RELEASE.json" <<'PYTHON'
import json, sys, zipfile
with open(sys.argv[2], encoding="utf-8") as file:
    identity = json.load(file)
with zipfile.ZipFile(sys.argv[1]) as apk:
    [path] = [path for path in apk.namelist() if path.rsplit("/", 1)[-1] == "project.binary"]
    binary = apk.read(path)
    for value in (identity["version"], identity["edition"]):
        if value.encode("utf-8") not in binary:
            raise SystemExit(f"Release identity missing from packed project: {value}")
PYTHON
grep -Eq "^native-code: 'arm64-v8a'[[:space:]]*$" <<< "$badging"
grep -Fq 'android.permission.VIBRATE' <<< "$badging"
if grep -Fq 'android.permission.INTERNET' <<< "$badging"; then echo "Unexpected Android network permission." >&2; exit 1; fi
unzip -Z1 "$out/$apk" > "$tmp/entries"
for entry in lib/arm64-v8a/libdurak_foolfish.so lib/arm64-v8a/libgo_katago.so lib/arm64-v8a/libchess_stockfish.so lib/arm64-v8a/libstrategy_yaneuraou.so lib/arm64-v8a/libstrategy_fairy_stockfish.so province_topology.gdc bus_service.gdc metro_orbit.gdc go-katago/main.txt.gz go-katago/human.bin.gz; do
  grep -Fq "$entry" "$tmp/entries"
done
if grep -Eq 'flight_recorder|world_10x_(game|kernel|probe)|/tests/|/tools/bake_world30|/tools/world30_writer|/tools/world30_table_builder|/tools/release/' "$tmp/entries"; then echo "Diagnostic/test content unexpectedly included." >&2; exit 1; fi
unzip -p "$out/$apk" lib/arm64-v8a/libdurak_foolfish.so > "$tmp/foolfish-from-apk.so"
cmp "$tmp/foolfish-from-apk.so" "$BEAVER_FOOLFISH_BIN_DIR/arm64-v8a/libdurak_foolfish.so"
python3 "$project/tools/release/check-metropolis-contents.py" --apk-built --root "$project" "$out/$apk"
python3 "$project/tools/release/verify-expansion-apk.py" "$out/$apk" "$project" "$strategy_android" "$out/$strategy_source"
if [[ "${BEAVER_GUARD_SHIFT_LAB:-0}" == 1 ]]; then
  python3 "$project/tools/release/check-guard-recordings.py" "$project" "$out/$apk"
  python3 "$project/tools/release/check-guard-body-art.py" "$project" "$out/$apk" "$project/tools/release/guard-body-art-accepted.json"
fi
cp "$tmp/RELEASE.json" "$out/RELEASE.json"
(cd "$out" && sha256sum "$apk" "$stockfish_source" "$strategy_source" RELEASE.json QA_MODE.txt > SHA256SUMS && sha256sum -c SHA256SUMS)
