# BEAVER MAYHEM — NIGHT SHIFT

Original offline Godot 4 top-down action shooter. A log-launching beaver clears a rain-soaked sawmill occupied by lumberjacks, blueprint-throwing engineers and satirical rocket executives.

## Play

[Download v0.1.0](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.1.0) from the private repository.

Android: install `builds/beaver-mayhem-v0.1-arm64.apk`. Portrait, ARM64. Drag with the left thumb to move; drag with the right thumb to aim and shoot. Both sticks float from the touch origin. Kill all 17 enemies, then enter the northern EXIT. Coins are picked up physically. Pause with the upper-right button.

Linux: open `project.godot` in Godot 4.7.2 or run `godot --path .`. WASD moves, mouse aims, left button fires, Escape pauses; R retries after defeat or victory.

## Build and verify

```sh
python -m venv .venv
.venv/bin/pip install pillow
.venv/bin/python tools/build_assets.py
godot --headless --editor --path . --quit
godot --headless --path . --script tests/run.gd
godot --headless --path . --fixed-fps 60 --script tests/playthrough.gd
godot --path . --script tests/capture.gd
godot --headless --path . --export-debug Android builds/beaver-mayhem-v0.1-arm64.apk
```

Android export needs matching Godot export templates, Java 17, Android SDK/build tools and a debug signing keystore configured in the Godot editor. The APK does not request network access. Source graphics and all asset preparation scripts are included. See `docs/ASSETS.md`, `docs/TESTING.md` and `docs/REPORT.md` for provenance, verification and limitations.

MIT source license. AI-generated original art; no Hotline Miami assets or music. Elon Musk is depicted as a fictionalized satirical game antagonist; no affiliation is claimed.
