# Beaver Mayhem v0.2 — delivery report

Implemented the existing project's world/combat update: isolated Android touch IDs and mouse emulation, lethal close-range lumberjacks and stronger ranged attacks, detailed compact multi-phase rockets that ignore scenery but damage the player, and a seeded 12800×12800 streamed world.

Four complete first-level biomes populate the square map: forest, fields, lumber settlement and suburb. The beaver starts safely by a winding river with bridges. Seeded buildings can be entered; room layouts, furniture and roof fades work in gameplay. Local neutral merchants and the main tavern support dialogue, physical-coin-funded healing, log damage and fire-rate upgrades. AI uses FOV/LOS and last-seen memory with permanent hostility; distant unloaded territories can repopulate. Death regenerates the world and clears money, improvements, exploration and loot.

The objective is now the unique invulnerable Trump NPC. Explicit interaction opens one of four illustrated offline comic scripts. The finale walks him outside when required, boards a detailed red sports Roadster, ignites two engines and animates takeoff with flame, smoke, light, sound, scale and shadow. Victory follows the completed flight, not enemy clearance.

Real CanvasModulate, pooled PointLight2D sources, tree/wall occluders, window/door lighting, muzzle/engine/explosion flashes, variable rain and rain ambience supply the nighttime setting. New original assets were made with built-in imagegen; source atlases, prompts and deterministic preparation scripts are committed. See ASSETS.md for all paths.

## Delivery and play

- Repository: https://github.com/CanisLegatus/beaver-mayhem-topdown (private).
- Release: https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.2.0
- APK: `builds/beaver-mayhem-v0.2-arm64.apk`, signed debug ARM64, version 0.2.0/code 2.
- Android: left stick movement; right stick aim/fire; TALK near an NPC; MAP for exploration and the tavern's rumour. Linux: WASD/mouse/LMB, E, M, Escape, R.
- v0.1 release remains available. APKs/keystores are not in source history.

APK SHA-256: `69da7e2f53a1c7a7a6875e08ee39c705f46012323899242d0ebfa7bb73c0a684`

## Evidence and limits

51 integration assertions, eight input regressions, three compact combat checks, 40 NPC paths across 20 seeds, 96-visit streaming stress and a normal full input-driven quest run passed. Linux graphical execution was inspected and a separate 48-enemy fixture measured 60 FPS. Details and raw logs are in TESTING.md and `docs/evidence/v02/`.

A real phone/emulator was not connected: Android installation and real-touch/performance remain unverified. No claim of 60 FPS on Poco X7 Pro. Roads intentionally use connected crossroad corridors; the biome mix, objects, buildings, interiors and quest vary. Junkyard, camp and SpaceX are configuration extension points rather than three additional completed biome regions. UI/comic dialogue is English. No persistent saves or metaprogression. Human difficulty/touch feedback is still needed.

The next useful iteration is phone installation/playtesting, touch and difficulty tuning, then more organic road composition, expanded interior/animation variety and implementation of the remaining biome content.
