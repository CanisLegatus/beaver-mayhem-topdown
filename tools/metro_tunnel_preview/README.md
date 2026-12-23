# Authored travel tunnel modules

Five separate original Sculta tunnel shells and a common modeled rail bed, each 12 m long with open ends. Hullyeah packs detail into 3–5 material surfaces per module. The runtime keeps a fixed pool of 15 segment transforms and one MultiMesh per model, and reuses them along the actual travel curve; no runtime mesh generation and no additional route simulation. `VISUAL_SPAN_SCALE` applies only to presentation, not schedules or travel-card world distance. Station portal clearance must be kept consistent with `production_shell.py`.

Rebuild from the locked Sculta/Hullyeah packages in `tools/metro_passage_study` (install per its README). Output raw GLB files in a temporary directory, not the game export:

```sh
export SCULTA="$PWD/tools/metro_passage_study/node_modules/.bin/sculta"
export HULLYEAH="$PWD/tools/metro_passage_study/node_modules/.bin/hullyeah"
TUNNEL_STAGE="$(mktemp -d)" TUNNEL_OUT="/absolute/path/to/glb-stage" METRO_LOD=near python3 tools/metro_tunnel_preview/author.py
# Godot 4.7.2; all texture buffers are embedded and compressed in the native scene.
godot --headless --path . -s tools/metro_tunnel_preview/bake_native.gd -- /absolute/path/to/glb-stage res://assets/metro/tunnel_native
```

Proof uses the real world, street entrance, ticket and train (`tests/metro_tunnel_preview.gd -- --world-30x-metropolis --seed=60 style=spacex` etc.). Native scenes have no external dependencies. The artist preview itself does not change `main` or ship a build.
