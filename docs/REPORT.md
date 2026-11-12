# Beaver Mayhem v0.4.0 — The Pursuit

Delivery extends v0.3.1; previous reports and releases remain preserved in `REPORT-v031.md`, `REPORT-v03.md` and earlier evidence directories.

## Delivered

Persistent squad/member data retains identity, health, hostility, attack/ability cooldowns and finite Musk budgets across presentation unload. Confirmed death marks records before loot; unloading and revisiting cannot generate money or resurrect killed actors. Nearby damage, swept log near-misses and visible sightings share a local alarm. Lost-sight groups follow a bounded recorded movement trail, explicitly an abstract tracking mechanic rather than vision through walls.

Screen-distance sprint suppresses attacks and ends before close combat, including pickup rendezvous; attacks/charges wait 0.45 seconds after sprint. Shared 20-unit navigation, retained agent routes, obstruction detection and physically checked firing lanes support loaded combat. A coarse world road graph advances virtual pursuers. Cybertrucks warn, board existing wounded identities, reserve active capacity, travel and unload those same members. Each squad has two successful rides per run; at most two pursuit cars are active. Musk reinforcement calls remain separate and finite.

Squad patrols share waypoint phases with distinct formation slots. Villagers, carpenters, cooks and farmers walk, read, work, cook, tend plants, rest and seek shelter; only merchants offer trade. Original trading/upgrades, Trump search, comic and real Roadster takeoff remain. Original dirt/gravel wheel-rut roads and crossroads use continuous world coordinates. Four new built-in imagegen assets retain original sources/prompts and crop/scale-only preparation; provenance audit covers 63 generated sources, 114 runtime PNGs and 51 byte-identical retained originals.

## Verification

Headless editor import and all twelve `tools/check.sh` suites passed on the final implementation. Integrated 51/51, tactical 40/40, pursuit 50/50 (including three hidden-player information checks), quest reachability 40/40, 96 streaming traversals with at most nine chunks/62 active enemies, 100 deterministic world seeds and 25 streamed-interior seed fixtures: 118 doors, 163 residents and 2284 connected room samples. The separate region comparison retains characteristic linear scale 3.60× v0.2.

Final ordinary-health input bot: seed 26, fifth attempt, 132.733 simulated seconds, HP 75, 62 kills, ten explored areas and four paid damage upgrades; actual comic/boarding/takeoff/victory completed. No teleport, extra health or forced victory. Earlier attempts died normally; this is one completed integration route, not proof that every seed/attempt wins. The finite controller budget and failed-development observations are documented in `V04_WORKLOG.md`.

The separate continuous-input endurance fixture ran 120 simulated seconds over 23,119 world units and 22 chunks. It observed virtualization, retained a wounded pursuer's unique identity/HP, produced no rewards and stayed within 64 active enemies/two pursuit cars/nine chunks. Explicit high fixture HP keeps lifecycle observation alive; it is not ordinary-health survival or a timing measurement.

Reviewed actual graphical output for roads/chunk boundaries, patrol/sprint, vehicle arrival/unloading and civilian art, plus the world/combat/finale capture set. Twenty-nine images are preserved under `evidence/v04/scenes/`. Staged captures use additional HP where documented and do not establish normal survival.

Isolated Linux graphical stress, after other game/check jobs exited: 64 initial real mixed enemies, bounded abilities, rain/shadows/projectiles. Callback-to-callback wall frame median/p95 was 16.576/22.194 ms; engine-reported FPS 59, process p95 14.547 ms, physics p95 24.040 ms, 59 field objects and 56 remaining population actors. Godot 4.7.2 Compatibility / Mesa AMD Radeon Graphics. Fixture health sustains load only. Wall frame time and engine FPS are separate observations; this is not a sustained-60 or phone-performance claim.

Android debug APK: package `org.canislegatus.beavermayhem`, version 0.4.0/code 5, Android 7+ (min SDK 24), ARM64 only, target SDK 36. APK ZIP integrity and v2/v3 signatures passed; signing certificate matches v0.3.1. No runtime permissions. Source art, docs, tests, tools, build output and signing keys are excluded. Linux x86_64 embedded-data executable passed headless and graphical 600-frame startup checks without script/Godot errors. Its archive contains the executable, run instructions and game/Godot/third-party notices. Artifact SHA-256 values are recorded in `evidence/v04/SHA256SUMS-v0.4.txt`.

Prepared for a separate [v0.4.0 GitHub release](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.4.0); prior releases are preserved. Publication receipt is recorded after upload verification.

## Limits

No Android device or emulator is connected. Physical installation/update, touch ergonomics, audio/suspend behavior, battery/thermal effects and POCO X7 Pro performance remain unmeasured. Desktop stress, fixed-FPS lifecycle fixtures and precise input bots do not establish these outcomes or human difficulty. Quest-bot failures and earlier timeouts are recorded in the work log; a completed bot route does not mean every attempt/seed wins. World/seed coverage is finite.

Offscreen travel is an abstract road-graph simulation without physical combat. Loaded physics and attack LOS remain separate. Civilian routines are short composite poses/movements, not a full daily-life simulation. Small-radius navigation can require obstruction recovery or transport; this is not a proof of perfect movement through every generated layout.

APKs, executable archives and signing keys are excluded from Git. Source prompts, actual QA logs, capture evidence and artifact validation are preserved separately under `docs/evidence/v04/`.
