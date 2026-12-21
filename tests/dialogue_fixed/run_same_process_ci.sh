#!/usr/bin/env bash
set -euo pipefail
: "${1:?baseline project}" "${2:?candidate project}" "${GODOT_TEST_BIN:?Godot 4.7.2}"
here="$(cd "$(dirname "$0")" && pwd)"
temp="$(mktemp -d /tmp/beaver-dialogue-qa-XXXXXX)"
export WORLD30_ISOLATED_QA=1
fixed() {
  local project=$1 flow=$2
  export XDG_DATA_HOME="$temp/$flow/data" XDG_CONFIG_HOME="$temp/$flow/config" XDG_CACHE_HOME="$temp/$flow/cache"
  mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  local cgroup
  cgroup="/sys/fs/cgroup$(sed -n 's/^0:://p' /proc/self/cgroup)"
  grep -m 1 MemAvailable /proc/meminfo
  for f in memory.max memory.current memory.peak memory.events; do [[ ! -r "$cgroup/$f" ]] || { echo "before $flow $f"; cat "$cgroup/$f"; }; done
  local code=0
  python3 "$here/rss_run.py" "$temp/$flow/time.log" "$GODOT_TEST_BIN" --headless --path "$project" -s "$here/fixed_dialogue_roundtrip.gd" -- --world-30x-metropolis "--qa-flow=$flow" "--qa-fixture=$temp/old-slot.dat" 2>&1 | tee "$temp/$flow/proof.log" || code=$?
  cat "$temp/$flow/time.log"
  for f in memory.current memory.peak memory.events; do [[ ! -r "$cgroup/$f" ]] || { echo "after $flow $f"; cat "$cgroup/$f"; }; done
  [[ "$code" == 0 ]] && grep -Fxq "FIXED_DIALOGUE_QA $flow failures=0" "$temp/$flow/proof.log"
}
fixed "$1" old-write
result=0
fixed "$1" old-reload || result=1
fixed "$2" candidate-f9 || result=1
exit "$result"
