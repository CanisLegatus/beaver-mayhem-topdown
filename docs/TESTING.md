# v0.2 verification — 2026-11-12

## Reproduce

`GODOT_BIN=/path/to/godot tools/check.sh` imports the project and runs six CLI suites. It stops on nonzero exit or a Godot script/error/failure line. Logs are written under `builds/qa/`. Run `tests/capture.gd` graphically for screenshots and `tests/performance.gd` graphically for a ten-second stress fixture.

## Completed checks

- **8 input regressions:** emulated touch/mouse isolation, independent IDs, left drag preserving aim, cancellation, release ordering, HUD exclusion, real Linux mouse and focus reset.
- **3 compact combat checks:** lethal axe configuration, measured startup arc remaining within 180 units laterally, finite rocket life.
- **51 integrated acceptance assertions:** seeded reproducibility; 40 seeds with all four biomes and connected corridors; safe river/forest start; bounded streaming; original neutral NPC frames; actual movement without touch-triggered firing; physical doorway entry; roof fading/restoration; clear furniture aisles; explicit paused interaction; paid healing and upgrades; affordability and purchase debounce; real rocket-through-wall/player contact; normal log world collision; fixed non-homing projectiles; actual upgraded damage and firing cooldown; rocket turn limit/course lock; FOV/LOS memory without omniscience; unload/repopulation; persistent unique Trump; explicit comic interaction/page flow; actual boarding/takeoff before victory; actual lethal lumberjack melee; full fresh-seed death reset; repeat restart and 100-projectile cleanup; bounded light pool.
- **40/40 NPC navigation paths over 20 additional seeds:** chunk crossroads reach both tavern and Trump, including interior door routes.
- **96 streamed traversal/revisit fixtures:** at most nine chunks; observed active population stayed below the cap of 48; unique Trump identity persisted. Static memory remained approximately 63–64 MB in the reported headless run and did not grow with visits. These are fixture traversals, not a claim of human travel.
- **Normal input-driven quest completion:** seed 1, first attempt, 26.4 simulated seconds, HP 75, 23 kills and nine explored chunks. The bot walks through real collisions, interacts with the tavern, follows the quest, advances the comic and waits for actual takeoff. No teleports, extra HP, forced damage or forced victory in this test.
- **Graphical Linux stress:** 48 active enemies, real AI/projectiles, rain, lights and shadows. Measured 60 FPS on AMD Radeon Graphics/Mesa; frame median/p95 about 16.67 ms, process p95 15.419 ms and physics p95 4.734 ms in the final fixture. The benchmark alone uses explicitly raised fixture HP so a lethal axe does not terminate the load. This is not a gameplay survival result.
- **Graphical inspection:** actual viewport screenshots of menu, river start, taller phone aspect, entered tavern, trade, exploration map, rocket, comic, Roadster takeoff and victory. Fixed menu/anchor layout, neutral actor scale, obscured exhaust, NPC overlap and chunk-exit oscillation found during iteration. No v0.2 video recording was needed.
- **Android export:** signed ARM64 debug APK, same package ID and version code 2 for updating v0.1. Independently checked signature, native ABI, manifest permissions and checksum. Raw atlases/docs/tests and signing secrets are excluded.

## Performance interpretation and limits

Keeping immutable textures alive reduced the observed 96-visit Linux worst chunk build from roughly 70 ms to roughly 1.1–1.3 ms. Generation data took roughly 7–8 ms on this machine. These are desktop measurements, not Android guarantees. Final raw measurements are preserved under `docs/evidence/v02/`.

No phone or emulator was connected. Actual Android installation, real touchscreen ergonomics, app background/foreground behavior, audio routing, battery/thermal behavior and measured 60 FPS on Poco X7 Pro remain unverified. Screenshots at a taller viewport check layout logic, not physical phone use. Human difficulty testing remains outstanding.
