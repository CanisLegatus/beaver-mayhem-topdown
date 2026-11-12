# Beaver Mayhem v0.3.0 — release report

Published: [GitHub v0.3.0](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.3.0), 2026-11-12 08:51:50 UTC. GitHub reports the same SHA-256 for both binaries, the checksum file and preview as the local artifacts. `evidence/v03/release-receipt.json` preserves the server receipt.

Tactical Mayhem & Living World continues the existing v0.2 game. The tavern economy, death reset, unique Trump quest, comic and jet Roadster ending remain intact. Earlier GitHub releases are preserved.

## Delivered behavior

Heavy 0.52-second log shots recoil, knock enemies back and transfer impulse/damage through collisions. Lumberjacks flank and evade, sometimes counter a log and warn before lethal charges. Engineers use three-projectile fans, real firing-lane evaluation, two owned turrets and support/electric drones. Musk channels limited two-car reinforcement calls, three orbital patterns and temporary area protection while retaining the existing rocket attack. Warnings, temporary fire, projectile teams, owner cleanup and object caps are part of the actual game loop.

The generator now has continuous world-coordinate terrain, large connected biome regions, eight tree variants and themed field/settlement equipment. Five connected footprint forms include large courtyard mansions. Physical interiors contain furniture/dividers and reachable role-based residents. Camera zoom changed from 0.90 to 0.82; LOW visuals reduce optional rendering cost without removing combat abilities.

## Actual verification

Headless import and all nine CLI suites passed. The maintained integrated suite has 51 assertions; the additional tactical suite passes 40/40, including two non-overlapping arriving cars and exactly eight deployed engineers. Quest reachability is 40/40 paths. Streaming covers 96 revisits, maximum nine chunks and 64 population actors; memory in the final recorded fixture declined from approximately 92.2 MB to 82.8 MB rather than growing with visits.

World data was sampled across 100 seeds: four biomes, five footprint forms, seven building uses, eight tree silhouettes, 1,096,979 props and 1,060 mansions across those 100 worlds. Actual interiors across 25 further seeds yielded 118 reachable entrances, 163 reachable residents and 2,284 connected navigable room samples. Twenty-seed comparison against the exact v0.2 rule measured a 3.60× characteristic linear region size.

The final input-driven quest run completed seed 1 on attempt 1 in 89.383 simulated seconds, HP 59, 48 kills and ten explored areas. It used actual input, projectiles, physical movement, paid trade, explicit interaction, comic and takeoff; no extra HP, teleports or forced win. The bot's predictive precision is not a human difficulty assessment.

Actual Godot graphical captures cover the new scenes and old ending, plus chunk boundaries at three zoom levels. A separate Linux stress fixture runs 64 mixed enemies with actual abilities, rain, lights and shadows. Final stress: 60 FPS; frame median/p95 16.67/16.67 ms, process p95 14.15 ms, physics p95 14.024 ms, 54 active field objects. Raw renderer/device identification are preserved in `evidence/v03/performance-v03.log`. The fixture uses extra HP only to retain the load and does not claim normal survival.

Android is a signed **debug APK**, ARM64 only, package `org.canislegatus.beavermayhem`, version 0.3.0/code 3. Its signing certificate matches v0.2. Signature verification, manifest/ABI and payload checks passed; no runtime permissions are requested. Source atlases, tests, documentation and keys are excluded. The Linux x86_64 archive contains an embedded-data executable, instructions and game/Godot/third-party notices; exported headless and graphical startup checks are recorded. Artifact SHA-256 values are published in the release's SHA256SUMS.txt.

## Limits

No Android phone/emulator is connected. Physical installation/update, thumb ergonomics, device audio routing, suspend/resume, thermal/battery behavior and sustained 60 FPS on POCO X7 Pro have not been measured. Desktop timing is not a phone guarantee. Seed samples and bot playthroughs are finite; human difficulty and long play sessions still need hands-on feedback. Resident art reuses the original keeper with role/palette/motion variations, while new props/vehicles/drones are locally authored. Convoys use validated cardinal road routes and retry when no safe route/capacity exists.

No licensing changes, APKs or signing keys are committed. See `TESTING.md`, `BALANCE.md`, `ARCHITECTURE.md`, `ASSETS.md` and `V03_WORKLOG.md` for reproducibility and implementation details. The previous release report is preserved as `REPORT-v02.md`.
