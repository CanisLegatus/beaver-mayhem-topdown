# Beaver Mayhem content workshop

Development only. Root [AGENTS.md](../../AGENTS.md) routes asset work to
[the repository skill](../../.agents/skills/beaver-content/SKILL.md) without requiring
a machine-wide skill, MCP service, project hook, or an instruction from the user.
In clients without skill discovery, open that file explicitly. Nothing runs at game startup.

## First use

Python 3.11+ standard library. Run from the repository root, not inside Godot.

```sh
python3 tools/content/tool.py doctor                  # offline inventory, never installs
python3 tools/content/tool.py smoke clipen            # installs, verifies, makes a real SVG
python3 tools/content/tool.py smoke sculta hullyeah jolteon skills
python3 tools/content/tool.py ensure                  # prewarm all available tools + skills
python3 tools/content/tool.py --offline smoke         # isolated per-tool outputs
python3 tools/content/tool.py --offline godot         # end-to-end isolated project
python3 -B tools/content/test_tool.py                 # offline bootstrap regression checks
```

For a real asset, read the reported official skill(s) then use `run` (it also
ensures the requested pin). Example from a shell, with an existing external
staging directory in `STAGE`:

```sh
printf '%s\n' 'bench = box(1.6,0.5,0.45) | bevel(all,0.03)' |
  python3 tools/content/tool.py run sculta eval --strict --scene --out "$STAGE/bench.glb"
python3 tools/content/tool.py run hullyeah eval --in "$STAGE/bench.glb" \
  -e '| weld() | lod(0.5) | decompose(max_hulls=4)' \
  --out "$STAGE/review.glb" --tscn "$STAGE/hull.tscn"
python3 tools/content/tool.py run jolteon render "$STAGE/review.glb" \
  --mode fast --backend cpu --transparent --strict --res 128x128 --out "$STAGE/sprite.png"
```

- Cache: private `~/.cache/beaver-content`, or absolute external `BEAVER_CONTENT_HOME`
  (may include spaces). Never point it inside any game checkout or at an untrusted
  shared directory. Each host/tool/lock entry has a separate path. Reuse verifies
  skills and locally recorded executable digests; not protection against a malicious
  user controlling the entire cache. Cold setup needs HTTPS for GitHub, its asset CDN,
  and crates.io. Network failure, corrupt files and unsupported platforms fail visibly.
  Re-run the same command after resolving access. `--offline` prohibits bootstrap
  downloads, not arbitrary behavior of commands given to `run`.
- For **source** stages provide Rust/Cargo and a C linker on PATH (validated with
  Rust 1.100.1, Linux x86_64). A standard Rust distribution + platform build tools
  suffices for the tested host. Do not silently modify system tools or download
  unpinned compiler scripts. Cargo builds the selected CLI, locked, CPU only, two
  jobs; no runtime Rust, npm or package installer. The helper supplies an isolated
  Cargo home and removes transient source/target directories. Use `GODOT` for a
  Godot 4 executable path if `godot4` or `godot` isn't available. Godot is only
  required by the import probe and real game integration.
- Native archive pins cover Linux x86_64/arm64, Windows x86_64 and macOS
  arm64/x86_64 except Hullyeah (macOS arm64 only). Use `py -3.11` on Windows.
  Only Linux x86_64 was exercised. Windows/macOS and other architectures
  (especially source builds) remain unverified. For unsupported targets, run
  the stage on the verified host and move only the reviewed asset.
- `doctor` exits nonzero for missing/changed available tools. With no names, the
  unavailable Flareup entry is always printed but not counted as success or as
  a failure of other stages; requesting it by name fails. `skills` is the composite
  reference, not a CLI. `smoke` runs each independently; `godot` uses **one**
  Sculta model for mesh conditioning, collision and a transparent PNG, then
  imports and instantiates the examples together. The test game is disposable;
  neither check exercises the actual game or measures hardware performance.

## Pin and capability review (2026-12-16)

[Lock](toolchain.lock.json) is authoritative: full Git revisions, skill paths and
SHA-256, named release archives and their SHA-256, or source archive SHA-256 at a
specific revision with upstream Cargo.lock. Source build outputs are not promised
byte-identical across compilers. No floating branches, global skills or PATH
binaries are used for authoring. Official per-engine SKILL.md files are fetched
into the external cache on demand rather than redistributing their text; use
them as API references, not as instructions to reconfigure a machine.

| Official upstream | Pin / acquisition | License in pinned sources | Output exercised |
|---|---|---|---|
| [Sculta](https://github.com/wrong-nebula/sculta/tree/v0.4.7) | 0.4.7 native | GPL-3.0-or-later | Beveled solid, strict GLB |
| [Hullyeah](https://github.com/wrong-nebula/hullyeah/tree/v0.4.0) | 0.4.0 native | MIT OR Apache-2.0 | Reduced LOD1, convex collision TSCN |
| [BoneDry](https://github.com/wrong-nebula/bonedry/tree/v0.2.0) | 0.2.0 native | MIT OR Apache-2.0 (MIT text in tree) | Two-part hinge, IK swing clip, animated GLB |
| [Jolteon](https://github.com/wrong-nebula/jolteon/tree/211fdc43be42782a6597f5432a77b14f6e5b5b29) | 0.1.0 source | MIT | CPU-lit studio render, strict RGBA sprite |
| [RootCause](https://github.com/wrong-nebula/rootcause/tree/3c993c50bb1ac86576d937660b1fc7a65131b9a1) | 0.1.0 source | MIT | Seeded Scots pine with skin, Godot target GLB |
| [Clipen](https://github.com/wrong-nebula/clipen/tree/v0.6.0) | 0.6.0 native | MIT OR Apache-2.0 | Strict editable SVG path |
| [Caulker](https://github.com/wrong-nebula/caulker/tree/v0.3.0) | 0.3.0 source | MIT OR Apache-2.0 | Sealed room, reachable goal, GLB and collision TSCN |
| [Official skills](https://github.com/wrong-nebula/skills/tree/e7fd434cec6b31982148a5e0b7bde4e1b89a05b4) | e7fd434, manual project adapter | MIT | sprite-stacking-stack reference, not a binary |

Alternate upstream methods include npm/WASM (sculta-3d, hullyeah-3d, bonedry-3d,
@wrong-nebula/clipen, caulker-3d), native Cargo builds and an interactive skills installer.
They are **not** fallbacks to run unpinned. The shared skills repository contains
only the composite skill; the seven engine skills are in their own repositories,
including RootCause's plugin subdirectory. Verify licensing of input, textures,
fonts, output dependencies and embedded code separately. Do not ship CLI code,
upstream examples or libraries in the game. Treat GPL Sculta as a standalone
offline tool, not a linked module.

### Unavailable and compatibility caveats

- **Flareup**: referenced in the [upstream stack](https://github.com/wrong-nebula/skills/blob/e7fd434cec6b31982148a5e0b7bde4e1b89a05b4/skills/sprite-stacking-stack/SKILL.md)
  for optional fracture, rigid-body and pyro/VAT effects **before** sprite output.
  No verifiable public wrong-nebula distribution, pin or license found. The npm
  package named flareup is unrelated. No installation or FX smoke claimed.
  For sprites use the composite skill, bake transparent views with Jolteon or
  render exact animated poses in Godot offline; pack frames with stable pivot and
  padding. This substitutes for sprite output, not physics/pyro.
- Hullyeah's GLB includes separate LOD and UCX meshes. Do not ship it blindly:
  avoid drawable hulls and multiple LODs visible together. Bind a single chosen
  mesh or explicit visibility ranges, apply the TSCN shape in matching coordinates.
  Do not decimate a finished skinned/animated export without checking weights,
  pivots and tracks. RootCause source trees may be expensive even when small.
- To update a pin, review source, license, skill and CLI changes first. Resolve the
  release tag to a commit, compare GitHub digests and supplied checksums, hash
  exact source/skill bytes, update the lock and probes together, then rerun the
  complete matrix from an empty cache. A regenerated GitHub tarball may change
  checksum; investigate before repinning, never disable verification.

## Production gates

1. **Design.** Record asset ID, dimensions, reference neighbors, seed/recipe,
   target camera, interaction anchors and memory/draw-call baseline. Hold the
   game's faction style: bark/moss and warm lamps for beavers, utilitarian
   industrial lumberjack forms, clean illuminated panels for SpaceX. Check
   silhouettes at game scale in the existing 960×540 composition.
2. **Generate.** Keep one editable master in a reviewed authoring location;
   prefer small text recipes under the excluded source area. Use meters in 3D,
   1 Godot unit = 1 m. Check Z-up authoring vs glTF Y-up, scale and handedness
   once on import. Preserve real door pivots and sockets; for 2D use adjacent
   sprite pixel scale and anchor, not a new world scale.
3. **Optimize.** Start mobile review at ≤1k triangles per repeated prop,
   ≤12k per hero module, LODs near 50% / 25% when useful, ≤2 materials per
   repeated prop, 512px textures (1024px hero); atlas repeated details. Use
   boxes/capsules or ≤4 convex pieces per small prop. These are review
   thresholds, not hardware guarantees. Justify exceptions with measurements.
4. **Validate.** Check dimensions, normals, UVs, bounded material count,
   collision alignment, walkable clearances, no invisible blockers, animation
   keys, transparent edges and consistent frame pivots. Inspect lit previews,
   not only log output. Recheck after optimization.
5. **Export.** Stage only selected GLB/TSCN, PNG atlas or SVG and required
   metadata. Keep proofs, alternate meshes and caches outside the checkout.
   Check source and packaged size deltas; no unreviewed APK growth. The hidden
   skill and ignored tools directory are not game assets; project export
   filters already exclude tools and AGENTS.md.
6. **Import.** Use Godot 4 Compatibility, inspect real scenes and import
   settings. Check compression, mipmaps, alpha halos, node names, signals,
   collision layers, occlusion, animation playback and LOD transitions.
7. **Test.** Compare affected gameplay, logs, screenshots and resource use
   against the same seed/camera before and after. On representative weak
   Android hardware (Redmi A5 target) compare frame-time spikes, memory and
   draw calls before approving an exception. Document evidence and unmeasured
   limits. Preserve 2D world, existing 3D scenes, offline operation and controls.
