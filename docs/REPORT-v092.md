# v0.9.2 — Complete concept HUD release

Includes the complete previously pending HUD change on top of v0.9.1: modular field HUD, ten illustrated icons, live faction/battle/capture banner, real fleet reinforcement display, circular live minimap, health/cash/armor, item quick slots, weapon upgrades, exploration and effect timers, themed existing menus, scaled input blocking and twin sticks. All v0.9.1 simulation fixes and test options are retained. An explicit immortality indicator is preserved; the health panel accommodates million-cash values without overlapping armor.

Version 0.9.2 / Android versionCode 16. Existing package and signing identity are retained; save format remains 4. Source atlas PNGs, generation prompts, crop script and the reference concept are preserved in Git. Source/reference artwork is excluded from the Android package.

Focused validation: rendered `tests/field_hud.gd` (34 assertions), `tests/input_regression.gd` (8 assertions), and `tests/weapon_input.gd` (7 assertions). All pass. Checks cover real inventory actions, health/cash and ticket binding, a real reinforcement dispatch, minimap/live-map navigation, map time, journal/inventory, transparency, 540×960 / 540×1200 / 540×880 / 960×540 layouts, scaled hit testing, simultaneous movement/fire and firing after panels. No full simulation suite or long benchmark is repeated for this UI-only integration. The 31 v0.9.1 simulation assertions remain historical evidence for unchanged simulation code, not a new run.

Screenshots and logs are in `docs/evidence/v092/`. Godot 4.7.2, Compatibility renderer, desktop Mesa llvmpipe. The rendered Dummy-audio fixture retains the historical exit diagnostic (4 ObjectDB instances / 2 retained resources); no clean-shutdown claim. Its small built-in refresh timing excludes drawing/world simulation and is not Android performance evidence.

APK metadata, signing, archive and publication verification will be recorded after export. No physical Android device is available, so installation, hardware touch and phone performance are not verified.
