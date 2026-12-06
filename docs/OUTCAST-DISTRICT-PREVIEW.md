# Outcast district: After the raid

Open **Options → Outcast · After the Raid**, or pass `-- --outcast-preview` to the Godot game. The pilot opens a fixed site on seed 42, after simulating the aftermath of a won frontier raid. It never writes campaign saves.

- The road bends around village plots, climbs to the archive and splits south of the chapel. Its rendered mesh and travel routes use the same connected road graph.
- A lodge with a bedroom and hearth, a silt archive with shelves and a workbench, and a chapel with an altar and side seating have separate walkable plans. Enter through the south doors to reveal the furnished interior.
- The Outcast look uses charcoal roofs and muted cold highlights instead of compromising contrast with a black overlay. Roofs, period furniture and the local civilian were generated as separate sprites.
- Occupation is available only through the frontier-raid win flag, never at ordinary campaign start or through ordinary owner assignment. The pilot-only visuals return to an unoccupied presentation after liberation.
- This is a fixed reference for the district generator, not a district template deployed throughout the campaign.

Run `godot --headless --path . --script tests/outcast_district_playthrough.gd` after importing assets. The graphical review workflow captures the real viewport from a playing Godot scene.
