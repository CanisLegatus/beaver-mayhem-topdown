# Beaver Mayhem | Physical transfer study
**APPROVAL ONLY. Not embedded in the game or APK.** Open the independent preview project in Godot 4.7.2. The parent game ignores this tree (.gdignore). Upstream main SHA 3706cd89ecd9d83edeb12784cdcc1545a9f1b7f1. The gallery, staircase and city door are actual fitted solid models, not concept art or Godot box placeholders. All forms are created by Sculta's solid modelling kernel. Geometry authoring/build dependencies are never needed by the player.

## Reproduce / inspect
Use Node 18+, Python 3 (numpy + Pillow). From the repository root:
```sh
MOBILE_LODS=1 bash tools/metro_passage_study/build.sh
cd tools/metro_passage_study
(cd preview && sha256sum -c ../geometry.sha256)
CAPTURE_DIR="$PWD/captures" xvfb-run -a godot --path preview --rendering-method gl_compatibility --audio-driver Dummy --resolution 1160x700 --script res://capture.gd
# Set MODEL_DIR=models-near or models-far to inspect mobile geometry instead.
# Optional geometry gate (pip package vtk in addition to numpy):
python3 verify_shape.py preview/models
python3 verify_shape.py preview/models-near
python3 verify_shape.py preview/models-far
```
Geometry SHA includes the embedded PNG, so use the same encoder versions for strict byte-for-byte comparison. A separately built identical mesh can differ in compressed PNG bytes across Pillow/zlib versions. For cross-platform comparison, geometry invariants, part/surface counts, bounded triangles and ray tests matter more than container-byte identity. Models are regenerated, not stored in Git. Models can be inspected singly via any GLB viewer.

## Components and art
- **bridge**: two existing inclined stair approaches, continuously enclosed track crossing. Godot +Z, offset the complete kit vertically by -6.4 m. Its visual height follows the game's physical X-based incline, not path distance through the mitre. Treads, guardrails, skirting, deck and vault remain intact at all LODs.
- **interchange**: U-shaped paid transfer, with two bends; east in native coordinates, west mirrored. Both existing platform mouths are left open. Exterior world wall/shutter and wayfinding labels are controlled by the original service graph and should not be duplicated.
- **city**: hidden continuation at the real station threshold x=0, z=-7.65, with the blind right turn at z=-9.6, opaque termination x=4.5. NPC terminal x=3.8 behind the bend. City models are already in concourse coordinates (no -6.4m offset).
- Beavers: woody barrel vault, fish reliefs, pegged sluice wheels, wicker panels, oil lanterns and continuous joined rail. Lumberjacks: clinker courses, sawmill insignia, handles and glazed panels. SpaceX: access-panel cassettes, orbital plating, egress line diagrams, ribbon illumination. Outcasts: Gothic blind arcade, lancets, trefoils and candle niches. Neutrals: mismatched missing glazed tiles, rust, hanging cables and working/faulty lamp positions. Visible features are modeled solids; no primitive proxy was substituted.
- Master -> Hullyeah near/far: separate immutable path/structural parts from ornamental batches before decimation. Weld tolerance 0.05mm, decor QEM budgets 28%/9.5%. Reattach original PBR definitions and microdetail texture, batch by physical surface (6 SpaceX/7 other). Single mesh per kit and 6–7 material surfaces; this is a geometry draw budget, not a measured whole-frame call count. No normal-map bake or on-device FPS claim. Contents are dev-only until approval.
- Performance handoff: load only the active district theme; never draw both near and far, and never draw the master in the shipping mobile preset. Keep fixtures on existing station light budget; the studio-only multi-light rig is not a shipping feature. Reuse shared atlas/texture when integrating rather than embedding its copy 30 times.
- **Verification boundary**: 1,244 wall/floor/roof rays per bridge, 1,224 per interchange and 202 per city model, both sides and three lateral traces. Gates are for clearance/continuity, not a substitute for integrated player traversal, post-merge NPC visibility or performance inspection. Before replacing old trim, rerun the real fare → platform → transfer → second train on both sides + city portal with accompanying crowd, and review Godot screenshots. Do not claim approval, world insertion, merging or release on the basis of these files.

## Measured v3 model budgets (triangles)

|Theme|Route|Master|Near|Far|Surfaces|
|---|---|---:|---:|---:|---:|
|beaver|bridge|51332|20588|12688|7|
|beaver|city|9696|3814|2302|7|
|beaver|interchange|48520|20254|13018|7|
|neutral|bridge|38984|16144|10274|7|
|neutral|city|6928|2654|1554|7|
|neutral|interchange|37148|15368|9820|7|
|outcast|bridge|65572|23210|12320|7|
|outcast|city|11012|3780|1922|7|
|outcast|interchange|61504|21892|11712|7|
|redneck|bridge|68512|24348|13044|7|
|redneck|city|12184|4124|2054|7|
|redneck|interchange|63580|22770|12284|7|
|spacex|bridge|47384|17952|10390|6|
|spacex|city|8032|2936|1626|6|
|spacex|interchange|42908|16536|9758|6|

Standalone GLB totals, all 15 kits: master / near / far = 15128664 / 6759528 / 4744076 bytes.

**Independent checks:** 13,350 sampled geometry rays passed per tier (40,050 in three tiers), 45/45 models imported with their intended materials using Godot 4.7.2. Run `MODEL_DIR=models-near godot --headless --path preview --script res://verify_godot.gd` for the real, isolated importer gate. The original city entrance, ticket and real two-line transfer was additionally exercised through headless game input at 960×540: 63/63 on unmodified main; preview assets were not inserted in that test. The requested pre-insertion approval remains in effect.
