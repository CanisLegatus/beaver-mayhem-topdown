#!/usr/bin/env bash
# Candidate verification only. No signing, export, tag or upload.
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT_BIN:-$(command -v godot)}"
mkdir -p builds/qa
temp="$(mktemp -d "$PWD/builds/qa/large.XXXXXX")"
failures=()
run() {
  local name="$1" script="$2" fps="$3"
  shift 3
  local options=() status=0 diag=""
  if [[ "$fps" != 0 ]]; then options+=(--fixed-fps "$fps"); fi
  local data="$temp/$name"
  mkdir -p "$data"
  if XDG_DATA_HOME="$data/data" XDG_CONFIG_HOME="$data/config" XDG_CACHE_HOME="$data/cache" \
    timeout "${CHECK_TIMEOUT:-420}" "$godot" --headless --path . "${options[@]}" -s "tests/$script.gd" -- "$@" >"$data/run.log" 2>&1; then
    status=0
  else
    status=$?
  fi
  diag="$(grep -En 'SCRIPT ERROR|ERROR:|FAIL ' "$data/run.log" | grep -Ev '^[0-9]+:ERROR: [0-9]+ resources still in use at exit \(run with --verbose for details\)\.$' || true)"
  if (( status!=0 )) || [[ -n "$diag" ]]; then
    failures+=("$name ($status)")
    printf 'Failed %s (%s); log %s\n' "$name" "$status" "$data/run.log" >&2
    tail -n 40 "$data/run.log" >&2
  else
    printf 'Pass %s: %s\n' "$name" "$(grep -E 'checks|/[0-9]+|errors' "$data/run.log" | tail -1 || true)"
  fi
}
large=(--large-district-test --seed=42)
run front_menu large_district_launch 60 "${large[@]}"
run actual_atlas atlas_large_street 60 "${large[@]}" wide
run live_centre district_large_centre_native 60 "${large[@]}"
run real_hospital district_pilot_walk 60 "${large[@]}"
run fair_v4 district_market_save 60 "${large[@]}"
run real_festival square_festival 60 "${large[@]}" --require-hook
run siege_edge outcast_stream 30 "${large[@]}" mid edge
run bus_berth bus_berth_heading 60
run civilian_hit civilian_street_projectile 60 --district-world --seed=42
run indoor_axes indoor_weapon_journey 60 --district-world --seed=42
run indoor_parity indoor_weapon_journey 60 --district-world --seed=42 parity
run indoor_exhausted indoor_weapon_journey 60 --district-world --seed=42 parity wide exhausted
run home_physical home_weapon_journey 60 "${large[@]}" low
run siren_control police_siren_policy 0
run siren_physical civic_audio_drive 0 --siren-profile
vars=(--expect-generation=10 --route=long)
run "bus-0" transport_route_benchmark 60 "${large[@]}" "${vars[@]}" --mode=bus --phase=0
for phase in 0 24; do
  run "foot-$phase" transport_route_benchmark 60 "${large[@]}" "${vars[@]}" --mode=walk "--phase=$phase"
  run "faction-rail-$phase" transport_route_benchmark 60 "${large[@]}" "${vars[@]}" --mode=metro --metro-line=metro:В4 "--phase=$phase"
done
if (("${#failures[@]}")); then
  printf 'Large district QA failed:\n' >&2
  printf ' - %s\n' "${failures[@]}" >&2
  exit 1
fi
# Timing includes approaching the station, real waits/doors and walking out.
python3 - "$temp" <<'PY'
from pathlib import Path
import json
import math
import sys
root = Path(sys.argv[1])
walk, metro = [], []
route = [f"metro:zone-3-{n}" for n in (0, 1, 3, 5, 6)]
for phase in (0, 24):
    pair = []
    for kind in ("foot", "faction-rail"):
        lines = (root / f"{kind}-{phase}" / "run.log").read_text().splitlines()
        data = [json.loads(s.removeprefix("TRANSPORT ")) for s in lines if s.startswith("TRANSPORT ")]
        assert len(data) == 1 and data[0]["status"] == "arrived", (kind, phase)
        assert data[0]["world"]["generation"] == 10 and data[0]["world"]["chunks_per_side"] == 47
        pair.append(data[0])
    for key in ("origin_id", "origin", "destination_id", "destination"):
        assert pair[0][key] == pair[1][key], (phase, key)
    walk.append(pair[0]["simulation_seconds"])
    rail = pair[1]
    metro.append(rail["simulation_seconds"])
    assert rail["phase"] == phase and pair[0]["phase"] == phase
    assert rail["money_spent"] == 8 and rail["itinerary"] == route
    legs = rail["rail_legs"]
    assert [(leg["from"], leg["to"]) for leg in legs] == list(zip(route, route[1:]))
    assert [leg["track"] for leg in legs] == [0, 0, 0, 0]
    assert [leg["boundary"] for leg in legs] == [False, True, False, False]
    assert [leg["operator"] for leg in legs] == ["beaver", "beaver", "redneck", "redneck"]
    runs = rail["service"]
    assert len(runs) == len(set(runs)) == 2 and all(run.startswith("metro:В4:") for run in runs)
    assert [leg["run"] for leg in legs] == [runs[0], runs[0], runs[1], runs[1]]
    parts = rail["parts"]
    assert set(parts) == {"walk", "wait", "ride", "dwell", "interaction"}
    assert all(math.isfinite(s) and s >= 0 for s in parts.values())
    assert 0 < metro[-1] < 360 and abs(sum(parts.values()) - metro[-1]) < .01
    assert abs(parts["ride"] - sum(leg["moving_seconds"] for leg in legs)) < .01
    assert parts["walk"] > 0 and parts["dwell"] > 0 and parts["interaction"] > 0

bus_log = (root / "bus-0" / "run.log").read_text().splitlines()
bus = [json.loads(s.removeprefix("TRANSPORT ")) for s in bus_log if s.startswith("TRANSPORT ")]
assert len(bus) == 1 and bus[0]["status"] == "arrived" and bus[0]["bus_spike_count"] == 0
for key in ("origin_id", "origin", "destination_id", "destination"):
    assert bus[0][key] == pair[0][key], ("bus", key)
print(f"Verified same-direction V4 transfer at Plotina in both phases; walking {walk}s; metro {metro}s (delta {[round(b-a, 3) for a, b in zip(walk, metro)]}s); bus {bus[0]['simulation_seconds']}s")

PY
