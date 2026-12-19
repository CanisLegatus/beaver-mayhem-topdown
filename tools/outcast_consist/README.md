# Оссуарий / Ossuary: Outcast rolling stock
Modelled in **Sculta 0.4.7**. The first and final car share one scanned-outward skull prow; the middle coach has two open gangway ends. Operator `outcast` only. A neutral stop is not a request for this stock.

## Rebuild
Install development dependencies outside the project: Node.js, npm's `sculta-3d@0.4.7`, Python 3 (NumPy/Pillow), and Godot 4.7.2. No dependencies or source GLBs are shipped to the app. From project root:
```sh
work=$(mktemp -d)
npm install --prefix "$work/tool" sculta-3d@0.4.7
python3 tools/outcast_consist/model.py "$work" "$work/tool/node_modules/.bin/sculta"
python3 tools/outcast_consist/pack.py "$work"
godot --headless --path . --script tools/outcast_consist/bake.gd -- "$work" "$PWD/assets/metro_consists"
godot --headless --path . --script tools/outcast_consist/check.gd
```
`model.py` writes human-readable .sculta per part and strict multi-part GLBs to the scratch directory. `pack.py` bakes Sculta's real instance transforms and sRGB material factors into the game's existing .res channel layout. Tiles are deterministic, 1×1024² compressible atlas. Light from sockets/candles is emissive (not a per-light process); mild periodic emission variation is bounded to ±10.3% with no strobe.

The .res pieces are final actual game inputs, not placeholder resources. The exterior includes a seven-section pierced skull (both true orbital bores and nasal aperture), separate sculpted teeth/zygomatic arches, metal casting and three-layer braziers. Interiors contain ribbed vaults, four-armed iron chandeliers, smoked lancet windows and scrollwork, sarcophagus benches, votive alcoves, memorials with skulls/etched numerals and flush burial slabs. Details are deliberately clustered at the sides, not placed in front of doors.

Meshes are shared between the two heads; each head has three surfaces, middle and doors each two, gangways one. All 9 doors on each side use the original bank and kinematic travel; no new per-candle nodes, colliders or realtime lights. `check.gd` runs the real vehicle and route operator classes, checking route-frontier semantics, decoded texture dimensions, walkable aisle, door transforms, double-ended stock and neutral fallback. This fixture is not itself a full campaign/playthrough or phone performance measurement.

## V2: charred cast and pipe organ
The central car keeps the same door and clearance envelope. Its side bays carry two folio racks, a ritual sideboard (chalices, reliquary, censer), and a real organ with eleven open pipes, drawstops, ivories and pedalboard. Near the keys use E or the existing 51px touch action “Играть на органе”; the organ is not actionable from the platform, inside other factions' trains or at doorway thresholds. Four spatial SFX cues rotate without overlap and honor focus loss and mute. Regenerate the original 48 kHz mono Ogg recordings with:
```sh
python3 tools/outcast_consist/organ_audio.py assets/metro_consists/ossuary_audio
godot --headless --path . --editor --import
godot --headless --path . --script tools/outcast_consist/organ_journey.gd
```
Valve noise, divided pipes, slight tuning offsets, sub-pedals and diffuse hall reflections are synthesized. No samples or recordings were downloaded. Modelled head and all new fixtures use actual Sculta exports. The updated skull uses a ten-section sculpted casting with two irregular countersunk orbits, a separate horseshoe jaw, open nasal chamber and depth-aware pitting/char texture.

## V3: pointed hood and furnace prow
The attached approved elevation informed new geometry on both leading ends: charred grey bone, deep asymmetrically canted orbits, proud brows/cheekbones, fang/mouth/grille transition, overlapping spiked armour, bronze joints, chained lanterns, ensigns and the little hooded hourglass figure. The reference itself is not shipped with the game. The existing middle coach, door and gangway mesh binaries, cabin layout and organ sounds remain unchanged. Both depth-faded smoke and continuous procedural fire share one small alpha surface in the immutable head. Below the cage, discrete black coke hides the coal emission rather than glowing as exposed geometry. No particles or extra real-time lighting.

Godot's native ArrayMesh index LOD keeps both skull silhouettes, plate skins, fangs and oven grille but drops tiny exterior fittings and the hidden inner fire shapes; the lead mesh is 41,364 triangles near, 33,114 at the screen-space LOD (V2: 31,524). Mobile frame rate is not measured by this stat. Build and verify with the same commands above. Keep both immutable head instances mirrored by the host; do not make a separate LOD node or patch neutral rolling stock.
