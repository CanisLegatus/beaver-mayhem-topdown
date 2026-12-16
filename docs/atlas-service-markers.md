# Atlas map: civic and service markers

The source is `scripts/strategy/atlas_service_markers.gd`. Collect once when
building your map's filters/buckets or refreshing its world snapshot. It does
not stream the world, recalculate collisions or resolve every portal.
Recollect on meaningful map data changes: a newly explored cell, applicable
territory ownership/service destruction, or a different game/seed. Keep the
existing route planner, text, transport symbols, selection and zoom.

## Data contract

`collect(game)` returns rows sorted by stable native ID:

- `kind`: hospital, police, civil_admin, shop, or home.
- `id`: exactly `building_portals.by_id`/real portal ID, or `player-home`.
- `pos`: original portal door, or the actual home entrance. Not the roof center
  and **not** the navigation destination itself.
- `visible`: only when `level.explored` contains that building's cell. Apply this
  gate to rendering, selection, tooltips and navigation. A hidden record only
  exists to support a stable index.
- `district`: native province ID, not its label; resolve presentation labels in
  the map separately. `label` and `role` come from the real portal.
- `faction`: current territory owner from strategy state, with an original
  fallback only for keys not present there. No renamed service at occupation.

Ordinary houses, destroyed buildings and unregistered props never appear.
When icon is hit and **only then**, use `building_portals.resolve` for this
exact ID to obtain the physically open approach; for home use its real
`home_site.door`. Don't path to the painted marker or the raw precinct
parking bay. The selected door remains visible even if its safe approach
moves to the other side of the parked car. If it doesn't resolve, report no
accessible approach instead of driving towards walls. Do not paint another
home icon if consuming the player-home record already.

Superimpose `draw_symbol(canvas,kind,p,radius,tint)` on your contrast/selection
backing. Plus, shield, colonnade, canopy and house read in one color; faction
tint is optional, not the only role cue. At radius 6 px or above, normalized
monochrome geometry masks distinguish every pair.

```sh
godot --headless --path . --script tests/atlas_service_markers.gd -- --model-only
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --fixed-fps 60 --script tests/atlas_service_markers.gd -- --district-world-next --seed=42
```
