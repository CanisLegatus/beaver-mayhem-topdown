# Compact night watch
The scene is authored in Sculta 0.4.7 using six independent stage, booth, roof, kettle, cup and traffic asset exports. No editor or binary tooling runs in Godot builds. Blender 4.x only consolidates surfaces by material and applies deterministic tiled color textures; it is not the geometry author.
From repository root, with the pinned Sculta CLI available as `sculta`:
```sh
WORK="$(mktemp -d)"
python3 tools/guard_sculta/author.py "$WORK" sculta
blender -b -P tools/guard_sculta/merge_blender.py -- "$WORK" "$PWD/assets/jobs/guard"
```
All dimensions are meters with ground at y=0 after glTF import. The central opening remains physically empty; eye, aperture, projected card and tea input, shift continuity and headlight checks are covered by `tests/guard_yard_3d_stage.gd`.

## Dressed booth refresh (Sculta 0.4.7)
Run the original author for grounds/roof/kettle/cup/traffic first, then refresh the dressed booth:
```sh
WORK="$(mktemp -d)"
python3 tools/guard_sculta/guard_room.py "$WORK" "$(command -v sculta)"
blender -b -t 2 -P tools/guard_sculta/guard_room_pack.py -- "$WORK" "$PWD/assets/jobs/guard"
```
Sculta authors the shell, door and furnishings including the clock casing, green felt and rails, and rolled enamel lamp. Blender only packs material surfaces and UV/color textures; no scene geometry at runtime. Dressing uses world coordinates, clock casing uses board coordinates, switch lever origin stays at its mechanical pivot. Exact open window aperture is unchanged. Reflective glass, light emitters, signs, numbers and other changing presentation stay runtime-driven.

## Zhuchka
Two original parametric meshes (lying down and neutral standing), meters, +X forward, +Y up, +Z right in Godot. Sculta 0.4.7 owns the profile lofts, CSG, Surface Nets remesh, smoothing and decimation. Ear asymmetry, claws and pads, CSG sockets with recessed wet globes, lip and whiskers, fitted collar and true CSG-cut Cyrillic grooves in the brass tag, and tapered guard hairs are separate authored detail where useful. The close resting asset is intentionally supported by a mattress and a lathed bowl; both are absent from the standing bind pose.

```sh
WORK="$(mktemp -d)"
SCULTA="$(command -v sculta)"
AUTHOR=tools/guard_sculta/guard_companion.py
BAKE=tools/guard_sculta/bake_companion.py
python3 "$AUTHOR" "$WORK/rest-low" "$SCULTA"
python3 "$AUTHOR" "$WORK/rest-high" "$SCULTA" high
python3 "$AUTHOR" "$WORK/stand-low" "$SCULTA" standing
python3 "$AUTHOR" "$WORK/stand-high" "$SCULTA" standing high
blender -b -t 2 -P "$BAKE" -- "$WORK/rest-low/zhuchka.glb" "$WORK/rest-high/zhuchka.glb" "$WORK/rest.glb" 512 rest
blender -b -t 2 -P "$BAKE" -- "$WORK/stand-low/zhuchka.glb" "$WORK/stand-high/zhuchka.glb" "$WORK/standing.glb" 512 standing

# rest.glb is a separate studio/material proof, not the live dog.
python3 "$AUTHOR" "$WORK/props" "$SCULTA" props
blender -b -t 2 -P tools/guard_sculta/finish_companion_props.py -- "$WORK/props/zhuchka.glb" "$PWD/assets/jobs/guard/zhuchka-bed-bowl.glb"
```

High/low coat surfaces are 28,000/7,500 Sculta triangles (before detail and props). The Blender pass sets UVs/paints and batches only; no dog geometry is authored in Blender. It analytically reprojects the high-surface tangent-space normals, samples high-surface AO with five rays, evaluates original independent albedo and roughness with deterministic nonperiodic saddle, cheek and paw flows, saves individual 512² proofs and embeds three coat samplers (albedo, normals, packed ORM) in each GLB. The warm pigmented eye sits inside an almond-shaped anatomic socket with integrated soft lids; its brown iris is its own radial pigment map with dark pupil and low clear coat, and the nasal PBR surface has separate 96² pebbled normals and roughness. All three are validated as actual used GLB material entries (not stale source-stage material data). The visible resting prop and coat form one mesh plus `FurDetail`: suppress that optional batch in a mobile profile to remove its draw calls without changing the silhouette base or normal pattern. The independent bed and bowl export has matching metrical dimensions, pivot and placement; the exact bed surface varies from Y=.033–.051 m. Standing export retains named rigging components, except fur ribbons are batched under `FurDetail`. The live dog uses the standing source bound with BoneDry and exported by bind_zhuchka.py. Neither tool nor source/proof exports belong in the APK.

### Independent tooling and native verification
- Hullyeah 0.4.0 WASM: load unbaked export with `eval --load ... --no-strict`, source `weld(eps=0.00001,preserve_parts=true)
audit(gap_tol=0.006,crease=45)
lod(0.55,0.27)`. This evaluates geometric LOD candidates; do not replace the UV-projected/shaded/rigged GLB with the pre-bake geometry-only output. Weld combines redundant UV seam vertices for audit, not the actual runtime recipe.
- For a genuinely shaded Hullyeah distance variant, export just the Sculta coat and reproject its own 28k-triangle high surface onto the new Hullyeah UV chart. This retains the scene's component naming for subsequent rigging; raw Hully output is never used as the PBR asset:
  ```sh
  grep -E '^(units|_|hounds_coat)' "$WORK/stand-low/zhuchka.sculta" >"$WORK/coat.sculta"
  "$SCULTA" eval --strict --scene --out "$WORK/coat.glb" "$WORK/coat.sculta"
  printf '%s\n' 'weld(eps=0.00001,preserve_parts=true)' 'decimate(tris=2000)' 'assert tris <= 2000' 'assert watertight' >"$WORK/coat-lod.hull"
  hullyeah eval --strict --load "$WORK/coat.glb" --out "$WORK/coat-lod.glb" "$WORK/coat-lod.hull"
  blender -b -t 2 -P "$BAKE" -- "$WORK/stand-low/zhuchka.glb" "$WORK/stand-high/zhuchka.glb" "$WORK/standing-lod.glb" 256 standing "$WORK/coat-lod.glb" distant
  ```
  Remove `distant` to retain the separate micro meshes, e.g. 4,000 triangles/384². The 2,000-triangle coat is the reduced-profile rig input; the intermediate 4,000 variant is an offline alternative. Each profile still has Godot's skinned distance index LODs.
- Jolteon 0.1.0-baseline: `jolteon render "$WORK/rest.glb" --mode pt --spp 24 --tone pbr_neutral --res 768x768 --strict --out "$WORK/rest-beauty.png"`; for standing, `--mode fast --sheet 4view`. These images are neutral studio validation, not game screenshots.
- Godot (Compatibility): run `--script res://tests/guard_cozy_stage.gd -- capture=/absolute/out portrait` on a real graphical backend after resource import. Four ordinary angles plus a clearly labeled diagnostic model-detail frame. Prior production guard topology, tea, aperture and driver maneuvers remain verified by `tests/guard_yard_3d_stage.gd`; no physical Android FPS is inferred.
- Casement panes appear only in the open wings and keep the real window lanes clear. The switch controls the desk bulb and its local bounce, not outdoor security lighting.
