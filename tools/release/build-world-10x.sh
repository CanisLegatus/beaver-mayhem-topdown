#!/usr/bin/env bash
set -euo pipefail
out="$(mkdir -p "${1:-dist}" && realpath "${1:-dist}")"
repo="$(git rev-parse --show-toplevel)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
umask 077
package='org.canislegatus.beavermayhem.world10x'
apk='beaver-mayhem-world-10x-experiment-arm64.apk'
stockfish_source='stockfish-19-source.tar.gz'
: "${ANDROID_HOME:?}" "${JAVA_HOME:?}" "${GODOT_TEMPLATES_HOME:?}"
tool="$ANDROID_HOME/build-tools/35.0.1"
ndk="${ANDROID_NDK_HOME:-$ANDROID_HOME/ndk/28.2.13676358}"
mkdir -p "$tmp/project" "$tmp/config/godot" "$tmp/cache" "$tmp/data/godot"
ln -s "$(realpath "$GODOT_TEMPLATES_HOME")" "$tmp/data/godot/export_templates"
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
(cd "$repo" && git archive HEAD) | tar -xf - -C "$tmp/project"
project="$tmp/project"
grep -Fxq 'custom_features="district_world_preview,world_10x_experiment"' "$project/export_presets.cfg"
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
check world_10x_kernel "$tmp/kernel.log"
grep -Fq 'PASS packed decor' "$tmp/kernel.log"
check world_10x_game "$tmp/cancel.log" -- --world10x-background-proof --seed=42 --cancel
grep -Fq 'PASS shutdown retires cancelled generation handle' "$tmp/cancel.log"
if grep -Eq 'were leaked at exit|resources still in use' "$tmp/cancel.log"; then exit 1;fi
check world_10x_game "$tmp/game.log" -- --world10x-background-proof --seed=42
grep -Fq 'PASS loading processes frames and joins the worker' "$tmp/game.log"
grep -Fq 'PASS live atlas zoom' "$tmp/game.log"
godot --headless --path "$project" --export-release "Android World 10x" "$tmp/unsigned.apk"
bash "$project/tools/chess/build-stockfish-android.sh" "$out/$stockfish_source" "$tmp/stockfish-android" "$ndk"
python3 "$project/tools/chess/package-android-engine.py" "$tmp/unsigned.apk" "$tmp/chess.apk" "$tmp/stockfish-android"
bash "$project/tools/go/build-katago-android.sh" "$tmp/katago-android" "$ndk"
python3 "$project/tools/go/package-katago-android.py" "$tmp/chess.apk" "$tmp/engines.apk" "$tmp/katago-android"
"$tool/zipalign" -P 16 -f 4 "$tmp/engines.apk" "$tmp/aligned.apk"
openssl rand -hex 32 > "$tmp/password"
# apksigner keeps a separate read cursor per password file path.
cp "$tmp/password" "$tmp/key-password"
keytool -genkeypair -storetype PKCS12 -keystore "$tmp/preview.p12" -storepass:file "$tmp/password" \
  -keypass:file "$tmp/password" -alias world-10x-test -keyalg RSA -keysize 2048 -validity 3650 -dname "CN=Beaver Mayhem 10x experiment"
"$tool/apksigner" sign --ks "$tmp/preview.p12" --ks-key-alias world-10x-test --ks-pass "file:$tmp/password" \
  --key-pass "file:$tmp/key-password" --v4-signing-enabled false --out "$out/$apk" "$tmp/aligned.apk"
unzip -tq "$out/$apk"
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
if grep -Eq 'flight_recorder|world_10x_(game|kernel|probe)' "$tmp/entries"; then echo "Diagnostic/test content unexpectedly included." >&2; exit 1; fi
{
  printf 'commit=%s\ntree=%s\npackage=%s\narch=arm64-v8a\nchannel=experiment\n' "$(git rev-parse HEAD)" "$(git rev-parse HEAD^{tree})" "$package"
  printf 'signing=ephemeral; uninstall this experiment before installing another run (ordinary Beaver is unaffected)\n'
  grep -E '^BOOT_MS|^BUS_DOOR_TO_DOOR|^TRANSIT|^LOADING_FRAMES' "$tmp/game.log"
} > "$out/BUILD.txt"
(cd "$out" && sha256sum "$apk" "$stockfish_source" BUILD.txt > SHA256SUMS && sha256sum -c SHA256SUMS)
