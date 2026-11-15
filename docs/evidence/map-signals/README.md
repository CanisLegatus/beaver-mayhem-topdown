# Animated battle roles and reinforcement roads

Implemented in `scripts/strategy/live_map.gd` with read-only data projections in
`scripts/strategy/map_signals.gd`. The existing complete province map, units,
HQs, target, fleet paths, deadlines and click-to-open behavior are retained.

- Red provinces show a repeating sword strike and a defending shield. Their
  colors follow the attacking faction and province owner. The primary attack's
  external road waypoint determines the approach side; capture/player attacks
  use the available local position. North/south layouts are compressed within
  the role band so names, countdowns and troop information remain readable.
- Reinforcement roads pulse green, with moving chevrons toward the actual
  disembarkation edge. The donor province border and departure point also pulse.
- Routes come from persistent fleet assets assigned to traveling reinforcement
  operations, including their actual current positions and remaining waypoints.
  Loading, unloading, empty, destroyed and returning vehicles are excluded, as
  are failed/completed operations. Walking survivors never invent a truck route.
- Indicators refresh their data at 5 Hz. Presentation animation runs smoothly
  between updates and never mutates soldier IDs, fleet routes or battle state.
  Multiple real vehicles/donor operations can contribute routes simultaneously.

These small sword/shield symbols are drawn in Godot, with a rotating/lunging
blade and impact sparks. No new raster asset or image-generation prompt is
needed. `map-animation.gif` shows actual rendered frames from the map UI.

## Verification

Godot 4.7.2, Compatibility renderer under Xvfb/Mesa llvmpipe. Editor
import/compilation passed. `tests/map_signals.gd` passed 26 checks: real assault
and reinforcement order creation, correct faction roles and four approach
directions, real fleet route binding, read-only projection, removal on edge
unload/destruction/return/completion/empty passengers, capture-only conflicts,
end-of-battle cleanup, actual strategic advancement in map mode, and province
selection through the drawn battle overlay.

Existing `input_regression` (8 checks) and `weapon_input` (7 checks) also passed.
No script errors in final logs. A CPU-only sample of 120 complete indicator
refreshes over all 25 provinces averaged about 0.07 ms; this excludes rendering and
is not an Android FPS measurement. No APK export or physical-device check was
performed for this map change.

```sh
xvfb-run -a /home/max/.local/bin/godot --display-driver x11 --path . \
  --script tests/map_signals.gd -- --capture
```

The screenshot fixture creates real orders, then controls assault/vehicle states
to exercise map presentation without resolving casualties. Screenshots/GIF are
UI evidence, not a recorded end-to-end battle. Prior evidence was preserved.
