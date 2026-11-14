# v0.9 generated world art

Six built-in ImageGen outputs are retained in `assets/source/v090/` with exact prompts in `imagegen.json`. `tools/prepare_v09_assets.py` slices/crops/resizes without drawing substitute artwork and preserves generated alpha. Runtime output: 47 sprites/tiles plus `assets/menu_v09.png`; per-output hashes are in `docs/evidence/v090/assets.json`. The human-specific atlas supersedes unused animal-like character cells from the first atlas. Source atlases are excluded from game exports.

New assets include item and weapon-upgrade icons, three faction building families, houses, peaceful civilian/worker variants, elder/Raskolnikov, terrain/road materials, decorations/parking infrastructure and boss/Resurrection effects. Boss action animation combines these sprites with in-game windup, movement, burrowing, rotation and area telegraphs. The menu uses aspect-preserving presentation of the four-character key art.

Earlier asset records follow.

# v0.8.0 vehicle artwork

All six vehicle models were generated with the built-in `image_gen.imagegen` tool during this update, one transparent overhead sprite per model. No external generation API or paid stock artwork was used. Original generated PNGs and exact prompts/tool/output hashes are committed in `assets/source/v080/` and `imagegen.json`. SpaceX uses recognizable silver Semi/Cybertruck silhouettes; rednecks use industrial wood-hauling/troop trucks; beavers use timber/log construction.

`tools/prepare_war_assets.py` performs deterministic alpha-bounds cropping, downscaling and transparent padding using Pillow. It preserves originals; it does not synthesize substitute vehicle illustrations. Final sprites are `assets/vehicle_{spacex,redneck,beaver}_{supply,infantry}.png`. Physics/model dimensions are independent of source pixel dimensions. The APK includes imported final textures, while export excludes all source artwork, tools, test fixtures and documentation. Runtime vehicle asset loading and alpha are checked by `tests/art_assets.gd`.

Older artwork provenance follows.

# Asset provenance and reproducibility

Original character and environment atlases were created with the built-in imagegen tool using the project specification. No downloaded commercial or third-party game art. Source PNGs live under `assets/source/`; generated outputs are copied into this project. Raster generation itself is nondeterministic; the committed source atlases are the reproducible starting point.

Character prompt: consistent dark inked cartoon sprites in a transparent 2×2 atlas, steep overhead view; beaver with incisors, flat tail and wooden log launcher; red plaid lumberjack with axe; white hardhat engineer with blueprints; satirical dark-jacket Musk with mini rocket launcher. Amber/teal accents, no labels or ground.

Prop prompt: transparent 2×2 atlas of bark log bundle, weathered teal sawmill roof with amber lamps, overhead spruce canopy and rope-bound crossed wooden crate, dark cartoon painterly style, no characters or labels.

`tools/build_assets.py` crops the saved atlases using Pillow, normalizes them for runtime import, and synthesizes original PCM WAV sound effects and a 16-second looping bass/percussion sequence using standard Python math and wave. Random audio noise uses a fixed seed. No external audio samples, protected music or paid assets are used.

Projectile illustrations, particles, rain, HUD, puddles and fence details are drawn with Godot's native 2D API. Parameters are separate from combat state. The MIT license covers the source and authored asset preparation code; generated graphics are included for use with the project without claims of third-party authorship or exclusive copyright.

The final action atlas adds six poses per actor (24 transparent cells): idle, two alternating walk steps, attack preparation, release/recoil, collapsed death. Runtime selects these actual frames and adds breathing, recoil, rotation and hit modulation. This is a short animation set rather than eight hand-drawn directional sets. Aim rotates the character/weapon together on the top-down plane.

A generated seamless wet-mud texture completes the floor. Runtime assets total 33 PNGs (four character portraits, four props, 24 action frames, one floor) and 14 original WAV files (13 effects plus one music loop). `assets/source/prompts.json` records the prompt set and tool mode. No external license dependencies were introduced.

## v0.2 additions

Built-in `image_gen.imagegen` produced four new original atlases, retained as `assets/source/npc-v02.png`, `vehicles-v02.png`, `furniture-v02.png`, `terrain-v02.png`. The first provides three expressive poses each for Trump and a friendly beaver keeper. Vehicles contain a detailed white/black rocket and a red overhead sports Roadster with two jet nozzles. Furniture contains bed, table/stools, bar, wardrobe, chair and stove. Terrain contains forest, meadow, cobblestone and river water.

`tools/prepare_v02.py` deterministically crops/normalizes the 18 runtime images and synthesizes original rain ambience. There are now 51 runtime PNGs and 15 WAVs including music. Frame animation, roof alpha, steering, rocket flames/trails, comic layout and car boarding/takeoff are implemented in Godot. Prompts and source-to-output mappings are recorded in `assets/source/prompts-v02.json`. No CLI image API or external stock assets were used.

## v0.3 original illustrated additions

`tools/build_v03.py` is the complete deterministic Pillow source for a wedge-bodied steel Cybertruck (glass, light bar, separate wheels, panels and cargo bed), two four-rotor drone silhouettes, turret base and independently aimed gun, eight tree silhouettes, crops, tractor/cart, hay, stump, shrubs, stone, fence, timber, flowers, well, four shingle materials and periodic neutral terrain. Supersampling, directional shading and seeded grain are authored locally. There are no external art inputs for this set.

The same script synthesizes eleven new PCM effects: heavy shot, reflection, collision, charge, deployment, electricity, shield, radio, engine, orbital and turret cues. Existing character action frames are reused with real motion, recoil, counter/charge indicators and hit effects; this is a composite animation approach, not new full directional character sheets. Residents reuse the original keeper character with role/color/scale and movement variations.

Runtime polygon effects provide headlights, orbital columns, impact warnings, temporary flames, personal/area shield boundaries and electric arcs. Actual graphical captures are preserved in `docs/evidence/v03/`. All new visuals were inspected at game display size; the style is deliberately inked and simplified. No third-party license dependency or licensing change was introduced.

## v0.3.1 imagegen refresh

The procedural v0.3 prop/material set described above is superseded. New runtime art is imported exclusively from built-in imagegen source PNGs in `assets/source/art-refresh/`. `manifest.json` preserves individual prompts; `jobs.json` defines expected coverage. `tools/import_imagegen.py` only crops alpha bounds, uniformly scales and pads transparent sprites, or downscales opaque material tiles. It does not paint content. `tools/build_v03.py` retains deterministic audio synthesis and runs this importer.

Eight overhead canopies, farm/woodland equipment, vehicles, drones, turret parts and nine material tiles match the original illustrated characters. Additional vegetation, workshop equipment, separate projectiles, fire/smoke/impact/jet effects, bridge/window/coin/puddle illustrations and three poses each for a villager and carpenter fill previously missing images. Existing actors, Trump, keeper, Roadster and furniture remain original style anchors.

`tools/audit_art.py` verifies the planned set, source provenance, transparency, all runtime PNGs and byte-identical preserved original assets. Coverage and import records are saved under `docs/evidence/art-refresh/`. Functional warnings, HUD geometry, lights, rain, shield boundaries and small particles remain native drawing effects for readability.


## v0.4 original imagegen additions

Four individual built-in imagegen calls produced `road_dirt`, `road_crossing`, `npc_cook` and `npc_farmer`. Source PNGs and exact prompts are in `assets/source/v04/`; `tools/import_v04.py` only crops alpha, scales and pads. The two civilian sprites use composite motion; no new full directional pose sets are claimed. The dirt/gravel material and crossroad sprite replace native drawn road strips, while bridge art remains original. `docs/evidence/v04/art.json` records source hashes and runtime destinations. Combined runtime coverage is 114 PNGs: 63 refreshed/new generated images and 51 unchanged original images.


## v0.5

The investigation reuses existing original resident/worker/keeper sprites, blueprint paper texture and Cybertruck artwork. Physical signboards and atlas geography are drawn in Godot from deterministic data. No third-party assets or new external licences were introduced. Screenshots under `evidence/v05/` are actual Godot Compatibility captures; scripted fixture HP is explicitly not gameplay difficulty evidence.
