# Beaver Mayhem — Raincoat walk motion and source credits

## Attribution for the game

The data used in this project was obtained from mocap.cs.cmu.edu.
The database was created with funding from NSF EIA-0196217.

Motion source: the [Carnegie Mellon University Graphics Lab Motion Capture Database](https://mocap.cs.cmu.edu/), [subject #38](https://mocap.cs.cmu.edu/search.php?subjectnumber=38) and [subject #123](https://mocap.cs.cmu.edu/search.php?subjectnumber=123). Offline conversion: [Bruce Hahne / cgspeed, MotionBuilder-friendly BVH conversion v1.1 (2010)](https://sites.google.com/a/cgspeed.com/cgspeed/motion-capture/the-motionbuilder-friendly-bvh-conversion-release-of-cmus-motion-capture-database/readme-motionbuilder-2010-release), named on [CMU's resources page](https://mocap.cs.cmu.edu/resources.php). Character-specific gait retarget and artwork: Beaver Mayhem.

CMU [allows inclusion in a commercial product but forbids separate direct resale of its data, including converted data](https://mocap.cs.cmu.edu/); [the FAQ permits copying, modification and redistribution](https://mocap.cs.cmu.edu/faqs.php). Hahne's release does not add restrictions. These are the source's custom terms, not Creative Commons. Neither raw recordings nor exact converted motions, author scripts, preview renders or model assets from a mirror are in the package. Distribute only the game-character-derived animation with these credits; do not sell or repackage the converted source as an animation library.

## Verified lineage and selection

The standalone CMU source endpoints timed out or gave a 503 from the build environment. The two selected narrow public ZIPs were read via GitHub against the published mirror index; each archive contained exactly one BVH. Both unzipped files are byte-identical to an independent mirror carrying Hahne's dated v1.1 README and stated lineage. The first mirror's generic README references multiple cgspeed variants and is **not** what identifies the specific binary version.

| Purpose | Recording | BVH source frames (one-based, inclusive) | Original sample rate / cycle time | Downloaded ZIP SHA-256 | Exact BVH SHA-256 | Git blob (matches second mirror) |
|---|---|---:|---|---|---|---|
| Neutral approach | [CMU 38_01: walk](https://github.com/Shriinivas/cmubvh/blob/main/Sequence-035-039/38/Data/38_01.zip), [second mirror](https://github.com/una-dinosauria/cmu-mocap/blob/master/data/038/38_01.bvh) | 166–298, opposite heel 233 | 120 Hz / 1.100 s | 7a38fa22809ccf42f2b2d2100238e86efedd6bc51f1da5efec75c7dc9b899041 | 6b7fc704acbb2e934cae34d4f9de5ed1a0f8a76a9f9b68e1f0fc4571faf43d6e | 72f66a2f04b60020ce4eb27c31f54c602536a6de |
| Loaded carry | [CMU 123_01: suitcase, 15.5 lb](https://github.com/Shriinivas/cmubvh/blob/main/Sequence-113-128/123/Data/123_01.zip), [second mirror](https://github.com/una-dinosauria/cmu-mocap/blob/master/data/123/123_01.bvh) | 465–646, opposite heel 554 | 120 Hz / 1.508 s | 023774d74f15a74a8b4d32d8c8e5aae2c4eab6b9394fcbf1806d19ff993b1192 | 1403b238cc635280d3dcac3a53a7da9d4909519e69edb44842cb6996fa78d863 | 372dccee4196b64bcc7b96b3f057844e350c5857 |

Also decoded and compared 38_02 and 123_02, but neither contributes samples to the final poses. We analyzed clear straight-line cyclic intervals rather than capture startup, pickup or departure. Source recordings contain no hand-object geometry or finger tracking. The carry recording's left upper arm has approximately half the right one's swing envelope in the selected cycle; the game mirrors all body channels and shifts the phase by half a step to adapt that measured asymmetry to its right-hand sack. The fixed hold, individual finger silhouette, sack response, and separate pickup/flee clips are game-authored. The anatomical stance correction and retarget are not presented as raw mocap.

## Developer integration

Build-time only: stage `refined_gait.py` and `gait_curves.json` together. The latter is a small periodic fit of selected normalized channels in the Raincoat's coordinate basis, not an archive clip. No network, NumPy, SciPy, or original BVH files are needed on Android; the actor builder bakes ordinary sparse key tracks into its existing single-skin animation asset. In a developer environment NumPy/SciPy are required to evaluate / compile this sidecar.

- Axes +X forward, +Y up, +Z right; metres; absolute model-space flat joint translations; glTF quaternions xyzw. `Gait.from_mesh(orig, quaternions, P, J, W)` matches the existing packed bind arrays; ordering must match the skin. Art/UVs/materials/skeleton/mesh files are not changed by the sidecar.
- `gait.pose(phase, mode)` returns `(translations, quaternions, scales)`. Use only for `sneak_walk` and `carry_walk`. Other clips explicitly retain the artist's prior evaluator. Bind fixture is exact FAR GLB SHA-256 e8267c1c672dc772c09961d83a8772e9c2ae2784e231a78f9f1e7ecc23949bd2.
- Approach: 0.88 m per complete stride, nominal 1.10 s / 0.800 m/s; carry 0.80 m, 1.19 s / 0.672 m/s. Match animation phase increment to **actual world displacement divided by the stride**, not wall time, so route speeds/shortening don't reintroduce sliding. Both two-foot marks and flat sole rotations match exactly at the pickup phase 0.56. Use the existing actor rig's prop scale and pickup state.
- Numerical dev fixtures validate finite unit quaternions, cycle closure, grounded real sole and its support-pivot tracking, unchanged limb lengths, the right forearm's knot pivot, and the same 61 existing pickup keys (contact at 0.48 s). This isn't native gameplay playback or an Android timing result. Do not mark visual QA complete based on these checks alone.
