#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-$HOME/.local/bin/godot}"
mkdir -p builds/qa
"$GODOT_BIN" --headless --editor --path . --quit > builds/qa/import.log 2>&1
# Preserve genuine errors. Godot can report this exact resource diagnostic
# during engine shutdown even after a successful headless test.
report_errors() {
  local errors
  errors="$(grep -En 'SCRIPT ERROR|ERROR:|FAIL ' "$1" | grep -Ev '^[0-9]+:ERROR: [0-9]+ resources still in use at exit \(run with --verbose for details\)\.$' || true)"
  if [[ -z "$errors" ]]; then return 1; fi
  printf '%s\n' "$errors" >&2
}
if report_errors builds/qa/import.log; then exit 1; fi
checks="${CHECKS:-jigota bell_motion jigota_home_ejection swan_wings player_home home_macro_strategy kitchen_sim kitchen_home kitchen_touch family_life_home family_3d_presentation interior_layout interior_portals resident_occupancy actor_proportions civic_buildings generated_doors interior_pursuit interior_pursuit_room indoor_pursuit_playthrough civic_services_playthrough civic_law civic_law_world civic_dispatch_drive civic_door_call civic_touch civic_walk_observation local_civic_crowd storefront_hours transit_network transit_route_stress metro_pavilion transit_capacity transit_view metro_ride metro_station_journey metro_passengers metro_cabin metro_map_transfer metro_return surface_bus_home street_traffic interiors_transit_home twenty_one_home billiards_physics billiards_rules billiards_home billiards_touch go_record loading_overlay book_pages books_home jobs_launch jobs_test jobs_city_boundary jobs_city_target_probe jobs_badge_clock_probe jobs_testwalk jobs_manuals jobs_guide_pause jobs_guard_interior jobs_resume_preflight jobs_teststore jobs_testretan jobs_testretmodel jobs_bakery_input jobs_sokoban guard_night guard_night_ui guard_lifecycle guard_payroll guard_table_projection guard_freecell guard_yard_projection civic_law_recovery_playthrough civic_jobs_playthrough chess_record chess_impact family_roulette far_resident_locality far_strategy_aggregation local_obstacle_index local_nav_reuse near_ai_budget runtime_budget runtime_loop near_miss_index projectile_draw panic_routes investigation_redraw outcast_combat district_routes country_atlas expanded_world living_world living_physical living_traffic art_assets input_regression weapon_input investigation investigation_edges phase1 run reachability streaming tactical pursuit pursuit_endurance world_v03 region_metrics hunt_playthrough playthrough war_edges war_navigation strategy strategy_physical strategy_playthrough}"
failed_checks=()
for check in $checks; do
  script="$check"
  args=()
  if [[ "$check" == jigota || "$check" == runtime_loop || "$check" == near_miss_index || "$check" == projectile_draw || "$check" == panic_routes || "$check" == investigation_redraw || "$check" == outcast_combat || "$check" == living_traffic || "$check" == living_physical || "$check" == streaming || "$check" == playthrough || "$check" == tactical || "$check" == pursuit || "$check" == pursuit_endurance || "$check" == hunt_playthrough || "$check" == world_v03 || "$check" == war_navigation || "$check" == strategy_physical || "$check" == strategy_playthrough ]]; then args=(--fixed-fps 60); fi
  user_args=(-- --legacy-world)
  case "$check" in
    kitchen_pancakes|kitchen_soup|kitchen_pc|kitchen_recovery)
      script=kitchen_input_e2e; args=(--fixed-fps 60); user_args=(-- release)
      case "$check" in
        kitchen_soup) user_args+=(wide soup) ;;
        kitchen_pc) user_args+=(pc) ;;
        kitchen_recovery) user_args+=(recovery) ;;
      esac ;;
    civic_precinct_apron) args=(--fixed-fps 60); user_args=(-- --legacy-world full) ;;
    civic_precinct_roundtrip) args=(--fixed-fps 60) ;;
    metro_cabin_paced) script=metro_cabin; args=(--fixed-fps 30); user_args=(-- --legacy-world --paced) ;;
    jobs_radio_fish_signal|jobs_guard_sound) user_args=(-- --district-world --seed=42) ;;
    jobs_*|guard_*) args=(--fixed-fps 60); user_args=(-- --district-world --seed=42) ;;
    metro_map_transfer|metro_cabin|metro_return|metro_passengers) args=(--fixed-fps 30) ;;
    expanded_world|country_atlas|district_routes|far_resident_locality|far_strategy_aggregation|local_obstacle_index|local_nav_reuse|near_ai_budget|runtime_loop|near_miss_index|investigation_redraw) user_args=() ;;
  esac
  if [[ "$check" == billiards_touch ]]; then user_args=(-- --legacy-world --family-touch-qa); fi
  if [[ "$check" == playthrough ]]; then user_args=(-- --legacy-world --seed=42); fi
  if [[ "$check" == projectile_draw || "$check" == panic_routes ]]; then user_args=(-- --legacy-world --seed=42); fi
  log="builds/qa/$check.log"
  if timeout "${CHECK_TIMEOUT:-300}" "$GODOT_BIN" --headless --path . "${args[@]}" --script "tests/$script.gd" "${user_args[@]}" > "$log" 2>&1; then
    if report_errors "$log"; then failed_checks+=("$check (diagnostic)"); continue; fi
  else
    status=$?
    printf 'Check %s failed (exit %s)\n' "$check" "$status" >&2
    tail -n 120 "$log" >&2
    failed_checks+=("$check (exit $status)")
    continue
  fi
  tail -n 2 "$log"
done
if (("${#failed_checks[@]}")); then
  printf 'Failed checks (%d):\n' "${#failed_checks[@]}" >&2
  printf '  %s\n' "${failed_checks[@]}" >&2
  exit 1
fi
