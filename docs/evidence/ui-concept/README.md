# Concept HUD integration

Implemented against the root `ui_concept.png`. The working HUD is in
`scripts/systems/field_hud.gd`, mounted by `scripts/systems/interface.gd`.
The shared dark metal/gold button theme also applies to existing menus.

New artwork was generated with the built-in image_gen tool, then cropped and
resized with its original alpha preserved. Runtime files are in `assets/ui/`.
Source atlases and exact final prompts are preserved in
`assets/ui/source/{emblems.png,items.png,prompt.txt,items-prompt.txt}`.
`tools/prepare_ui_assets.py` reproduces the runtime crops. `.gdignore` excludes
the source artwork from Godot import/export.

## Behavior

- Three faction emblems, player portrait, wooden launcher, reinforcement truck,
  medkit, tonic, tools and backpack: ten generated runtime textures.
- The faction banner uses live local battle tickets and capture progress.
  Outside a battle it displays faction identity and the world clock.
- Health, money, armor, inventory quantities, weapon upgrades and effect timers
  read existing game state. Quick slots invoke the existing inventory actions.
- Reinforcements read real dispatch operations and persistent fleet routes.
  The approximate travel time reflects route distance and vehicle model speed;
  traffic, combat and unloading can change actual arrival time.
- The circular minimap uses local buildings, roads, NPCs, fleet vehicles,
  headquarters, the target and player aim. It refreshes its data at 5 Hz and
  opens the existing complete live map when pressed.
- HUD hit testing follows the actual control transform. Gameplay controls hide
  over menus/dialogs; the map continues strategic simulation.
- The exploration bar displays explored chunks. The implementation does not
  invent ammo, grenades or an experience system from the reference image.

## Verification

`tests/field_hud.gd`: real game initialization, health/cash/quantity binding,
touch plus emulated GUI mouse pairs, actual healing consumption, independent
two-finger movement/fire, releases, battle ticket/capture fixtures, a real
road-connected reinforcement dispatch, alternate faction pair, bounds/hit
testing at 540×1200, 540×880 and 960×540, opening the complete map, live time,
journal access, alpha on all ten textures and actual effect timers.

Final rendered run: `xvfb-run -a /home/max/.local/bin/godot --display-driver x11
--path . --script tests/field_hud.gd -- --capture`, Godot 4.7.2, Compatibility
OpenGL, Mesa llvmpipe. All checks passed with zero script errors. The isolated
display avoids host window focus changes during GUI injection. The driver
reports an unsupported V-Sync setting; this is preserved in the log.

Existing `input_regression` and `weapon_input` checks also passed, including
actual projectile damage and shooting after map/journal/dialogue transitions.
Resource import/GDScript compilation completed without script errors.

CPU-only profile in the final rendered run: 120 full HUD data/minimap refreshes,
1.120 ms mean, 1,069 candidate map markers. This excludes drawing and world
simulation and is not an FPS or Android-device performance claim.

Screenshots use deterministic seed 42. Battle sides/capture are visual fixtures;
the incoming convoy is created through the real reinforcement/fleet authority.
`exploring.png`, `reinforcement.png`, `factions.png`, the three `layout-*.png`
files, `live-map.png`, `journal.png` and `inventory.png` show the implemented UI.

No physical Android-device check or APK export was performed for this UI change.
Existing unrelated workspace changes and release/signing settings were preserved.
