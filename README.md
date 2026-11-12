# BEAVER MAYHEM — THE GREAT WOOD DEAL (v0.2)

Offline portrait top-down action shooter for Android ARM64 and Linux, built with Godot 4.7.2 / GDScript / Compatibility renderer.

[Download APK from GitHub Release v0.2.0](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.2.0). Repository and releases are private. The original v0.1 release is preserved.

## Play

Install `builds/beaver-mayhem-v0.2-arm64.apk` on Android 7.0+ ARM64. Left thumb moves; right thumb aims and fires. HUD/action touches do not fire. Tap TALK near a friendly character, MAP to consult field notes, or pause in the upper-right corner.

Start by the southern river. Follow the tavern compass, enter through the south door and talk to the keeper for a rumour. Loot coins physically; buy healing and log damage/fire rate upgrades. Find the unique Trump NPC and interact explicitly. Complete the illustrated comic and watch the rocket-powered Roadster depart. Killing every enemy is **not** required. Death loses cash, upgrades and exploration, and retry generates a new seed.

Linux: `godot --path .`; WASD, mouse aim, left click, E interact, M map, Escape pause, R new attempt after death/victory. Reproduce a starting world with `godot --path . -- --seed=42`.

## Build and check

```sh
python -m venv .venv
.venv/bin/pip install pillow
.venv/bin/python tools/build_assets.py
.venv/bin/python tools/prepare_v02.py
GODOT_BIN=/path/to/godot tools/check.sh
/path/to/godot --path . --script tests/capture.gd
/path/to/godot --path . --script tests/performance.gd
/path/to/godot --headless --path . --export-debug Android builds/beaver-mayhem-v0.2-arm64.apk
```

Export needs matching Godot templates, Java 17, Android SDK/build tools and a local debug keystore configured in Godot. No keys/APKs are committed. No network is used by the game. See [testing](docs/TESTING.md), [architecture](docs/ARCHITECTURE.md), [asset provenance](docs/ASSETS.md) and [delivery report](docs/REPORT.md).

Source code: MIT. Original generated art and original synthesized audio; no Hotline Miami assets or music.
