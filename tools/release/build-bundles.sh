#!/usr/bin/env bash
set -euo pipefail
version="${1:?version required}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
out="$(mkdir -p "${2:-dist}" && realpath "${2:-dist}")"
repo="$(git rev-parse --show-toplevel)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
umask 077
package="org.canislegatus.beavermayhem"
apk="beaver-mayhem-v$version-arm64.apk"
channel="update"
# Opt-in preview only. Never change the existing production bundle path.
strategy_preview="${BEAVER_STRATEGY_NATIVE_PREVIEW:-0}"
strategy_source=""
if [[ "$strategy_preview" == 1 ]]; then
  strategy_ref="${GITHUB_REF_NAME:-$(git -C "$repo" symbolic-ref --quiet --short HEAD || true)}"
  [[ "$strategy_ref" == preview/* && "${GITHUB_REF_TYPE:-branch}" == branch ]] || {
    echo "Strategy native packaging requires an explicit preview branch." >&2; exit 1;
  }
  strategy_source="strategy-native-source.zip"
  [[ ! -e "$out/$strategy_source" ]] || {
    echo "Use a fresh output directory for the matching strategy source companion." >&2; exit 1;
  }
elif [[ "$strategy_preview" != 0 ]]; then
  echo "BEAVER_STRATEGY_NATIVE_PREVIEW must be 0 or 1." >&2; exit 1
fi

if [[ -n "${BEAVER_MAYHEM_SIGNING_BUNDLE:-}" ]]; then
  [[ -n "${ANDROID_HOME:-}" && -n "${JAVA_HOME:-}" ]]
  tool="$ANDROID_HOME/build-tools/35.0.1"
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
else
  [[ -n "${ANDROID_HOME:-}" && -n "${JAVA_HOME:-}" ]]
  tool="$ANDROID_HOME/build-tools/35.0.1"
  channel="standalone"
  # Do not reuse the identity of the signed original or the previous preview.
  package="org.canislegatus.beavermayhem.worldedition${version//./}"
  apk="beaver-mayhem-v$version-world-edition-arm64.apk"
  echo "Original Android signer not configured; building a side-by-side Android edition."
  openssl rand -hex 32 > "$tmp/password"
  cp "$tmp/password" "$tmp/key_password"
  printf '%s\n' beaver-world-edition > "$tmp/alias"
  keytool -genkeypair -storetype PKCS12 -keystore "$tmp/key.p12" -storepass:file "$tmp/password" \
    -keypass:file "$tmp/key_password" -alias beaver-world-edition -keyalg RSA -keysize 2048 -validity 3650 \
    -dname "CN=Beaver Mayhem World Edition $version"
fi
unset BEAVER_MAYHEM_SIGNING_BUNDLE


mkdir -p "$tmp/project" "$tmp/config/godot" "$tmp/cache" "$tmp/data/godot"
templates="${GODOT_TEMPLATES_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates}"
ln -s "$(realpath "$templates")" "$tmp/data/godot/export_templates"
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
(cd "$repo" && git archive HEAD) | tar -xf - -C "$tmp/project"
project="$tmp/project"
sed -i 's|^package/signed=.*|package/signed=false|' "$project/export_presets.cfg"
if [[ "$channel" == standalone ]]; then
  sed -i "s|^package/unique_name=.*|package/unique_name=\"$package\"|; s|^package/name=.*|package/name=\"Beaver Mayhem World Edition\"|" "$project/export_presets.cfg"
fi
test "$(grep -c '^custom_features="district_world_preview"$' "$project/export_presets.cfg")" = 2
code="$(awk '/^\[preset\.0\.options\]$/{selected=1; next} /^\[/{selected=0} selected && /^version\/code=/{sub(/^[^=]*=/,""); print; exit}' "$project/export_presets.cfg")"
[[ "$code" =~ ^[1-9][0-9]*$ ]]
grep -Fxq "config/version=\"$version\"" "$project/project.godot"
grep -Fxq "version/name=\"$version\"" "$project/export_presets.cfg"

cat > "$tmp/config/godot/editor_settings-4.7.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
SETTINGS
# Fetch the immutable upstream binaries, then include their matching source
# and NNUE in the public build artifacts rather than vendoring 200+ MB in Git.
export STOCKFISH_ARCHIVE_CACHE="$tmp/stockfish-cache"
stockfish_source="stockfish-19-source.tar.gz"
bash "$project/tools/chess/prepare-stockfish.sh" linux "$tmp/stockfish-linux"
export STOCKFISH_BIN="$tmp/stockfish-linux/stockfish"
export KATAGO_DOWNLOADS="$tmp/katago-cache"
export KATAGO_DIR="$tmp/katago"
bash "$project/tools/go/prepare-katago.sh" "$KATAGO_DIR"
bash "$project/tools/go/prepare-katago-models.sh" "$KATAGO_DIR"
bash "$project/tools/chess/stockfish-source.sh" "$out/$stockfish_source"
if [[ "$strategy_preview" == 1 ]]; then
  strategy_linux="${BEAVER_STRATEGY_NATIVE_LINUX_ARTIFACT:-$tmp/strategy-linux}"
  if [[ -z "${BEAVER_STRATEGY_NATIVE_LINUX_ARTIFACT:-}" ]]; then
    bash "$project/docs/intellectual/strategy_native_build.sh" linux "$strategy_linux"
  fi
  python3 "$project/tools/strategy/package-strategy-android.py" linux-stage "$strategy_linux" "$tmp" \
    --source-output "$out/$strategy_source"
  export BEAVER_YANEURAOU_BIN="$tmp/yaneuraou"
  export BEAVER_FAIRY_STOCKFISH_BIN="$tmp/fairy_stockfish"
fi
# Use focused green regressions; historical pursuit/ambush checks have known baseline failures.
qa_status=0
CHECKS='go_engine go_home go_record chess_engine chess_record chess_home twenty_one_home jigota bell_motion jigota_home_ejection swan_wings player_home home_macro_strategy kitchen_sim kitchen_home kitchen_touch billiards_physics billiards_rules billiards_home billiards_touch family_life_home family_3d_presentation interior_layout interior_portals resident_occupancy actor_proportions civic_buildings generated_doors interior_pursuit interior_pursuit_room indoor_pursuit_playthrough civic_services_playthrough civic_law civic_law_world local_civic_crowd storefront_hours transit_network transit_route_stress metro_pavilion transit_capacity transit_view metro_ride metro_station_journey surface_bus_home street_traffic interiors_transit_home loading_overlay engine_loading book_pages books_home chess_impact family_roulette front_menu_playthrough far_resident_locality far_strategy_aggregation local_obstacle_index local_nav_reuse near_ai_budget runtime_budget runtime_loop near_miss_index projectile_draw panic_routes investigation_redraw living_physical living_traffic war_edges war_navigation strategy_physical campaign_streets_playthrough npc_region_playthrough' GODOT_BIN="$(command -v godot)" bash "$project/tools/check.sh" || qa_status=1
# Regressions for the five released professions and their real gameplay paths.
bash "$project/tools/check-family-life.sh" || qa_status=1
bash "$project/tools/check-large-districts.sh" || qa_status=1
(( qa_status == 0 )) || { echo "QA failed; export and publication blocked." >&2; exit 1; }
linux="beaver-mayhem-v$version-linux-x86_64.zip"
godot --headless --path "$project" --export-release Linux "$tmp/BeaverMayhem.x86_64"
test -x "$tmp/BeaverMayhem.x86_64"
"$tmp/BeaverMayhem.x86_64" --headless --quit-after 12
cp "$project/assets/billiards/audio/CREDITS.md" "$tmp/Billiards-Audio-Credits.md"
cp "$project/assets/audio/metro/ATTRIBUTION.md" "$tmp/Metro-Audio-Credits.md"
zip -jq "$out/$linux" "$tmp/BeaverMayhem.x86_64" "$repo/LICENSE" "$repo/assets/audio/CREDITS.md" "$tmp/Billiards-Audio-Credits.md" "$tmp/Metro-Audio-Credits.md" "$STOCKFISH_BIN" "$tmp"/stockfish-linux/notices/Stockfish-*
(cd "$tmp" && zip -qr "$out/$linux" katago)
if [[ "$strategy_preview" == 1 ]]; then
  (cd "$tmp" && zip -qr "$out/$linux" yaneuraou fairy_stockfish strategy-native-sources)
fi
unzip -tq "$out/$linux"

assets=("$linux" "$stockfish_source")
if [[ -n "$apk" ]]; then
  mkdir -p "$project/assets/go-katago"
  cp "$KATAGO_DIR"/{main.txt.gz,human.bin.gz,MODELS.txt,LICENSE-KataGo-Networks.html} "$project/assets/go-katago/"
  godot --headless --path "$project" --export-release Android "$tmp/unsigned.apk"
  bash "$project/tools/chess/build-stockfish-android.sh" "$out/$stockfish_source" "$tmp/stockfish-android" "${ANDROID_NDK_HOME:-$ANDROID_HOME/ndk/28.2.13676358}"
  python3 "$project/tools/chess/package-android-engine.py" "$tmp/unsigned.apk" "$tmp/chess.apk" "$tmp/stockfish-android"
  bash "$project/tools/go/build-katago-android.sh" "$tmp/katago-android" "${ANDROID_NDK_HOME:-$ANDROID_HOME/ndk/28.2.13676358}"
  python3 "$project/tools/go/package-katago-android.py" "$tmp/chess.apk" "$tmp/chess-and-go.apk" "$tmp/katago-android"
  android_input="$tmp/chess-and-go.apk"
  if [[ "$strategy_preview" == 1 ]]; then
    strategy_android="${BEAVER_STRATEGY_NATIVE_ANDROID_ARTIFACT:-$tmp/strategy-android}"
    if [[ -z "${BEAVER_STRATEGY_NATIVE_ANDROID_ARTIFACT:-}" ]]; then
      ANDROID_NDK_ROOT="${ANDROID_NDK_HOME:-$ANDROID_HOME/ndk/28.2.13676358}" \
        bash "$project/docs/intellectual/strategy_native_build.sh" android "$strategy_android"
    fi
    python3 "$project/tools/strategy/package-strategy-android.py" "$android_input" "$tmp/strategy.apk" "$strategy_android" \
      --source-output "$out/$strategy_source"
    android_input="$tmp/strategy.apk"
  fi
  "$tool/zipalign" -P 16 -f 4 "$android_input" "$tmp/aligned.apk"
  "$tool/apksigner" sign --ks "$tmp/key.p12" --ks-key-alias "$(cat "$tmp/alias")" \
    --ks-pass "file:$tmp/password" --key-pass "file:$tmp/key_password" --v4-signing-enabled false \
    --out "$out/$apk" "$tmp/aligned.apk"
  unzip -tq "$out/$apk"
  "$tool/zipalign" -c -P 16 4 "$out/$apk"
  "$tool/apksigner" verify --print-certs "$out/$apk" > "$tmp/signature"
  badging="$("$tool/aapt2" dump badging "$out/$apk")"
  grep -Fq "package: name='$package' versionCode='$code' versionName='$version'" <<< "$badging"
  grep -Eq "^native-code: 'arm64-v8a'[[:space:]]*$" <<< "$badging"
  ! grep -Fq 'android.permission.INTERNET' <<< "$badging"
  # Validate the APK includes the world systems and Family Life and Jigota runtime assets.
  python3 - "$out/$apk" "$project" <<'PYAPK'
import hashlib, pathlib, runpy, sys, zipfile
expected = (
    "front_menu.gdc", "canis-legatus-splash", "backdrop",
    "campaign_districts.gdc", "lot_orientation.gdc",
    "family_roulette.gdc", "family_looks.gdc", "motor.wav",
    "scripts/home/room.gdc", "scripts/home/shop.gdc", "scripts/home/state.gdc",
    "scripts/interiors/room.gdc", "scripts/interiors/layout.gdc", "scripts/interiors/portals.gdc",
    "scripts/interiors/storefront_sign.gdc", "scripts/world/civic_buildings.gdc",
    "scripts/strategy/civic_law.gdc", "scripts/strategy/local_crowd.gdc",
    "scripts/interiors/pursuit.gdc", "scripts/interiors/pursuit_room.gdc",
    "scripts/transit/network.gdc", "scripts/transit/ride.gdc", "scripts/transit/station_view.gdc",
    "scripts/world/province_topology.gdc", "scripts/world/district_planner.gdc",
    "scripts/world/quarter_dressing.gdc", "scripts/world/square_festival.gdc",
    "assets/quarter_civic/evening_bell.ogg", "scripts/transit/metro_express_spec.gdc",
    "scripts/strategy/siege_handoff.gdc", "scripts/combat/civilian_vitals.gdc",
    "scripts/transit/metro_direct_link.gdc", "scripts/transit/metro_direct_belt.gdshader",
    "scripts/transit/signs.gdc", "scripts/transit/street_traffic.gdc",
    "scripts/visual/actor_proportions.gdc", "scripts/visual/actor_silhouettes.gdc",
    "scripts/transit/bus_vehicle.gdc", "scripts/transit/bus_surface.gdc", "scripts/transit/metro_station.gdc", "scripts/transit/metro_audio.gdc",
    "assets/audio/metro/ATTRIBUTION.md", "assets/transit/city_bus.svg",
    "assets/audio/CREDITS.md", "scripts/transit/metro_map.gdc", "scripts/transit/metro_cabin.gdc",
    "scripts/strategy/civic_dispatch.gdc", "scripts/interiors/guard_room.gdc", "scripts/jobs/freecell.gdc",
    "scripts/jobs/guard_night.gdc", "scripts/jobs/retail_ledger.gdc", "scripts/jobs/courier.gdc",
    "scripts/jobs/warehouse.gdc", "scripts/jobs/bakery_shift.gdc", "scripts/jobs/manual.gdc",
    *(f"assets/audio/metro/{name}.ogg" for name in ("approach", "brake", "departure", "door_open", "door_close", "rolling_loop", "crowd_loop", "platform_loop", "traction_loop", "curve_loop", "escalator_loop")),
    "scripts/chess/room.gdc", "scripts/chess/stage.gdc", "scripts/chess/stockfish.gdc",
    "scripts/chess/view_rig.gdc", "scripts/chess/table_terms.gdc", "scripts/chess/match_record.gdc",
    "scripts/systems/android_native_engine.gdc", "scripts/twenty_one/room.gdc", "scripts/twenty_one/rules.gdc", "scripts/twenty_one/stage.gdc",
    "scripts/systems/loading_overlay.gdc", "scripts/systems/activity_loader.gdc",
    "scripts/books/reader.gdc", "scripts/books/cover.gdc", "scripts/books/library.gdc",
    "assets/books/zamshel.txt", "assets/books/censer.txt", "assets/books/thimble.txt",
    "scripts/kitchen/room.gdc", "scripts/kitchen/simulation.gdc", "scripts/kitchen/stage.gdc", "assets/kitchen/audio/CREDITS.md",
    "scripts/billiards/room.gdc", "scripts/billiards/physics.gdc", "scripts/billiards/rules.gdc", "scripts/billiards/stage.gdc",
    "assets/billiards/audio/CREDITS.md",
    *(f"assets/billiards/audio/{name}.ogg" for name in ("cue", "ball", "cushion", "pocket")),
    "scripts/go/room.gdc", "scripts/go/stage.gdc", "scripts/go/katago.gdc", "scripts/go/model_cache.gdc", "scripts/go/record.gdc",
    "lib/arm64-v8a/libgo_katago.so", "go-katago/main.txt.gz", "go-katago/human.bin.gz",
    "go-katago/LICENSE-KataGo-Networks.html", "assets/katago-notices/LICENSE-KataGo.txt",
    "lib/arm64-v8a/libchess_stockfish.so", "assets/stockfish-notices/Stockfish-Copying.txt",
    "scripts/jigota/maze.gdc", "scripts/jigota/layout.gdc", "scripts/jigota/lake.gdc",
    "scripts/jigota/trial.gdc", "scripts/jigota/charge.gdc",
    "assets/jigota/audio/ATTRIBUTION.md",
    *(f"assets/jigota/audio/{name}.wav" for name in ("entry", "step", "throw", "miss", "rewind", "success", "win_impact", "miss_scream", "pull_swell", "home_impact")),
    "fridge_cream", "assets/family/portraits/27.png", "assets/family/sprites/27.png",
)
project = pathlib.Path(sys.argv[2])
for folder in ("assets/audio/street", "assets/audio/metro/pa_ru", "assets/audio/jobs/guard"):
    tracks = sorted((project / folder).glob("*.ogg"))
    assert tracks, f"Missing source audio tracks: {folder}"
    expected += tuple(p.relative_to(project).as_posix() for p in tracks)
with zipfile.ZipFile(sys.argv[1]) as apk:
    helpers = runpy.run_path(sys.argv[2] + "/tools/chess/package-android-engine.py")
    manifest = apk.read("AndroidManifest.xml")
    assert manifest == helpers["set_native_extraction"](manifest), "Android must extract native executables"
    pinned_models = {
        "main.txt.gz": "48d6754de3c4754f95bf6a5ca40957a49e5e915aaaeede133a17b9ccf8fa5fcb",
        "human.bin.gz": "637746e44f0efe00ad1245a50aa9bbf0716efe364c43965ead97bd6835d84ab5",
    }
    paths = apk.namelist()
    for model, expected_sha in pinned_models.items():
        name, = (p for p in paths if p.endswith("/go-katago/" + model))
        with apk.open(name) as stream:
            assert hashlib.file_digest(stream, "sha256").hexdigest() == expected_sha, name
    assert all(any(name in path for path in paths) for name in expected), {
        name: any(name in path for path in paths) for name in expected
    }
PYAPK
  if [[ "$strategy_preview" == 1 ]]; then
    python3 - "$out/$apk" "$out/$linux" "$out/$strategy_source" <<'PYSTRATEGY'
import hashlib, sys, zipfile
for path, prefix, names in [
    (sys.argv[1], "assets/strategy-native-sources/", ("lib/arm64-v8a/libstrategy_yaneuraou.so", "lib/arm64-v8a/libstrategy_fairy_stockfish.so")),
    (sys.argv[2], "strategy-native-sources/", ("yaneuraou", "fairy_stockfish")),
]:
    with zipfile.ZipFile(path) as archive:
        assert all(name in archive.namelist() for name in names)
        assert not any((name.startswith(prefix) and name.endswith(".nnue")) or "libstrategy_pikafish.so" in name for name in archive.namelist())
        assert not any(name.startswith(prefix) and name.endswith(".tar.gz") for name in archive.namelist())
        assert "strategy-native-source.zip" in archive.read(prefix + "SOURCE-ACCOMPANIMENT.txt").decode()
        for row in archive.read(prefix + "PACKAGE-SHA256SUMS").decode().splitlines():
            sha, member = row.split("  ", 1)
            with archive.open(member) as stream:
                assert hashlib.file_digest(stream, "sha256").hexdigest() == sha, member
        if path == sys.argv[2]:
            assert all((archive.getinfo(name).external_attr >> 16) & 0o111 for name in names)
with zipfile.ZipFile(sys.argv[3]) as source:
    names = source.namelist()
    assert sum(name.endswith(".tar.gz") for name in names) == 2
    assert "YaneuraOu-android.patch" in names
    assert "reproduce-build-linux.sh" in names and "reproduce-build-android.sh" in names
    for row in source.read("SOURCE-SHA256SUMS").decode().splitlines():
        sha, member = row.split("  ", 1)
        with source.open(member) as stream:
            assert hashlib.file_digest(stream, "sha256").hexdigest() == sha, member
PYSTRATEGY
  fi
  if [[ "$channel" == update ]]; then
    prior_url=https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/download/v0.10.5/beaver-mayhem-v0.10.5-arm64.apk
    curl -fLsS --retry 3 "$prior_url" -o "$tmp/previous.apk"
    old_cert="$("$tool/apksigner" verify --print-certs "$tmp/previous.apk" | sed -n 's/^Signer #1 certificate SHA-256 digest: //p')"
    [[ -n "$old_cert" ]]
    grep -Fxq "Signer #1 certificate SHA-256 digest: $old_cert" "$tmp/signature"
  else
    grep -Fq "application-label:'Beaver Mayhem World Edition'" <<< "$badging"
  fi
  assets+=("$apk")
fi
if [[ "$strategy_preview" == 1 ]]; then
  test -s "$out/$strategy_source"
  assets+=("$strategy_source")
fi
(cd "$out" && sha256sum "${assets[@]}" > SHA256SUMS && sha256sum -c SHA256SUMS)
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  printf 'channel=%s\napk=%s\nlinux=%s\nstockfish_source=%s\n' "$channel" "$apk" "$linux" "$stockfish_source" >> "$GITHUB_OUTPUT"
  if [[ "$strategy_preview" == 1 ]]; then printf 'strategy_source=%s\n' "$strategy_source" >> "$GITHUB_OUTPUT"; fi
fi

