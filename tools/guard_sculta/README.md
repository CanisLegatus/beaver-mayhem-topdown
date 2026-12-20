# Compact night watch
The scene is authored in Sculta 0.4.7 using six independent stage, booth, roof, kettle, cup and traffic asset exports. No editor or binary tooling runs in Godot builds. Blender 4.x only consolidates surfaces by material and applies deterministic tiled color textures; it is not the geometry author.
From repository root, with the pinned Sculta CLI available as `sculta`:
```sh
WORK="$(mktemp -d)"
python3 tools/guard_sculta/author.py "$WORK" sculta
blender -b -P tools/guard_sculta/merge_blender.py -- "$WORK" "$PWD/assets/jobs/guard"
```
All dimensions are meters with ground at y=0 after glTF import. The opening remains physically empty; eye, aperture, projected card and tea input, shift continuity and headlight checks are covered by `tests/guard_yard_3d_stage.gd`.
