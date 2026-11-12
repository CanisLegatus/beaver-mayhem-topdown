# BEAVER MAYHEM — THE PURSUIT (v0.4.1)

Offline portrait top-down action shooter for Android ARM64 and Linux x86_64. Godot 4.7.2, GDScript, Compatibility renderer.

[Download v0.4.1 on GitHub](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.4.1). Private repository; sign in with access. Releases v0.1.0, v0.2.0, v0.3.0 v0.3.1 and v0.4.0 remain available.

Squads patrol together, share alarms only within their own squad and react to incoming logs. Player logs disappear at the camera edge. Once discovered, they sprint after you and can board Cybertrucks to catch up. Squad identities, wounds and finite ability budgets survive chunk unloading; killed enemies cannot respawn on revisits. Heavy log shots knock enemies into each other. Lumberjacks flank, dodge, occasionally punch logs back and telegraph lethal charges. Engineers throw three blueprints, deploy turrets and support/electric drones. Rare Musk commanders call Cybertruck engineers, orbital fire patterns and temporary shields.

Explore large continuous biomes, varied forest/crop props, settlements and five building footprints, including large courtyard mansions. Inhabited interiors have real collision, furniture, partial room dividers and fading roofs. Villagers, carpenters, cooks and farmers follow short routines and shelter from nearby combat. Only merchants trade. Painted dirt/gravel roads and crossroads replace the old strips. Follow the tavern rumour, find Trump, talk through the comic and watch the jet Roadster take off. Killing every enemy is not required. Death resets the world, money and upgrades.

## Play

Android: install `beaver-mayhem-v0.4.1-arm64.apk` from the release. Same package/signing identity and version code 6 permit updating previous releases. Android 7.0+, ARM64. Left thumb moves; right thumb aims/fires. TALK opens interaction; MAP shows notes. Watch orange attack/impact warnings, cyan reflected logs and road convoys. Trucks can kill instantly.

Linux: extract the archive and run `./BeaverMayhem.x86_64`. WASD moves, mouse aims, left click fires, E talks, M opens map, Escape pauses, R restarts after death/victory. `./BeaverMayhem.x86_64 -- --seed=42` reproduces a world. The menu/pause VISUALS switch reduces rain, particles, shadows, light count, decorative crops and drawing distance without disabling combat.

## Build and verify

```sh
# Runtime PNGs are checked in; optional re-import from saved generated sources:
.venv/bin/python tools/import_imagegen.py
.venv/bin/python tools/import_v04.py
.venv/bin/python tools/audit_art.py
GODOT_BIN=/path/to/godot tools/check.sh
/path/to/godot --headless --path . --fixed-fps 60 --script tests/pursuit_endurance.gd
/path/to/godot --path . --script tests/capture_v04.gd
/path/to/godot --path . --script tests/performance.gd
/path/to/godot --headless --path . --export-debug Android builds/beaver-mayhem-v0.4.1-arm64.apk
/path/to/godot --headless --path . --export-release Linux builds/linux/BeaverMayhem.x86_64
```

Asset tools require Python/Pillow. Export requires matching templates, Java 17, Android SDK and local debug signing configuration. Linux preset uses matching templates under ignored `builds/toolchain/`. APKs, binaries and keys are excluded from source control.

See [testing](docs/TESTING.md), [architecture](docs/ARCHITECTURE.md), [balance](docs/BALANCE.md), [assets](docs/ASSETS.md) and [delivery report](docs/REPORT.md). No phone was connected: POCO X7 Pro performance and physical touch ergonomics remain unverified. Desktop benchmarks and input bots do not establish phone performance or human difficulty.

Source: MIT. Original generated and illustrated art, original synthesized audio; no third-party game assets or runtime network access.
