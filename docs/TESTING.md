# Verification — 2026-11-12

## Completed

- Clean headless Godot import after final code/art changes.
- `godot --headless --path . --script tests/run.gd`: **37/37 checks pass**, exit 0, no runtime errors or shutdown resource warnings in the final run.
- Checks cover HP and HUD, actual walk/shoot/death frames, movement, blocking geometry, simultaneous independent touchscreen fingers and release order, pause, fixed-direction log/axe/blueprint flight, all four rocket phases, bounded turn rate, course lock, swept hits without repeated damage, player damage from enemy projectiles, enemy death, physical pickup, expiration and 100-shot cleanup, navigation between yards, finite encounter completion, victory, defeat and eight consecutive clean restarts. Actor spawns avoid solid obstacles.
- `tests/playthrough.gd` drives normal movement/aim/fire inputs, walks the real map, kills all 17 actual enemies and reaches the exit. Final headless result: victory in 18.95 seconds simulated time, first attempt, HP 75. No teleportation, HP modification, damage modification or forced victories. A competent bot is not a human timing/difficulty benchmark.
- Actual graphical Godot execution using OpenGL Compatibility on AMD Radeon Graphics/Mesa. Inspected menu, all three yard screenshots and a combat frame. Fixed an oversized menu image, added forest dressing/floor detail and integrated distinct action/death frames.
- Recorded a complete 19-second graphical automated playthrough at 540×960, 30 FPS movie output; encoded MP4 for sharing. Recording uses fixed simulation timing and does **not** measure real-phone frame rate.
- Final debug Android export succeeded; independent `apksigner verify --verbose` confirms v2/v3 signatures. APK contains only arm64-v8a native libraries. Package permission dump contains no requested permissions (including no Internet).
- APKs, movie files and signing secrets are excluded from Git. Raw image sources and asset generation scripts are included.

## Not completed

No Android device or emulator was attached. Installation, real touch ergonomics, device audio, Android lifecycle and thermal/frame-time behavior on Poco X7 Pro remain unverified. No claim of measured 60 FPS on Android. Automated touch events validate game input logic, not the physical phone touchscreen.

## Evidence

See `docs/evidence/` for final CLI, graphical and movie logs. `docs/menu.png`, `loading-yard.png`, `timber-works.png`, `executive-yard.png` are engine viewport captures. The Release includes the APK, SHA256SUMS and gameplay.mp4.

An earlier shutdown warning was traced to active audio playback at immediate process exit. Audio shutdown now stops/releases streams, and test teardown waits for the mixer to release resources. Final tests and capture exit cleanly.
