# v0.3.1 completion — 2026-11-12

Resumed the existing uncommitted imagegen art refresh. Git history and GitHub list confirmed v0.3.0 already published; earlier releases remain present.

Initial audit found 40 generated images of 59 planned; 19 missing images were already referenced by runtime code. `tools/audit_art.py` and `tests/art_assets.gd` correctly rejected incomplete coverage. Source changes already included overhead prop proportions, new vegetation/workshop decorations, textured interiors, distinct resident art hooks and illustrated projectile/effect hooks.

Before completing art, independently reran the nine gameplay suites: input/phase checks, integrated 51/51, reachability 40/40, 96 streaming revisits, tactical 40/40, 100 deterministic world seeds, actual streamed interiors across 25 additional seeds, biome scale comparison and normal input-driven quest ending. The bot completed seed 1 in one attempt, 68.767 simulated seconds, HP 59, 53 kills and ten explored areas. This is integration coverage, not a human difficulty rating.

Built-in imagegen creates each missing image separately. Exact prompts and source PNGs are saved in `assets/source/art-refresh/`. Preparation only crops, scales and pads; original generated alpha is preserved. No API/CLI fallback or stock images are used.

Android configuration increases to 0.3.1/code 4, preserving the package identity. `adb devices` reports no device; phone installation, touch ergonomics, suspend/audio and sustained thermal/FPS behavior remain unverified.


Final audit: 59/59 generated images; 30 procedural replacements, 29 new images and 51 byte-identical original images, 110 runtime PNGs. Full ten-suite check.sh passed after final runtime changes. Source alpha and preparation provenance passed.

Inspected the complete game-scale gallery and real viewport scenes: forest, field, town, mansion exterior/interior, inhabited tavern, lumberjack flanks, engineer drones/turrets, convoy arrival/reinforcements, orbital shield/warnings/impact/fire, log impact, comic, Roadster and victory; chunk boundaries at three zooms remain captured. Reduced overly bright puddles using runtime teal tint and re-captured all 22 frames. Original source images remain unmodified.

The final standalone Linux stress fixture, run after all CLI/capture jobs exited, reports 60 FPS, frame median/p95 16.667/16.667 ms, process p95 14.073 ms, physics p95 13.504 ms, 58 field objects and 52 population actors. It starts 64 real enemies and uses extra HP only to retain load. This does not establish Android performance or ordinary survival.

Android and Linux exports completed. Verified ARM64-only APK native libraries, no runtime permissions, excluded development resources and matching v0.3.0 signing certificate. Exported Linux passed standalone headless 600-frame and graphical 600-frame startup. Created versioned archives/checksums. Neither APK nor signing keys enter source control.

The first very short forced-quit startup (120 frames) produced transient resource-in-use cleanup warnings. Both exported headless and graphical launches were rechecked for 600 frames with verbose logs: no script errors, engine errors or resource-leak warnings in those completed runs.

Published v0.3.1 at 2026-11-12T12:26:15Z. Verified all four GitHub asset digests and sizes against local files. Prior v0.1.0/v0.2.0/v0.3.0 releases remain present. Source commit: 89dbee885930b60c63d0edf48acaf20f1a4a0b92.
