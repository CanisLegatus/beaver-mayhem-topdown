# Imagegen art refresh

User request: replace the inconsistent programmatic v0.3 graphics, fill missing production sprites, and match the original v0.1/v0.2 imagegen style. Existing original character poses, keeper/Trump, furniture, rocket/Roadster, base props and terrain atlases are style anchors, not placeholders to discard.

Style: detailed inked, hand-painted dark cartoon, amber highlights, teal shadows, organic silhouettes, overhead game camera. No flat geometric replacement art. All newly authored raster content must originate in built-in imagegen. Scripts may only crop/normalize/pad generated images for runtime; they must not paint replacement content.

Coverage will be tracked per runtime image and per visible primitive that needs an actual illustration. Functional HUD geometry, telegraphs, lights and physics remain code-based for scaling/readability. Audio is unaffected by raster generation.

Work groups:
- Replace all 30 programmatic v0.3 images: eight trees; bush/stump/rock/timber/flowers; wheat/corn/hay/tractor/cart/fence/well; Cybertruck; guard/electric drones; turret base/gun; four roof materials; continuous ground material.
- Fill missing natural/settlement graphics: fallen tree, roots, undergrowth, barn/workshop equipment, planted garden details and interior floor/wall materials where needed.
- Replace illustrated-object primitives: log/axe/blueprint projectiles, turret shell, fire and impact/jet effects where silhouettes are currently schematic.
- Add distinct resident/worker art, preserving existing NPC interaction and movement.
- Audit retained original imagegen assets for style, transparency, anchors and native display scale.
- Save prompts, source PNGs, a per-asset manifest and game-size contact sheets. Import, run CLI checks, inspect real viewport captures and only then package a new patch release.


Completed for v0.3.1: all 59 planned images are generated/imported. Audit reports 30 procedural replacements, 29 new images and 51 byte-identical original images (110 runtime PNGs total). Missing references: zero. The game-scale gallery and 22 actual scene captures cover all required world/combat/finale scenes. Visual review reduced puddle brightness via runtime tint; no source pixels were repainted.

Full `tools/check.sh` passed after final code changes, including the art-assets suite. Source prompts are in `assets/source/art-refresh/manifest.json`; imported sizes/hashes, coverage and screenshots are in `docs/evidence/art-refresh/`.
