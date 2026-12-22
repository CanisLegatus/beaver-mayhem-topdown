#!/usr/bin/env bash
# Preview-only; does not create an APK, tag, branch, issue or release.
set -euo pipefail
out="$RUNNER_TEMP/evidence"
frames="$RUNNER_TEMP/real-metro-frames"
mkdir -p "$out" "$frames"
cat review/qa/request.txt | tee "$out/request.txt"
git rev-parse HEAD | tee "$out/review-commit.txt"
"$GODOT" --version | tee "$out/engine.txt"
export XDG_DATA_HOME="$RUNNER_TEMP/game-data" XDG_CACHE_HOME="$RUNNER_TEMP/godot-cache" XDG_CONFIG_HOME="$RUNNER_TEMP/godot-config"
mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
if [[ "$QA_MODE" == metro ]]; then
  mkdir -p "$out/metro" assets/metro/crowd
  sudo apt-get -qq install --no-install-recommends -y python3-pil
  /usr/bin/python3 tools/metro/pack_crowd_atlas.py
  "$GODOT" --headless --path . --editor --import 2>&1 | tee "$out/import.log"
  set +e
  timeout 480 "$GODOT" --path . --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 --fixed-fps 30 --disable-vsync -s res://tests/metro_flow_live.gd -- --world-30x-metropolis "frames=$frames" 2>&1 | tee "$out/metro/flow.log"
  sim=${PIPESTATUS[0]}
  set -e
  n="$(find "$frames" -maxdepth 1 -name '*.jpg' | wc -l)"
  if [ "$n" -gt 0 ]; then
    ffmpeg -hide_banner -loglevel error -y -framerate 30 -i "$frames/%04d.jpg" -c:v libx264 -pix_fmt yuv420p -crf 19 -movflags +faststart "$out/metro/metro-passengers.mp4"
    for i in 0060 0180 0300 0450 0560; do [ ! -s "$frames/$i.jpg" ] || cp "$frames/$i.jpg" "$out/metro/game-$i.jpg"; done
  fi
  printf '%s\n' "$sim" > "$out/metro/exit-code.txt"
fi
if [[ "$QA_MODE" == art ]]; then
  sudo apt-get -qq install --no-install-recommends -y python3-numpy python3-pil
  mkdir -p "$out/art"; MOBILE_LODS=1 PATH="/usr/bin:$PATH" bash tools/metro_passage_study/build.sh 2>&1 | tee "$out/art/sculta-build.log"
  (cd tools/metro_passage_study/preview && sha256sum -c ../geometry.sha256) > "$out/art/glb-comparison.txt" || true
  for mdl in models models-near models-far; do MODEL_DIR="$mdl" "$GODOT" --headless --path tools/metro_passage_study/preview -s res://verify_godot.gd | tee "$out/art/verified-$mdl.log"; done
  MODEL_DIR=models-near CAPTURE_DIR="$out/art" timeout 180 "$GODOT" --path tools/metro_passage_study/preview --rendering-method gl_compatibility --audio-driver Dummy --resolution 1160x700 --disable-vsync -s res://capture.gd 2>&1 | tee "$out/art/art.log"
  test "$(find "$out/art" -name '*.png' | wc -l)" = 20
fi
if [[ "$QA_MODE" == lore ]]; then
  mkdir -p "$out/lore"
  if [ ! -f "$out/import.log" ]; then "$GODOT" --headless --path . --editor --import 2>&1 | tee "$out/import.log"; fi
  timeout 480 "$GODOT" --path . --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 --disable-vsync -s res://review/district_stories/gameplay.gd -- --world-30x-metropolis "--capture=$out/lore" 2>&1 | tee "$out/lore/gameplay.log"
  test "$(find "$out/lore" -name '*.png' | wc -l)" -ge 9
fi
if [[ "$QA_MODE" == metro ]]; then
  test "$(cat "$out/metro/exit-code.txt")" = 0
  test -s "$out/metro/metro-passengers.mp4"
fi

if [[ "$QA_MODE" == follow ]]; then
  mkdir -p "$out/follow" "$frames" assets/metro/crowd
  sudo apt-get -o Acquire::Retries=2 -qq install --no-install-recommends -y python3-pil
  /usr/bin/python3 tools/metro/pack_crowd_atlas.py
  "$GODOT" --headless --path . --editor --import 2>&1 | tee "$out/import.log"
  timeout 480 "$GODOT" --path . --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 --fixed-fps 30 --disable-vsync -s res://review/qa/follow_connection.gd -- --world-30x-metropolis "frames=$frames" "json=$out/follow/route-samples.json" 2>&1 | tee "$out/follow/flow.log"
  n="$(find "$frames" -maxdepth 1 -name '*.jpg' | wc -l)"; test "$n" -gt 220
  ffmpeg -hide_banner -loglevel error -y -framerate 15 -i "$frames/%04d.jpg" -c:v libx264 -pix_fmt yuv420p -crf 18 -movflags +faststart "$out/follow/sosnovaya-unbroken-transfer.mp4"
  for i in 0015 0090 0160 0220 0300; do [ ! -s "$frames/$i.jpg" ] || cp "$frames/$i.jpg" "$out/follow/walk-$i.jpg"; done
fi
