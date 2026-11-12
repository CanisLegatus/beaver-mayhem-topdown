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
