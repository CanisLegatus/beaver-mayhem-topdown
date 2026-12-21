# Independent pickup prototype, pending owner acceptance

Native source: Sculta 0.4.7 procedural geometry, BoneDry 0.2.0 strict biped skeleton and pickup timebase/event. The contact solve and cloth parenting are deterministic authored overlays for this project geometry, not an unedited native canned pickup or motion capture. Physical units are Godot metres. Motion is non-looping, .48s grasp, 1.20s duration, skeleton +X forward/+Y up/+Z right, gameplay wrapper +pi/2 Y.

Rebuild (outside runtime, no files from the internet needed):

    SCULTA=/path/to/sculta BONEDRY=/path/to/bonedry RAINCOAT_WET_EDGES=2 \
    RAINCOAT_GROUND_OUT=/abs/stage/assets/jobs/guard/yard-ground-sack.glb \
    bash build.sh far /abs/stage/assets/jobs/guard/yard-raincoat.glb

Control 066cdbf8bcd20212a78848b2c2d346f34cc23725ffc6a9bef34b8c3d9ebe35f9 (FAR with existing old gaits and new pickup), no-skin ground prop adfec4a1f501b34bab73a53b43a0e5094f57d8bb28e32bb6e763bcff3583f8e3 (one static draw, 226 triangles). The same Sculta mesh is reused and its knot origin snapped once at the measured glove contact; no extra animated character or rig. 0.219 mm palm-to-rope, 0.343 mm ground/held pivot difference, 0.0 mm static feet at that take measured in Godot 4.7.2. These values apply to the diagnostic pose, not enough to claim scenario correctness or mobile performance. Guard Night/Yard collaborators own end-to-end break-in event timing and interrupt integration. Wear weight + movement refine separately.

## Clearanced retarget

This developer variant compiles the original BoneDry/Sculta pickup plus the
fitted CMU gait, NOT the transitional old-gait SHA above. See source attribution
in MOCAP-CREDITS.md and exact asset/source hashes in source-sha.txt and
asset-sha.txt. Python 3 + NumPy 2.3.5, Pillow 13.0.0, SciPy 1.17.0 tested in the
author build. SciPy is author-only. Strides .88m approach / .80m carry;
Ground sack remains byte-identical to the pickup-only version. Pickup
only changes its end of action by the carry roll to prevent clothing intersection.
The authoring package contains no CMU BVH/ASF/AMC/C3D, external meshes or
scans. Do not copy developer files to the APK; only the baked 2 GLBs and
source attribution are needed at game runtime. Visual acceptance pending.

## Finishing pass
The authored silhouette, lighting, vertex count, face and atlas are unchanged.
Two previous spare native rig channels now support the forward coat panels.
The bundle is lifted along a clothed-hand arc and transfers to a
length-constrained right elbow, attached at the very same rope pivot.
No bone, material, mesh surface or dynamic prop count was added.
`check_compiled_contacts.py` checks the actual baked positions, rotations and
skin weights at 241 orthogonal carry phases and 181 lift samples.
No hits outside the intentional 100mm knot and glove zone on this hash.
Visual signoff and release remain separate.
