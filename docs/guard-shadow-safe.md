# Guard: cull unseen shadow submissions without changing the image

Approved base: polished night shift, `d924412796196450b8b837433be6f8a3eb4291bb`.

Only the pre-existing enclosed booth dressing stops casting shadows when the gameplay camera is **settled** facing the rear drive, door or delivery tray (including the claim panel). The booth shell, roof, goods, courier, vehicle, light sources, and their shadows are untouched. The dressing itself remains visible to the renderer; its exact per-mesh shadow mode is saved and restored synchronously before any camera tween, on return to the desk, and on teardown. No gameplay or asset changes. Native render extent, antialiasing, materials, texture settings, lights, shadow range, and cascade count stay unchanged.

## Native comparison

Godot 4.8 Compatibility, desktop high-quality settings, Mesa llvmpipe. Entered via the real public shift menu using touch input. After checking actual camera navigation, used stationary A/B pairs of the same physical framebuffer, same actor positions, lights and camera. Captured decoded RGBA from the live guard viewport. The full wide run hit the test harness wall limit after 12 comparisons, all exact; a second run completed blackout and dawn at its own native physical window size (90/90, 11 exact comparisons). Across both runs, 23/23 images matched pixel-for-pixel, including different bag angles, open door and front/desk restoration. The widescreen 2048×921 window correctly rendered the guard rectangle at 2048×735, and the 960×432 window rendered at 960×345, both with native 2× MSAA.

| Native sample | Render calls | Shadow triangles |
|---|---:|---:|
| Dusk drive, 2048×735 guard pixels | 1092 → 940 | 788,514 → 416,230 |
| Dusk door, 2048×735 guard pixels | 1288 → 1136 | 1,020,148 → 645,160 |
| Dusk bag, 2048×735 guard pixels | 1002 → 850 | 936,592 → 561,604 |
| Night bag, 2048×735 guard pixels | 1205 → 1053 | 1,028,814 → 653,826 |
| Dawn bag, 960×345 guard pixels | 1205 → 1053 | 865,526 → 535,282 |
| Return to desk, 960×345 guard pixels | 562 → 562 | 149,256 → 149,256 |

Reproduce on a graphical host: `godot --path . --script tests/guard_shadow_safe.gd -- capture=/path/to/existing/folder`. For software rendering, `small late` selects the 960×432 physical window and blackout/dawn fixtures. These arguments change the test window size only, not the game's graphics settings or export preset.

The complete release guard smoke list passed locally in headless Godot 4.8, including shift entry, lamp repair, voice playback, pantry, coffee, weather, and radio. The old chase-voice test now supplies the intended command-ready satiety before each voice assertion, isolating the recorded chase cue from new hunger state; its original assertions remain in place. The separate supply/radio/physical sack tests passed. This is measured GPU submission work on the software host, not a physical Android FPS result. No low-shadow, resolution, light, or MSAA downgrade is enabled.
