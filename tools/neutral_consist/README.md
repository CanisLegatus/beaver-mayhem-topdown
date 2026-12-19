# Пустошь / Emergency municipal EMU

Developer-only source for the three-car neutral consist. Geometry is authored in Sculta-Pipe.
model.py expands the repeated doors, jambs, panels and bogies to four editable Sculta-Pipe
programs (Z-up metres). Adjust the dimensions and palette in source and rerun. No external
meshes, artwork or photos are used.

## Rebuild

Use Sculta 0.4.7 (GPL-3.0 authoring tool, not redistributed in the game), Python 3 with
NumPy, Pillow and DejaVu Sans Condensed Bold installed, and Godot 4.7.2 (the game's CI
version). Official npm/WASM alternative: sculta-3d@0.4.7; SHA-512 tarball:
a1e5859c487b1e8a637bfea1e464e79004028c4c528851c5b3ff582b3de696c320f774f4d1012daffc3d96e70b209be5998fb359e0c6b7988afafb44949d253a.

    python3 tools/neutral_consist/model.py /tmp/waste-emu --sculta sculta
    python3 tools/neutral_consist/pack.py /tmp/waste-emu
    godot --headless --path . --script res://tools/neutral_consist/save.gd -- /tmp/waste-emu
    godot --headless --path . --script res://tools/neutral_consist/verify.gd

For the official npm build, pass e.g. --sculta 'node /path/to/package/bin/sculta.mjs'.
Sculta exports four GLBs, containing the equipment/quaternion instances and true angular torn
panel silhouettes. pack.py reads those triangles and transforms from glTF; it does not
substitute other meshes. It assigns metre-space UVs, per-material shader IDs and a deterministic
4×4 material tile atlas. Runtime uses one 1024² portable compressed mipmapped atlas plus four
compressed ArrayMesh resources; only those five baked resources are required.

## Physical contract / budget

- Pioneer 6,208 triangles (3 surfaces), Service 6,720 (2), door leaf 108 (2), gangway 192 (1).
  Per complete consist: 2×6,208 + 6,720 + 36×108 + 2×192 = 23,408 triangles, excluding
  common train signs, existing lamps/steps and passenger sprites. The new wear pass adds 1,484
  triangles without a new material or carriage draw group.
- Neutral stock is requested only when the city service actually supplies it. Other operators and
  normal non-city save identities remain independent. Instances share meshes/material atlas.
- Head cars reverse symmetrically at ±16.46 m on X. There are nine pairs of platform-side
  sliding leaves, matching the original rolling-stock interface. Damage is confined to side
  panels and glazing. The deck extends continuously at all walkable points; no new collision
  bodies, pressure timers or passenger simulations. Passage at couplings is clear and level.
- The already-existing rider-local fill gets a stable minimum, without adding shadowed lamps:
  neutral is patched and warm, while other cabins are brighter. Dead individual ceiling tubes
  remain unlit. No flashing or camera-dependent jumps between sides while onboard.
- A shattered double window (jagged fragments), exposed insulation and controls, hanging wiring,
  repaired end-car bench/handrail, bottle necks and angular glass, a yellow spill by the far side,
  overheated seams and dropped notices are authored parts. Window containment is independent
  of mesh geometry and unchanged.
- Only the center car owns sparks. One proximity/frustum-gated batch, at most nine prisms, for
  at most 240ms per quiet interval (3.7–7.4s). No shadow, physics or added light.

## Recovery

Reconstituted from the previous work's Sculta source and packing/lighting commands. The
original local binary files and checksums were not retained, so the regenerated files are
not claimed to be bit-identical to the lost originals. Triangle counts, surface layout,
model-space wire anchor, operating contract, and original Sculta tarball hash are preserved.
The runtime patch is based on the 30x preview baseline d087360; preserve newer transit and
station changes when integrating it. The art install expects the new metropolis state in
the world pack; the original save intentionally does not activate the neutral stock.
