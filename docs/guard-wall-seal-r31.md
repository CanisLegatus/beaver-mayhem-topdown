# R31 cabin timber seam closure (isolated engineering verification)
Source preview/perf-r30 129c66ff2822a4906e969fa20ccbf5fd8fe9ba2e.
Source GLB git blob 6b05787261f59ef09f100c08308fec096c339c2c / SHA256 d32fa416590a9b4d4da72e0cf26c18fceecdc52d7c7ce8d29f4249cda23b50c9.
Output GLB git blob ab2bde7d4d41ace8618bb91050892ba8fe35c888 / SHA256 ffeffa375974bac7fa65ffd1c8cda7061cb38d25f59ca86519fb10f8c3182023.
Output script git blob cedbccaab6f57239b1aac7ffce93f7c336bd0a38.

Actual authored GLB siding has 88 mm thickness with a 3 mm exposed butt-end slot at each staggered course (e.g. side -2.2563 to -2.2533 m); perpendicular rays go entirely through. Small corner gaps also exist. Vertical course bevels remain as authored. Added eleven 40 mm thick inset structural timber panels, 132 triangles; 22+ mm inside the old siding. Front door cutout x -2.39..-1.61, top 2.06; window x -.825..+.825, y1.20..1.84; rear door x -.379..+.379, top 1.90; no new visible sheet across an aperture. Existing dark wood texture and normal are reused. Existing GLB binary prefix, nodes, mesh data, accessors, textures, materials and moving leaves are byte/structurally unchanged. New size +10,120 bytes.

The original room layer envelope stopped 27 mm before actual inward wall faces (x ±2.652, z -4.402 and -.938). Targeted classification of pine wall and inset core uses the true half-thickness; exterior faces remain yard-lit; other meshes retain old classification. Core and its split interior are explicitly marked to skip duplicate microscopic collision. Existing real wall collisions are still created from every original triangle, no new geometry projects beyond them.

## Verified
- Python Möller-Trumbore tests across actual authored butt joints, 4 walls, 2,100 rays at five incidence directions: 420 actual see-through rays before; every one blocked after, 1,680 pre-solid rays remain solid. Three real aperture center rays remain unobstructed; four corner rays blocked. Source binary prefix and geometry metadata unchanged.
- Godot 4.8 headless actual GLB import and real `guard_room_isolation.split`: 716/716. 14,872 source triangles → 15,004 corrected; full split preserves all 15,004; 354 tested inward / 354 outward wall triangles correctly assigned; same authored dark timber PBR material; new core and split interior marked nonduplicate physical collision.
- Reproducible script `seal.py` with expected source and output SHA256 assertions. Run in directory containing the original asset renamed `shell.glb`, then `python seal.py` and `python test_geometry.py`. Requires NumPy.

## Limitations
Cloud checkout was reset; loaded only necessary R30 originals via connector. Actual standalone scene import uses the production split invocation used by the guard scene, not whole game/menu runtime. No GPU scene image or physical Android device measurement; full player movement/menu regression is an integration step. This change is optical/structural and layer-correct, not a graphics simplification or FPS claim.
