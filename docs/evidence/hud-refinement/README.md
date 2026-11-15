# Faction artwork and HUD spacing refinement

Implemented in `scripts/systems/field_hud.gd`:

- SpaceX keeps its recognizable silver X/arc on a navy enamel shield with a
  gold rim, matching the other faction badges. Both faction portrait controls
  now have the same 40×43 logical size.
- The incoming operation's own faction selects the support vehicle pictogram:
  a log armored carrier for beavers, silver Cybertruck for SpaceX, or red troop
  truck for lumberjacks. This reads the actual dispatch's faction, independently
  of the current province owner.
- Current location and province moved up to y=97/120 beside the centered
  reinforcement card. Short province prefix and clipped single-line labels
  keep long names within the available left column.
- Faction command and journal buttons moved to the upper-right, directly below
  pause and above the minimap. Their old left-side area accepts gameplay input.
- Both stick home positions moved 18 logical pixels upward, from height−175
  to height−193. Stick size, sensitivity and floating-touch behavior remain;
  active finger origins are preserved. The lower edge of the resting stick
  now clears the quick slots by 42 logical pixels, previously 24.

## Generated artwork

Built-in image_gen was used for both the shield and coherent three-vehicle
atlas. Source art and exact prompts are retained:

- `assets/ui/source/spacex-shield-v3.png`
- `assets/ui/source/spacex-shield-v3-prompt.txt`
- `assets/ui/source/reinforcement-factions-v2.png`
- `assets/ui/source/reinforcement-factions-v2-prompt.txt`

Runtime assets in `assets/ui/` are `spacex-shield-v3.png` (256×256) and
`reinforcement-{beaver,spacex,redneck}-v2.png` (128×96 each). Preparation only
crops, resizes and pads the generated images, preserving alpha. The workflow is
reproducible through `tools/prepare_ui_assets.py`. Prior icons remain available.

## Verification

Godot 4.7.2, Compatibility renderer, isolated Xvfb/Mesa llvmpipe capture.
Editor import/compilation passed. `tests/field_hud.gd` passed 72 checks, including
actual road-connected dispatches for all three factions, the corresponding
vehicle texture selection, matching badge dimensions, raised location bounds,
relocated command/journal actions, stick clearance, independent twin-stick
movement/fire and releases, retention of held origins, and no item consumption
when dragging a held movement touch over a quick slot. Viewport proportions,
large cash values, battle tickets/capture, live map time, effects and generated
alpha remain covered. Frozen screenshot fixtures explicitly refresh camera/map
state when visiting other provinces.

Existing `input_regression` (8 checks) and `weapon_input` (7 checks) also passed,
including actual projectile damage and shooting after map/journal/dialogue.
Final logs contain no script errors. CPU-only profile: 120 full HUD data/map
refreshes averaged 1.545 ms with 1,069 candidate markers; this excludes drawing
and world simulation.

```sh
xvfb-run -a /home/max/.local/bin/godot --display-driver x11 --path . \
  --script tests/field_hud.gd -- --capture \
  --capture-dir=res://docs/evidence/hud-refinement
```

`reinforcement.png` shows the main layout; `reinforcement-spacex.png` and
`reinforcement-redneck.png` show faction-specific incoming vehicles. Battle
values are controlled visual fixtures; support dispatches use the real fleet
and operation authority. Previous evidence was preserved.

No physical Android device check or APK export was performed. Desktop touch
injection verifies routing; finger comfort and accidental touches on a real
phone still require a physical-device check.
