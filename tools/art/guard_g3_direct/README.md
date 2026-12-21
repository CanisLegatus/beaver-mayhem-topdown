# Rebuild the approved Blender G3 body

This is **authoring source only**. It is not a runtime dependency, and it does not
replace or retouch the separately accepted face, eyes, blink or gaze. Keep this
directory under `tools/art/guard_g3_direct/`. Keep its outputs outside every Godot
project and any Git checkout. Only a separate, reviewed change may copy the two
finished body meshes into the game.

## Required local inputs and tools

- The owner's already authorized source `zhuchka-g3-stand-neck.blend`, SHA-256
  `2fd8d48552da9517c9b357ee0b867b83fccd67ce2d05abc75415d61e782a8b63`.
  The builder rejects any other file. No assets, scans, binaries or project
  credentials are downloaded. The master, vendor model, procedural prototype
  and generated meshes are not included in this source bundle.
- [Blender 4.3.2](https://www.blender.org/download/releases/4-3/), with the standard
  glTF add-on and Blender's bundled NumPy; [BoneDry 0.2.0](https://github.com/wrong-nebula/bonedry/releases/tag/v0.2.0).
  Executables can be anywhere. Do not copy them into the repo or APK.
- Host Python 3.11+ and NumPy (Linux replay versions in `REPRODUCIBILITY.md`).
  Use a pinned project-managed installation or isolated environment.

## Run

From any directory, replace the example absolute paths with your local ones:

```sh
python3 /path/to/BeaverMayhem/tools/art/guard_g3_direct/build.py \
  --master "/path/to/approved/zhuchka-g3-stand-neck.blend" \
  --work "/path/to/separate-work/new-g3-build" \
  --blender "/path/to/blender" \
  --bonedry "/path/to/bonedry"
```

The work directory **must not exist**. The builder copies and checks the master,
makes its copy read-only, writes each stage in that isolated folder, and never
edits the supplied .blend or a checked-out runtime. Pin-checking happens before
any artifact is created. If inspection of the original whole figure is needed,
add `--comparison-witness`; the extra historical unskinned proof is staged in
`out/`, never in `runtime/`.

Only the following two results are intended for game import:
`<work>/runtime/zhuchka-rigged.glb`, `<work>/runtime/zhuchka-rigged-low.glb`.
They are imported by Godot and shipped by the existing quality selector. Preserve
the production Blender-G3 retarget and anchor in `scripts/jobs/zhuchka_motion.gd`
and `scripts/jobs/zhuchka_release_face.gd`, respectively; this directory does not
contain duplicate copies of them or apply any runtime patch. Its measured rig rest
points are separate from animation-time pose targets.

## Included files and exact roles

| File | Role |
|---|---|
| `build.py` | Validates SHA/tool versions, safely runs isolated stages, verifies the 38-joint contract, and writes stage logs and `build-report.json`. |
| `extract_and_lod.py` | Copies the G3 basis coordinates and faces exactly outside the old head; only rigid coordinate placement and a neck-overlap crop precede technical QEM. Writes the unretouched body witness plus 21,019/10,004 body-triangle LODs. |
| `historical_unskinned.py` | Optional inspection export of the exact full historical figure, including its non-runtime historical face. |
| `retarget_landmarks.py`, `src/legacy-rig.bd`, `src/rig-landmarks.json`, `src/standing-landmarks.json` | Retarget the inherited named skeleton to the published G3 source landmarks. No skin vertex alterations. The standing landmarks also document the powder-gray review model's anatomy and scale. The derived `zhuchka.bd` is created only in the work directory. |
| `coat_material_from_v4.py` | Unwraps the technical LODs and projects normals/AO and the project's existing varied coat material (512² near, 320² low). No source mesh edit and no vendor texture. |
| `bind_zhuchka.py` | Calls pinned BoneDry and joins its weights and original named joint hierarchy with the baked game buffers. |
| `settle_hidden_seam.py` | Displaces only the thin overlapping neck surface inward, by at most 1.15 mm, to stop z-fighting with the unchanged accepted face. |
| `PROVENANCE.md`, `src/grab3d-cc0-notice.txt` | Original-body attribution and separate project-authored contributions, with publisher-provided CC0 notice. No upstream mesh or textures included. |

`--verify-bytes` is an explicit strict check against the published candidate
hashes, not a promise of universal byte reproducibility. On a different OS,
glTF writer, math library, texture stack or NumPy binary, check the permissions,
shape and animation properties regardless of whether the GLB bytes match. Do
not disable the input hash check to make a different master build.
