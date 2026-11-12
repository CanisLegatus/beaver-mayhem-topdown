# Beaver Mayhem v0.3.1 — Illustrated World

Published: [GitHub v0.3.1](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.3.1), 2026-11-12T12:26:15Z. All four uploaded assets match local SHA-256 and size.

Completes the interrupted art refresh on top of the published v0.3 tactical combat and living world. Prior reports and release artifacts remain preserved; v0.3.0 report is `REPORT-v03.md`.

## Delivered

All 59 planned built-in imagegen images are saved with prompts and original alpha in `assets/source/art-refresh/`. The set replaces 30 procedural v0.3 images and adds 29 missing images. Fifty-one original images remain byte-identical. Runtime has 110 PNGs, including overhead canopies, farm/woodland props, Cybertruck, drones/turrets, roofs/floors/walls, new vegetation/workshop props, projectiles, fire/impact/smoke/jet effects, villager/carpenter poses, bridge, windows, coins and puddles. Preparation only crops, scales and pads. Runtime prop proportions and canopy anchors are independent of physics/navigation.

Heavy logs, tactical enemies, reflection/dashes, engineer abilities, reinforcement convoys, orbital patterns/shields, continuous large biomes, varied buildings/interiors, trading and the Trump/comic/Roadster ending remain functional.

## Actual checks

Headless editor import and all ten `tools/check.sh` suites passed after final changes. Art coverage 59/59; integrated 51/51; tactical 40/40; quest reachability 40/40; 96 streaming revisits with maximum nine chunks and 64 enemies. The 100-seed world checks and 25-seed streamed-interior checks passed: 118 entrances, 163 residents and 2284 connected room samples. Biome characteristic linear size remains 3.60× v0.2. Normal-input bot finished seed 1, one attempt, 68.767 simulated seconds, HP 59, 53 kills and ten explored areas.

Inspected the game-scale gallery and real graphical output across 22 captured frames, including world biomes, three chunk-boundary zooms, interiors/NPC, combat abilities, cars and the ending. Puddle brightness was corrected with runtime tint and all scenes captured again. Evidence is stored separately under `evidence/art-refresh/`.

The isolated Linux stress fixture starts 64 real mixed enemies with abilities, rain and shadows. Final result: 60 FPS, median/p95 frame 16.667/16.667 ms, process p95 14.073 ms, physics p95 13.504 ms, 58 field objects and 52 remaining population actors. Extra HP retains test load only. Tests and captures were finished before this timing run.

Android: signed debug APK, package `org.canislegatus.beavermayhem`, version 0.3.1/code 4, Android 7+, ARM64 only. v2/v3 signature verification passed; certificate matches v0.3.0. No runtime permissions. Source atlases, documentation, tests, tools and keys are excluded. Linux x86_64 embedded-data executable passed headless (600 frames) and graphical (600 frames) startup; archive includes game/Godot/third-party notices. SHA-256 values are in the release checksum file and evidence directory.

## Limits

No Android device/emulator is connected. Physical installation/update, touch ergonomics, device audio/suspend behavior, battery/thermal effects and sustained POCO X7 Pro FPS remain unmeasured. Desktop timing and precise bots cannot establish these outcomes or human difficulty. Seed samples are broad but finite. The short pose sets use composite runtime motion rather than full hand-drawn directional animation.

APKs and signing keys are excluded from Git. Exact imagegen prompts and saved paths are recorded in `assets/source/art-refresh/manifest.json`; coverage, hashes, actual logs and screenshots are under `evidence/art-refresh/`.
