#!/usr/bin/env bash
set -euo pipefail
[[ -n "${ANDROID_HOME:-}" && -n "${JAVA_HOME:-}" ]]
repo="$(git rev-parse --show-toplevel)"
out="$(mkdir -p "${1:-dist}" && realpath "${1:-dist}")"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
umask 077
package=org.canislegatus.beavermayhem.worldpreview108
apk=beaver-mayhem-v0.10.8-world-preview-arm64.apk
tool="$ANDROID_HOME/build-tools/35.0.1"
templates="${GODOT_TEMPLATES_HOME:?}"
mkdir -p "$work/project" "$work/config/godot" "$work/cache" "$work/data/godot"
ln -s "$(realpath "$templates")" "$work/data/godot/export_templates"
export XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
git -C "$repo" archive HEAD | tar -xf - -C "$work/project"
project="$work/project"
version="0.10.8-preview.1"
code=31
sed -i "s|^package/unique_name=.*|package/unique_name=\"$package\"|; s|^package/name=.*|package/name=\"Beaver Mayhem World Preview\"|; s|^package/signed=.*|package/signed=false|; s|^version/code=.*|version/code=$code|; s|^version/name=.*|version/name=\"$version\"|" "$project/export_presets.cfg"
sed -i '/^name="Android"$/a custom_features="district_world_preview"' "$project/export_presets.cfg"
sed -i "s|^config/version=.*|config/version=\"$version\"|" "$project/project.godot"
cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
SETTINGS
CHECKS='panic_routes projectile_draw runtime_loop far_strategy_aggregation campaign_district_world beaver_dam_playthrough outcast_district_playthrough old_hamlet_playthrough' GODOT_BIN="$(command -v godot)" bash "$project/tools/check.sh"
openssl rand -hex 32 > "$work/password"
cp "$work/password" "$work/key_password"
keytool -genkeypair -storetype PKCS12 -keystore "$work/preview.p12" -storepass:file "$work/password" \
  -keypass:file "$work/password" -alias beaver-preview -keyalg RSA -keysize 2048 -validity 3650 \
  -dname 'CN=Beaver Mayhem World Preview 0.10.8'
godot --headless --path "$project" --export-release Android "$work/unsigned.apk"
"$tool/zipalign" -P 16 -f 4 "$work/unsigned.apk" "$work/aligned.apk"
"$tool/apksigner" sign --ks "$work/preview.p12" --ks-key-alias beaver-preview \
  --ks-pass "file:$work/password" --key-pass "file:$work/key_password" --v4-signing-enabled false \
  --out "$out/$apk" "$work/aligned.apk"
unzip -tq "$out/$apk"
"$tool/zipalign" -c -P 16 4 "$out/$apk"
"$tool/apksigner" verify --print-certs "$out/$apk"
badging="$("$tool/aapt2" dump badging "$out/$apk")"
grep -Fq "package: name='$package' versionCode='$code' versionName='$version'" <<< "$badging"
grep -Fq "application-label:'Beaver Mayhem World Preview'" <<< "$badging"
grep -Eq "^native-code: 'arm64-v8a'[[:space:]]*$" <<< "$badging"
! grep -Fq 'android.permission.INTERNET' <<< "$badging"
# Validate packaged project, not just the source checkout. Android exports
# the compressed resource tree under assets/ inside the signed APK.
python3 - "$out/$apk" <<'PYAPK'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as apk:
    paths = apk.namelist()
    assert any(p.endswith("/libgodot_android.so") and "arm64-v8a" in p for p in paths), paths[:30]
    for name in ("province_art", "campaign_districts", "beaver_dam_preview", "district_spacex_preview", "district_preview", "outcast_district_preview", "old_hamlet_preview"):
        assert any(p.endswith("/"+name+".gdc") or p.endswith("/"+name+".gd") for p in paths), name
PYAPK
(cd "$out" && sha256sum "$apk" > SHA256SUMS && sha256sum -c SHA256SUMS)
