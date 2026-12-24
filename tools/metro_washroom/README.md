# Beaver metro washroom and viewport QA

This refit applies only to the beaver station family. The six independent authored Blender assemblies preserve the beaver woodwork but give the washroom glazed quarry tiles, recessed porcelain bowls, a joined cistern and brass hookups, basins with drain grids and P-traps, and framed stylized mirror glass. The silvered surfaces do not implement real-time reflections. Original jambs and working doors remain intact.

The near and far original facilities shells are rebuilt offline without the superseded fittings. To reproduce them, use the pristine facilities assets from the parent (v0.24.1) in a temporary project copy. Run Blender 4.3.2 and Godot 4.7.2:

```sh
blender -b -t 2 -P tools/metro_washroom/author_beaver_washroom.py -- /absolute/qa/beaver_washroom.glb
godot --headless --path . --script tools/metro_washroom/pack_beaver_washroom.gd -- /absolute/qa /absolute/qa/beaver_washroom.glb
```

Install facilities-{near,far}.scn into the corresponding beaver production tiers and beaver_washroom.scn into assets/interior_craft/. The assembly has 27,428 triangles across 50 material/part surfaces, is loaded only with the beaver washroom, and uses an 8.5 m per-mesh visibility limit. The models are authored without external textures or source assets. Export presets already include native resources.

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/metro_washroom_aspect.gd -- --world-30x-metropolis
```

Add capture=/absolute/path on a native graphical display supporting 2048×921 to capture the game viewport. The test visits Willow Grove through the normal street HUD, walks through both hinged doors, verifies fixture collision and reticle alignment, simulates asymmetric safe-area padding, resizes to/from 16:9, buys a ticket, descends and boards the actual train. The platform and carriage share the same 3D viewport. The HUD stays safe-area-aware. This is native Linux QA; physical Android performance is not measured.