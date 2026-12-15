#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-$HOME/.local/bin/godot}"
mkdir -p builds/qa
"$GODOT_BIN" --headless --editor --path . --quit > builds/qa/import.log 2>&1
if rg -n 'SCRIPT ERROR|ERROR:' builds/qa/import.log; then exit 1; fi
checks="${CHECKS:-jigota bell_motion jigota_home_ejection swan_wings player_home home_macro_strategy kitchen_sim kitchen_home kitchen_touch family_life_home family_3d_presentation interior_layout interior_portals resident_occupancy actor_proportions civic_buildings generated_doors interior_pursuit interior_pursuit_room indoor_pursuit_playthrough civic_services_playthrough civic_law civic_law_world local_civic_crowd storefront_hours transit_network transit_route_stress metro_pavilion transit_capacity transit_view metro_ride metro_station_journey surface_bus_home street_traffic interiors_transit_home twenty_one_home billiards_physics billiards_rules billiards_home billiards_touch go_record loading_overlay book_pages books_home chess_record chess_impact family_roulette far_resident_locality far_strategy_aggregation local_obstacle_index local_nav_reuse near_ai_budget runtime_budget runtime_loop near_miss_index projectile_draw panic_routes investigation_redraw outcast_combat district_routes country_atlas expanded_world living_world living_physical living_traffic art_assets input_regression weapon_input investigation investigation_edges phase1 run reachability streaming tactical pursuit pursuit_endurance world_v03 region_metrics hunt_playthrough playthrough war_edges war_navigation strategy strategy_physical strategy_playthrough}"
for check in $checks; do
  args=()
  if [[ "$check" == jigota || "$check" == runtime_loop || "$check" == near_miss_index || "$check" == projectile_draw || "$check" == panic_routes || "$check" == investigation_redraw || "$check" == outcast_combat || "$check" == living_traffic || "$check" == living_physical || "$check" == streaming || "$check" == playthrough || "$check" == tactical || "$check" == pursuit || "$check" == pursuit_endurance || "$check" == hunt_playthrough || "$check" == world_v03 || "$check" == war_navigation || "$check" == strategy_physical || "$check" == strategy_playthrough ]]; then args=(--fixed-fps 60); fi
  user_args=(-- --legacy-world)
  case "$check" in
    expanded_world|country_atlas|district_routes|far_resident_locality|far_strategy_aggregation|local_obstacle_index|local_nav_reuse|near_ai_budget|runtime_loop|near_miss_index|investigation_redraw) user_args=() ;;
  esac
  if [[ "$check" == billiards_touch ]]; then user_args=(-- --legacy-world --family-touch-qa); fi
  if [[ "$check" == playthrough ]]; then user_args=(-- --legacy-world --seed=42); fi
  if [[ "$check" == projectile_draw || "$check" == panic_routes ]]; then user_args=(-- --legacy-world --seed=42); fi
  timeout "${CHECK_TIMEOUT:-300}" "$GODOT_BIN" --headless --path . "${args[@]}" --script "tests/$check.gd" "${user_args[@]}" > "builds/qa/$check.log" 2>&1
  if rg -n 'SCRIPT ERROR|ERROR:|FAIL ' "builds/qa/$check.log"; then exit 1; fi
  tail -n 2 "builds/qa/$check.log"
done
