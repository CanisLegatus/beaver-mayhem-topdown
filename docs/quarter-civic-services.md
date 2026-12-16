# Civic quarter art, set 02B

These top-down visuals are loaded only for Gen9. They overlay native, working
service buildings, with the same world footprint, wall masks, camera, and door
position. They are deliberately NOT their own scene or a second map marker.

- Council: a formal raised triangular frontage and columns, under a wooden
  cupola / copper bell / communications crown. No external trademarks.
- Police: dark reinforced broad band, blue inset end lamps, clear shield, small
  watchtower / pinned ventilation tower / blue garrison beacon. A pale stripe
  marks the actual native threshold, not the drawn tower's own lower edge.
- Trade: deep stripes, small goods and tables. Non-rectangular legacy houses
  keep their old roof entirely, so an open court does not get painted solid.
- Hospital: the authored beaver and lumber roofs remain unchanged. The alloy
  medical campus now has a sans-text white medical plus in a green deck.
- Courtyards: three family palettes, distinct planted beds, civic terraces,
  painted approaches, and optional physical non-enterable kiosks only in
  exchange quarters. Leaving a plot unfurnished is better than claiming a
  path. Reject collisions with dry boundaries, road, platform, threshold,
  frontage, parking, strategy/access paths and reserved plots. At most one bin
  for the quarter across all its processed chunks: only the primary plan cell may
  allocate a fallback at a valid junction; a planned bin anywhere wins.

Call `QuarterDressing.install(model, cell, plan.role, actual_stops)` for the
unique relevant planner parcel cells, after real transit and civic placement;
a second call is a no-op. Avoid sweeping all chunks: the catalog is only for
roles where the planner expects public plots, not generic terrain.

Market planned geometry from 02A stays authoritative; native carts receive
existing images in-place. Art paints from the actual `workpoint` along the
`approach` and part of `road_join`; fallback can skip the identical canvas
footprint when matching `quarter_art_sites.parcel_id`. The original route
continues from the edge by the normal road renderer. Keep the separate
conservative check for any new physical landmark.

## Checks

```sh
godot --headless --path . --script tests/quarter_dressing_styles.gd
godot --headless --path . --fixed-fps 60 --script tests/quarter_service_roofs.gd -- --district-world-next --seed=42
godot --headless --path . --fixed-fps 60 --script tests/quarter_market_live.gd -- --district-world-next --seed=42
godot --headless --path . --fixed-fps 60 --script tests/quarter_police_approach.gd -- --district-world-next --seed=42
```

For each real test run, use a fresh `XDG_DATA_HOME` to prevent a saved world
from shadowing the specified seed. A heads-up: a precinct raw site marker can
overlap the real parked car; test the native resolved shoulder, not an
artificial teleport onto the car. Screenshot capture is optional via
`--capture` on a real Godot display; it does not work in the dummy headless
renderer. No Android FPS or visual results inferred from these tests.

### Ground planting by faction

In beaver civic blocks and neighborhoods, damp beds require dry footing plus a
real water edge in the next 80 ground units; dry interior beds keep sparser
fronds. The soft outline, planted rows and fern blades are decals, not bodies.
Existing beaver waterworks get an optional single bed only where this
moisture rule passes; agricultural blocks may also have a dry kitchen garden.
The redneck center has up to two flowerbeds; the suburb never exceeds one.
SpaceX workplace strips require an actual non-destroyed workshop/lab/hangar
sawmill or barn with a persistent ID. A narrow strip must fit beside that same
lot, outside road, walls, entrance and pedestrian band; otherwise leave it
empty. No alternate road, camera, collision or navigation code is called.

```sh
godot --headless --path . --script tests/quarter_greenery.gd
godot --headless --path . --fixed-fps 60 --script tests/quarter_greenery.gd -- --native --district-world-next --seed=42
```

The real-world test requires the integrated atlas (05 or later), not the
limited 03 market/metro/hospital pilot. Drives the native scene/parcel data
and checks the absence of generated obstacles. Headless only.
