#!/usr/bin/env bash
set -euo pipefail
out="$(mkdir -p "${1:-dist}" && realpath "${1:-dist}")"
repo="$(git rev-parse --show-toplevel)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
umask 077
package='org.canislegatus.beavermayhem.world30'
apk='beaver-mayhem-world-30x-experiment-arm64.apk'
stockfish_source='stockfish-19-source.tar.gz'
: "${ANDROID_HOME:?}" "${JAVA_HOME:?}" "${GODOT_TEMPLATES_HOME:?}"
tool="$ANDROID_HOME/build-tools/35.0.1"
ndk="${ANDROID_NDK_HOME:-$ANDROID_HOME/ndk/28.2.13676358}"
mkdir -p "$tmp/project" "$tmp/config/godot" "$tmp/cache" "$tmp/data/godot"
ln -s "$(realpath "$GODOT_TEMPLATES_HOME")" "$tmp/data/godot/export_templates"
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
(cd "$repo" && git archive HEAD) | tar -xf - -C "$tmp/project"
project="$tmp/project"
grep -Fxq 'custom_features="district_world_preview,world_30x_experiment"' "$project/export_presets.cfg"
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
check() {
  local name="$1" log="$2"; shift 2
  timeout 300 godot --headless --max-fps 30 --path "$project" -s "tests/$name.gd" "$@" 2>&1 | tee "$log"
  if grep -Eq 'FAILED|^FAIL |SCRIPT ERROR' "$log"; then echo 'Game smoke did not pass.' >&2; return 1; fi
}
# Bake only in the export staging area. A previously cached or committed pack is never trusted.
if test -e "$project/assets/world30/world.bmw"; then echo 'Expected bare sources before bake.' >&2; exit 1; fi
timeout 2400 godot --headless --path "$project" --script res://tools/bake_world30.gd 2>&1 | tee "$tmp/bake.log"
grep -Eq '^WORLD30_BAKE .*result=0$' "$tmp/bake.log"
if grep -Eq 'SCRIPT ERROR|^ERROR:' "$tmp/bake.log"; then exit 1; fi
test -s "$project/assets/world30/world.bmw"
baseline="${WORLD10_BASELINE:?Pass the pristine source checkout of the released 10x APK.}"
test "$(git -C "$baseline" rev-parse HEAD)" = 'eb0e4bf2d6befef6328b49875ee3e8f9ed835d3c'
mkdir "$tmp/compare10"
git -C "$baseline" archive HEAD | tar -xf - -C "$tmp/compare10"
cp "$project/tests/world30_playable.gd" "$tmp/compare10/tests/"
godot --headless --path "$tmp/compare10" --editor --import >"$tmp/import10.log" 2>&1
if grep -Eq 'SCRIPT ERROR|Parse Error' "$tmp/import10.log"; then cat "$tmp/import10.log"; exit 1; fi
timeout 360 python3 "$project/tools/release/measure-world-start.py" "$tmp/compare10" 10 "$out/QA-10.json"
timeout 360 python3 "$project/tools/release/measure-world-start.py" "$project" 30 "$out/QA-30.json"
python3 - "$out/QA-10.json" "$out/QA-30.json" <<'GATE'
import json,sys
old,new=(json.load(open(path)) for path in sys.argv[1:])
assert old['engine']==new['engine'] and old['seed']==new['seed']==60
assert new['engine'].startswith('4.7.2.stable.')
assert new['playable_ms'] < old['playable_ms'], 'fixed world must enter play faster than released 10x'
assert new['playable_peak_rss_kib'] <= 1.10*old['playable_peak_rss_kib'], 'startup peak memory regression >10%'
GATE
export WORLD30_ISOLATED_QA=1
check world30_row_codec "$tmp/rows.log"
grep -Fq 'WORLD30_ROWS_OK exact scalar types' "$tmp/rows.log"
check world30_pages "$tmp/pages.log"
grep -Eq '^WORLD30_PAGES .*checksum_errors=0' "$tmp/pages.log"
check world30_portals "$tmp/portals.log"
grep -Eq '^World30 portals checks=.* errors=0' "$tmp/portals.log"
check world30_belt_topology "$tmp/belt.log"
grep -Eq '^WORLD30_BELT_TOPOLOGY valid=true shared=4 arcs=4' "$tmp/belt.log"
check world30_transit "$tmp/metro.log" -- --world-30x-experiment --world30-belt --seed=60
grep -E '^WORLD30_TRANSIT .*failures=0' "$tmp/metro.log"
check surface_bus_home "$tmp/bus.log" -- --world-30x-experiment --world30-belt --seed=60
grep -Eq '^Surface bus integration: .*0 failures\.' "$tmp/bus.log"
check world30_save_delta "$tmp/save.log" -- --world-30x-experiment --seed=60
mkdir "$tmp/isolated-save-roundtrip"
XDG_DATA_HOME="$tmp/isolated-save-roundtrip" check world30_save_campaign "$tmp/save-roundtrip.log" -- --world-30x-experiment --seed=60
grep -Fqx 'WORLD30_SAVE_DELTA_OK' "$tmp/save.log"
godot --headless --path "$project" --export-release "Android World 30x" "$tmp/unsigned.apk"
bash "$project/tools/chess/build-stockfish-android.sh" "$out/$stockfish_source" "$tmp/stockfish-android" "$ndk"
python3 "$project/tools/chess/package-android-engine.py" "$tmp/unsigned.apk" "$tmp/chess.apk" "$tmp/stockfish-android"
bash "$project/tools/go/build-katago-android.sh" "$tmp/katago-android" "$ndk"
python3 "$project/tools/go/package-katago-android.py" "$tmp/chess.apk" "$tmp/engines.apk" "$tmp/katago-android"
python3 "$project/tools/release/world30-apk-asset.py" prepare "$tmp/engines.apk" "$project/assets/world30/world.bmw" "$tmp/stored.apk"
"$tool/zipalign" -P 16 -f 4 "$tmp/stored.apk" "$tmp/aligned.apk"
openssl rand -hex 32 > "$tmp/password"
# apksigner keeps a separate read cursor per password file path.
cp "$tmp/password" "$tmp/key-password"
keytool -genkeypair -storetype PKCS12 -keystore "$tmp/preview.p12" -storepass:file "$tmp/password" \
  -keypass:file "$tmp/password" -alias world-30x-test -keyalg RSA -keysize 2048 -validity 3650 -dname "CN=Beaver Mayhem 30x experiment"
"$tool/apksigner" sign --ks "$tmp/preview.p12" --ks-key-alias world-30x-test --ks-pass "file:$tmp/password" \
  --key-pass "file:$tmp/key-password" --v4-signing-enabled false --out "$out/$apk" "$tmp/aligned.apk"
unzip -tq "$out/$apk"
python3 "$project/tools/release/world30-apk-asset.py" verify "$out/$apk" "$project/assets/world30/world.bmw"
"$tool/zipalign" -c -P 16 4 "$out/$apk"
"$tool/apksigner" verify --print-certs "$out/$apk" > "$tmp/signature"
badging="$("$tool/aapt2" dump badging "$out/$apk")"
grep -Fq "package: name='$package'" <<< "$badging"
grep -Eq "^native-code: 'arm64-v8a'[[:space:]]*$" <<< "$badging"
if grep -Fq 'android.permission.INTERNET' <<< "$badging"; then echo "Unexpected Android network permission." >&2; exit 1; fi
unzip -Z1 "$out/$apk" > "$tmp/entries"
for entry in lib/arm64-v8a/libgo_katago.so lib/arm64-v8a/libchess_stockfish.so   province_topology.gdc bus_service.gdc metro_orbit.gdc go-katago/main.txt.gz go-katago/human.bin.gz; do
  grep -Fq "$entry" "$tmp/entries"
done
if grep -Eq 'flight_recorder|world_10x_(game|kernel|probe)|/tests/|/tools/bake_world30|/tools/world30_writer|/tools/world30_table_builder|/tools/release/' "$tmp/entries"; then echo "Diagnostic/test content unexpectedly included." >&2; exit 1; fi
{
  printf 'commit=%s\ntree=%s\npackage=%s\narch=arm64-v8a\nchannel=experiment\n' "$(git rev-parse HEAD)" "$(git rev-parse HEAD^{tree})" "$package"
  printf 'signing=ephemeral; uninstall this experiment before installing another run (ordinary Beaver is unaffected)\n'
  printf 'baked_asset_sha256=%s\ngeneration=12\nseed=60\n' "$(sha256sum "$project/assets/world30/world.bmw" | cut -d' ' -f1)"
  grep '^WORLD30_TRANSIT ' "$tmp/metro.log"
  grep '^WORLD30_BAKE ' "$tmp/bake.log"
} > "$out/BUILD.txt"
(cd "$out" && sha256sum "$apk" "$stockfish_source" BUILD.txt QA-10.json QA-30.json > SHA256SUMS && sha256sum -c SHA256SUMS)
