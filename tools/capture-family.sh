#!/usr/bin/env bash
# Run only on a real graphics host or an existing isolated display. No server
# is started. The output folder is private to this local invocation.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]];then
  echo 'No local graphics display; headless cannot render gameplay.' >&2; exit 2
fi
engine="${GODOT_BIN:-godot}"
mkdir -p builds/qa
dest="$(mktemp -d "$PWD/builds/qa/family.XXXXXX")"
echo "Local visual proofs: $dest"
export XDG_DATA_HOME="$dest/temp-data" XDG_CONFIG_HOME="$dest/temp-config"
capture() {
 local name=$1;shift
 local fps=30; if [[ $name == jobs_* ]]; then fps=60; fi
 "$engine" --path . --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps "$fps" --disable-vsync --script "tests/$name.gd" -- --capture "capture=$dest" "$@" >"$dest/$name.log" 2>&1 || { tail -60 "$dest/$name.log";exit 1; }
 if grep -E 'SCRIPT ERROR|SHADER ERROR|^ERROR:|^FAIL' "$dest/$name.log" | grep -v 'resources still in use at exit'; then exit 1; fi
 tail -n 2 "$dest/$name.log"
}
capture metro_station_journey --legacy-world
capture metro_map_transfer --legacy-world wide
capture metro_cabin --legacy-world
required=(05-platform 06-train 21-coach-door 23-coach-aisle 24-coach-tunnel 25-coach-tunnel-next 26-coach-aisle-return platform-map-1200 transfer-map-1200)
if [[ "${ONLY_METRO:-0}" != 1 ]];then
 capture jobs_guard_interior --district-world --seed=42
 capture jobs_manuals --district-world --seed=42
 capture jobs_test --district-world --seed=42
 capture jobs_bakery_input --district-world --seed=42
 required+=(work-directory manual-clerk-cover manual-loader-spread manual-guard-spread guard-entrance guard-seat guard-night-table guard-night-yard jobs-shop jobs-loader jobs-bakery-live)
fi
for expected in "${required[@]}";do
 test -s "$dest/$expected.png" || { echo "Missing capture: $expected" >&2; exit 1; }
done
if cmp -s "$dest/24-coach-tunnel.png" "$dest/25-coach-tunnel-next.png";then echo 'Window frames are identical' >&2;exit 1;fi
if [[ "${MOVIE:-0}" == 1 ]];then
 command -v ffmpeg >/dev/null
 "$engine" --path . --rendering-method gl_compatibility --write-movie "$dest/ride.avi" --fixed-fps 30 --script tests/metro_cabin.gd -- --legacy-world --record >"$dest/record.log" 2>&1
 ffmpeg -nostdin -loglevel error -i "$dest/ride.avi" -map 0:v:0 -map 0:a:0 -c:v libx264 -pix_fmt yuv420p -crf 19 -c:a aac -b:a 160k -movflags +faststart "$dest/ride.mp4"
fi
echo "Review only the PNG and MP4 files, never share the full working folder."
