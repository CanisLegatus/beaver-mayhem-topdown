# Raccoon sculpt and rig

Original stylized animal sculpt, created in Blender 4.3.2. The continuous body
uses hand-authored cross sections, a voxel union, relaxation and a reduced skin
mesh. Pigmentation is baked as vertex color, with the distinct mask and tail
rings; original art, not a third-party model. Feet, tail and face are articulated
with the 20-bone skeleton. The asset uses three surface materials with one skin.

Reproduce the two stages in an isolated output directory (copy both scripts
there and run `blender -b --python sculpt.py`, followed by
`blender -b --python rig.py`). The first also renders studio previews. The
second exports the rotated Godot-facing GLB with animations `idle`, `walk`,
`flee`, `climb`, `sniff`. Exported file is `raccoon-rigged.glb`; deliver
as `assets/jobs/guard/raccoon/raccoon.glb`.

The model is stylized, not a photogrammetry asset. Physically measured
performance on Android remains unverified.

For the game build, run `blender -b --python lod.py` to make the lower
7,498-triangle skin, then `blender -b --python bake_fur.py` for the
24,994-triangle textured skin and real UV tangent-space 1024px normal map.
`python compat_color.py raccoon-textured.glb raccoon.glb` and
`python compat_color.py raccoon-low.glb raccoon-low-game.glb` convert the
coat pigment into the display encoding verified in the Compatibility
renderer; copy the latter to the game's `raccoon-low.glb`. This intentionally
changes only coat RGB, not vertex positions, UVs, rig, other surfaces or clips.
