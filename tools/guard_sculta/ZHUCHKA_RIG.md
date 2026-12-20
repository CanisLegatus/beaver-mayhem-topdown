# Zhuchka: character skinned asset and motion

- Bake the original standing coat in Sculta and with the art pack's texture bake.
  Z-up in the Sculta/BoneDry sources and Y-up in glTF; the dog faces **+X**.
- The accepted standing artwork is independent from the old static lying prop.
- BoneDry 0.2.0 (upstream revision d9e347466d24891163e0ead9c23fe6a5d262b4a3)
  evaluates the 38-joint hand-authored rig and geodesic voxel binds
  vertices to up to four joints. The stock exporter emits a world-flat node
  list with parent metadata and strips artist texture channels. The checked
  binder restores genuine tree-local transforms from that metadata, preserves
  the inverse binds, and reuses the actual weight/index payload with the
  original PBR UVs. Rigid fine details are combined by material, not drawn as
  one mesh per whisker or claw. Optional FurDetail follows neck/thorax.
- Hullyeah 2000-triangle low model is rebaked from the same Sculta high mesh,
  instead of resizing a texture whose UVs no longer match. Both installed GLBs
  additionally carry native Godot screen-distance LODs, on the same weights.
- BoneDry's 97-frame idle clip is sampled at 32 points for the native chest
  curve. Godot layers interactive face/ears/pose and four planted IK chains:
  these depend on live gaze, aim, low tray coordinates and booth marks.
  They are not exported fixed animation clips.
- Card paw contact signal fires once after the joint update, not at animation
  start. It reports the actual world-space position used for card motion.
- Use only the short validated booth corridor; no transit pathfinding outside
  the booth. Low update cadence is ~30 Hz under normal render timing.

## Rebuild and test

```sh
python3 tools/guard_sculta/bind_zhuchka.py R4_STANDING.glb assets/jobs/guard/zhuchka-rigged.glb \
  --bonedry 'node /path/to/bonedry/npm/bin/bonedry.mjs'
python3 tools/guard_sculta/bind_zhuchka.py R4_HULLYEAH_LOD2.glb assets/jobs/guard/zhuchka-rigged-low.glb \
  --fur-source R4_STANDING.glb --bonedry 'node /path/to/bonedry/npm/bin/bonedry.mjs'
python3 tools/guard_sculta/bake_zhuchka_breath.py scripts/jobs/zhuchka_bone_curves.gd \
  --bonedry 'node /path/to/bonedry/npm/bin/bonedry.mjs'
godot --headless --editor --import
godot --headless --script res://tests/zhuchka_motion.gd
godot --headless --script res://tests/zhuchka_motion.gd -- low
```

The same test with X11 and `-- capture=/directory` saves real frames from
Godot's diagnostic room. Those images are **not** screenshots of the actual
landfill booth; scene integration has its own end-to-end entry proof.
