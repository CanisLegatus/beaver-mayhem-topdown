# Zhuchka – direct from the approved Blender G3 master

This supersedes every rejected Sculta-body prototype. No new anatomy, body geometry,
claws, collar, textures or shape changes from that prototype are included.

Read-only approved Blender master: `zhuchka-g3-stand-neck.blend`, SHA256
`2fd8d48552da9517c9b357ee0b867b83fccd67ce2d05abc75415d61e782a8b63`.
The historical shot was byte-matched to the asset at 13:18:54 MSK, 20 December,
SHA256 `24ea8b51d071492ea73787211c5e05886fc336bcdb4ef672b734685fef71132f`.
Original body provenance: [Grab3D publisher card](https://grab3d.com/models/animals/dog/),
[CC0 approval on original publisher license](https://grab3d.com/dl/dog/LICENSE.txt),
[light source file](https://grab3d.com/dl/dog/dog-light.glb)
SHA256 `e8c55a033a3409b48e14261528f6aba1b7f1bd3bef313cd785c2342272383dbd`.
No publisher UVs or textures have been copied to this implementation.

- Vertices of the original approved body are sampled verbatim from the Blender master,
  translated only by (.250,.026,0) in Blender axes, (.250,0,-.026) in Godot axes.
  No resculpting or resizing. Remove only the part of the old head superseded by the
  separately accepted anatomical head. Technical QEM LODs 21,019 and 10,004 body tris.
- BoneDry 0.2.0 supplies the same 38 named bones and skin weights against the original
  G3 authored anatomy landmarks. Pose target changes are a rig retarget, not shape.
  The accepted face GLB, color, eyelids, eye shaders and morphology are unchanged.
- Blender's source material is neutral anatomy clay. For play, reprise Beaver Mayhem's
  already-authored coat color/roughness/normal bake. No geometry instructions to
  improve the body are part of the workflow.
- Retained separate assets are a source branch choice; the raw CC0 publisher model
  and read-only 160k review master do not belong in the Android package.
- Apply `zhuchka-g3-blender-direct.patch` against V4 and replace the two assets at the
  included relative paths. Reimport Godot's derived texture caches; do not copy editor
  caches. Not a release decision or phone performance measurement.

Finish with settle_hidden_seam.py: at most 1.15 mm inward only within the
removable neck overlap, to prevent z-fighting. No body vertices outside the
overlap or any face resources are modified.
