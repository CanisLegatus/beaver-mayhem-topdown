# Station architecture
A station has a permanent identity (atlas ID and Russian station name) plus removable fittings for its current territorial operator. The original structural kit, edges, doors, tracks, ticket booth, transfer passage and platform shape do not move. A capture changes fittings **on the next visit**, not under the passenger's feet. A foreign train standing at a frontier does not repaint the station. The underground service's existing ownership snapshot is the single source for the fitted-out operator; the atelier is not a second authority.

Both platforms have an independently signed plaque and a relief exhibit, a recognisable rhythm of piers and a matching overhead vault. The ticket hall has its own faction arch. Art is solid instanced geometry, not an image pasted onto the screen. Station IDs, real names and the fixed atlas ordinal choose among 15 sculpted features and vary the pier count, roof geometry, fixture positions and cut-metal stop legend. One reusable kit is built per active hall. During trips it updates with the station when the gallery is recycled in the tunnel. There is no per-frame art update and no added lights, collision, active props or texture downloads. Five MultiMesh groups use shared primitive shapes and vertex colours; two existing lamps have been aimed at the reliefs.

- **Zapruda:** branch supports, timber water wheel, a tree with carved roots or a cascade of sluices; moss and amber lamp housings.
- **KEDR:** riveted steel, old mill saw, clock or riveted bridge truss; red oxide, timber and brass.
- **Aurora:** composite ribs, clean strip lighting, orbital atlas, engine cross section or docking lock; STARBASE fleet signage.
- **Outcasts:** ribbed stone ribs, pointed archivolts, candles, memorial rose, organ pipes or burial gate.
- **Free line:** municipal concrete, pipe couplers and salvaged light cages; pump valves, old relay cabinets or a tiled route diagram.

## Reproducible checks and capture
Use the game's pinned Godot 4.7.2 and a baked world pack. Start from the regular checkout after the normal editor import:
```sh
godot --headless --path . --script res://tools/bake_world30.gd
godot --headless --path . --script res://tests/metro_station_atelier.gd -- --world-30x-experiment --world30-belt --seed=60
# Needs a genuine graphics display. Writes PNGs of the actual game, not asset previews.
BEAVER_STATION_CAPTURE=/tmp/metro-atlas godot --path . --script res://tests/metro_station_atelier.gd -- --world-30x-experiment --world30-belt --seed=60 --capture
```
The test enters from the street, buys a ticket, descends the escalator, checks emitted geometry separately from material, name and HUD, and verifies capture lifetime. In graphical capture mode it re-enters each specimen from the actual street; if a faction owns no original station, a temporary ownership change in the QA game supplies that specimen. Those are occupation previews, not claims about the initial map.
