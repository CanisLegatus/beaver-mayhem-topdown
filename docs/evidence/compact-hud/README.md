# Compact command rail — selected concept 1

Implemented the user's selected `docs/concepts/compact-hud/01-command-rail.png`
layout, with the requested reinforcement card directly below the central battle
block. The runtime screenshot is `reinforcement.png` in this directory.

`scripts/systems/field_hud.gd` now uses one 528×82 logical-pixel header:
portrait, HP, health bar, exact cash, armor, faction icons, battle tickets,
capture percentage and bar, and pause. The separate character card was removed.
Large cash balances use a smaller font to retain their exact value beside armor.
The reinforcement card is centered at x=290 below the battle section; the minimap
and location labels moved to avoid it. All counters retain existing authorities.

The peaceful state identifies the province owner and shows world time in the
right section. It has no decorative blue/gold progress meter or “Living World”
banner. Quick-use items remain available in the bottom toolbar.

## SpaceX icon

The new silver X with an elongated orbital arc was generated using the built-in
image_gen tool. It replaces the rocket shield in runtime faction portraits.
The previous icon and source atlas are retained.

- Runtime: `assets/ui/spacex-x-v2.png` (256×256, transparent).
- Source: `assets/ui/source/spacex-x-v2.png` (original generated image).
- Exact prompt: `assets/ui/source/spacex-x-v2-prompt.txt`.
- Reproduction: `tools/prepare_ui_assets.py` crops alpha bounds, resizes and
  centers the icon while preserving transparency.

## Verification

Godot 4.7.2, Compatibility renderer. Editor import/compilation succeeded.
The rendered `tests/field_hud.gd` run passed 54 checks, including real healing
consumption, two-finger movement/fire, actual ticket values, real reinforcement
dispatch, containment of character/battle widgets within the single header,
reinforcement contents/placement, gameplay hit testing in the freed area,
viewport proportions, existing map and journal access, continued world time,
million-cash/armor separation, immortality/effect indicators, and asset alpha.
The final screenshots were captured through Xvfb/Mesa llvmpipe:

```sh
xvfb-run -a /home/max/.local/bin/godot --display-driver x11 --path . \
  --script tests/field_hud.gd -- --capture \
  --capture-dir=res://docs/evidence/compact-hud
```

Existing `input_regression` (8 checks) and `weapon_input` (7 checks) also passed.
The latter covers actual projectile damage and shooting after map, journal and
dialogue transitions. Final logs contain no script errors.

CPU-only profile: 120 full HUD data/minimap refreshes averaged 1.207 ms, with
1,069 candidate markers. This excludes drawing and world simulation and is not
an Android FPS measurement. No physical Android device check or APK export was
performed for this UI change.

A compilation blocker in the concurrently modified chunk loader was corrected:
its boolean `ready` conflicted with Godot's native signal; the four local uses
were renamed to `build_complete`, preserving the loader's behavior.
Other existing workspace changes were retained.

Screenshots use seed 42 with controlled battle/capture fixtures and a real
reinforcement dispatch; they demonstrate UI behavior, not a recorded battle.
Historical evidence in `docs/evidence/ui-concept/` was preserved.
