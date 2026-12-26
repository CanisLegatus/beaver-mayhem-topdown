# Rear service district art preview (no release)

Base: accepted head-lean branch `1405b0c`. Guard camera, door pivots,
cabinet contents, courier positions and timing are unchanged.

* Door and cupboard are warm natural oak, not slate or distressed paint. **Poly Haven — Oak Veneer 01**, Jenelle van Heerden, CC0 ([asset](https://polyhaven.com/a/oak_veneer_01),
  [license](https://polyhaven.com/license)). Actual 1.83 × 1.83 m 1k diffuse, OpenGL
  normal and roughness scans replace the old striped lacquer, with restrained
  palette grading and satin roughness; 0.54645 UV repeats per metre, local triplanar projection,
  mipmaps and anisotropic filtering. Original pine
  framework, brass handles and hinges remain intact.
* Two neighboring industrial sites, their service lanes and utility
  infrastructure extend both exterior viewing directions. Visible details
  are actual authored mesh geometry: masonry/trim, profile roofs and
  drains, door panels, window frames, pallets, utility wires, vegetation.
* 60 mesh batches, 38,758 exported triangles (21,334 source vertices).
  Closed door suppresses entirely occluded new exterior geometry; while
  moving/open the extension remains visible. Distant blocks and small
  details don't participate in directional-shadow submission; nearby
  structural masses do.
* The generator validates each new face against the existing van's
  conservative swept occupied volume. No new collision bodies, no change
  in road, door or courier logic.

## Reproduction
From the repository root, run `python tools/guard_sculta/rear_yard_textures.py`
(Python, NumPy, Pillow, SciPy), then
`blender -b -t 2 -P tools/guard_sculta/rear_yard_extensions.py` (Blender 4.3).
Run `python tools/guard_sculta/rear_painted_wood_scan.py` last to restore the
final authentic scanned satin oak finish. It verifies source JPEG hashes before
conversion. Godot import extracts the GLB texture images. Original generated masonry
maps are recreated into the excluded tools source folder; the embedded
GLB and corresponding runtime texture images contain the same authored
data.

Native A/B driver: `tests/guard_yard_material_review.gd`; starts an actual
test-menu shift and uses real touch swipes. It freezes clock and camera
only for each matched old/new capture, changing only the extra mesh
visibility and the two oak overrides. 960×540 desktop software renderer
results do not verify Android FPS.
