# Courier runtime hand-off

The original four-stage source (Sculta shape, Hullyeah retopology/UV, BoneDry skeleton, Blender look development) remains editable separately. The runtime build uses the same authored face, full body and material maps, re-bound to the 18 physical joint pivots. Run with Blender 4.3:

```sh
blender -b -t 2 -P tools/courier_rebound/rebind.py -- courier-four-stage-source.blend /tmp/courier-build
```

Run `python3 tools/courier_rebound/split_images.py /tmp/courier-build/courier_rebound.glb` to losslessly externalize its nine original PNGs into `courier_rebound_textures/`. The runtime asset is the resulting `courier_rebound.glb` plus those nine PNGs. It keeps its original nine image maps, combines the courier into 20 material surfaces, and drops only the redundant studio bag and render-only groom. The delivered game's original interactive bag and products are not part of this mesh.

Godot solves pose using distance-driven contact stance, two-link knee/elbow reach, rigid full boot weights, and phase-matched bag/hand movement. Guard gameplay, delivery timers, stock handling, preview oak/yard materials and viewport scale are unchanged.

```sh
godot --headless --path . --script tests/guard_courier_runtime.gd -- brief full
godot --headless --path . --script tests/guard_courier_runtime.gd -- brief claim
```

The test drives the actual jobs menu, free-look gestures, phone controls, real delivery, checks/counts physical items, and accepts or reports the real shortage. Phone speed, stock and order transitions use the production ledger. Fixtures set a test wallet, empty stock and select a known serial for either a genuinely full or short order. Screenshots from the same test can be captured with `capture=<path> sparse` under graphical Godot. Sparse mode draws individual full-size proof frames using actual player camera and states; it is not a continuous recording.
