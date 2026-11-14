# Beaver Mayhem v0.8.0 — Wheels of War

## Delivery

Android ARM64 debug/test APK, Godot 4.7.2 Compatibility, package `org.canislegatus.beavermayhem`, versionName `0.8.0`, versionCode `13` (previously 12). No runtime Internet permission, inference runtime or LLM/API integration. Existing debug signing identity is retained (certificate SHA-256 `e4d1bfe409ce48efb1858dbe372dd256088f22c851e038e70701f330782e35c7`). APK: 50,837,560 bytes; SHA-256 `17d3d72e18a59f23764db3512ddb676cc9d895e03062756e3ad2f044f2c80e5e`. All earlier tags/releases remain.

- [GitHub Release](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.8.0)
- [APK](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/download/v0.8.0/beaver-mayhem-v0.8.0-arm64.apk)
- [Published checksum file](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/download/v0.8.0/SHA256SUMS-v0.8.0.txt)
- Evidence: [v080](evidence/v080/); artifact metadata and publication verification are recorded there after export/publication.

The user authorized post-implementation testing on 2026-11-14. Historical v0.7.x no-test reports remain intact. No tests/profiling were run before implementation; an isolated v0.7.2 source baseline was profiled afterward for context.

## Persistent transport and economy

Every full province has three physical HQ parking bays, a driveway and road entry. New worlds seed 75 assets (one supply/two infantry per province). `fleet.gd` owns ID, faction, model/role, HP, home/slot, position/heading, route/index, status, task, passenger ID references and cargo. The operation, custody or pursuit roster owns the actual soldier records. Physical vehicle scenes never create an independent army.

Six ImageGen sprites are integrated: Tesla Semi/Cybertruck, industrial logging supply/troop trucks, timber supply truck/log-armored carrier. All originals, exact prompts, tool provenance and output hashes are in `assets/source/v080/imagegen.json`. Pillow only trims alpha bounds, scales and pads; it does not draw replacement illustrations. Source art is excluded from exports.

Purchases atomically deduct faction cash/wood/industry and allocate an unoccupied bay. Destroyed assets remain recorded, and replacements require resources. AI replenishes its one-supply/two-infantry target only with sufficient treasury and a vacancy. Headquarters UI lists actual vehicles/HP/status/passengers, prices and purchase errors. Supply trucks have no troop seats; current supply trips load 40 stock. Infantry seats are 4/8/6 (SpaceX/redneck/beaver); large Cybertruck detachments require multiple actual cars. Exact costs/HP/speeds/dimensions are centralized in `war_balance.gd` and summarized in BALANCE.md.

Status flow includes Parked → Loading → Traveling → Unloading → Returning, with Disabled/Destroyed and explicit pursuit pickup/lease states. Loaded cars use physics; far cars consume the same route in strategic simulation. Arrival is a positional event, not a free reinforcement timer. Vehicles return to their bay after use. Revoked access/captured recipients abort safely and return actual passengers/cargo; a captured home attempts accessible rehoming with available parking, otherwise the vehicle is disabled until a safe route exists.

Destruction loses cargo once. A deterministic half of passenger IDs survive with up to 40 further wounds; they remain at the wreck and must reach the destination to count as reinforcements. Custody convoy destruction releases the unique Trump and wounded escorts; canceling returns the same escort. An empty returning custody vehicle no longer changes a target already delivered. Older pursuit groups request a real parked infantry vehicle, wait for its pickup arrival, lease that asset and return it after disembarkation. Witness betrayal dispatches an existing garrison through the same regular reinforcement/assault operations; it waits when actual transport or a permitted donor route is unavailable. It no longer creates an event-only car or free mixed-faction squad.

## Local battles and guard behavior

Each patrol defense/organized assault records sides, enrolled/dead IDs, local tickets, active IDs and wave time. Death and join are deduplicated. Tickets are tied to actual living participants, including reserve records; they do not create new soldiers. Separate allied sides retain their original faction, roster and ticket count. Physical limits: 12 per side, 24 per battle, 40 across physical battles, with 4-second waves; nearby battle selection prevents offscreen reservations consuming the active budget. Ended history is bounded.

Defense starts requesting reserves after 30 seconds. Up to two eligible friendly/allied donors need a permitted road route, actual spare infantry seats and 50–75% available soldiers, retaining ceil(25% of max(current strength, 9+3*barracks level)). Occupied/missing trucks cannot be replaced by supply vehicles or free spawns. Only unloaded survivors join the receiving garrison/defender roster and local tickets. Physical battle authority suspends mathematical casualties. Capture requires clearing the defending roster and holding the HQ for 75 seconds; occupation changes all nine chunks together.

Guard memory records intrusions, attacks, suspicion, negotiations, payments, permits, last contact and state. Unauthorized entry first raises Notice; a nearby visible guard issues an 18-second warning in a touch-sized four-action panel. Leaving reduces suspicion; negotiation depends on reputation/trust; $35 buys 300 seconds of local passage if no active attack blocks it. Ignoring the warning escalates. A first attack immediately makes local guards hostile, including when global reputation was friendly. Map and command panels keep strategic time running.

Ordinary pursuit respects province ownership and actual military-access/alliance terms. It retains last seen/contact and the reason for holding at a boundary. Explicit raids/assaults/interceptions retain access to their authorized operation target. Far pursuers retain ID, wounds, goals and territorial constraints.

## Roads, movement and simulation

The full 16×16/800-unit world, 25 complete 3×3 provinces and accessible neutral fringe remain. Roads are 160 units wide, with opposing right-hand lane offsets of 36. HQ bays/driveways and road corridors exclude procedural buildings/props. Rare mansion wings fit the corridor rather than blocking it. Vehicle movement caches routes and uses short-range checks, stable ID yielding and physical sidestep/reverse recovery. This is lightweight local avoidance, not a general optimal traffic solver.

Shared pedestrian routing uses cached AStar routes, a 96-unit spatial neighbor grid refreshed at 0.15 seconds, local right-hand separation, progress sampling and bounded sidestep/replan recovery. Civilians and soldiers use the same helper. Distant pedestrians do not run local collision queries. Residents remain in their own province; nearby gunfire causes temporary flight, while merchants keep service positions.

The beaver body faces actual displacement, keeps its last orientation at rest and avoids tiny-motion jitter. Weapon aim remains independent, preserving twin-stick shooting. Existing six action frames are retained.

LOD budgets: near radius 1000, medium 1700; strategic soldier AI at 0.1/0.25 seconds, medium civilian updates at 0.25 seconds, strategic updates at 0.5 seconds. Far records continue without physical actors/cars. Maximum physical fleet presentations: 12. Every frame syncs only cached records of physical soldier presentations instead of reconstructing all provincial rosters. A strong street-state reference cycle was replaced by a weak reference. Physics/strategic authority, IDs, wounds and cargo persist across streaming and live command panels.

## Save compatibility

Format 4 writes to a temporary file, flushes and atomically renames. First overwrite of a v1/v2/v3 save retains a versioned backup; loading alone does not overwrite it. Unknown versions/malformed fleet payloads are rejected before replacing the live session. New fields include fleets, battle tickets, guard memory and pursuit fleet leases, alongside existing progress, cases, refugees and redundant physical evidence.

v3 in-flight armies/supplies adopt finite fleet assets without duplicating passenger rosters; excess troops remain existing stranded walkers. Old pursuit cars adopt one available matching infantry asset, otherwise retain their wounded passengers walking at the saved position. Oversized legacy custody escorts leave overflow soldiers in the current province roster; only the actual seats board. A legacy custody trip without a spare asset leaves its target/escort at the saved position. v1/v2 migration retains player upgrades/cash/case state; surviving old province/army/escort IDs are retired into the new provincial model without truncating them. All old saves receive backups on first overwrite. These paths are exercised with generated legacy payloads, not an exhaustive corpus of every historical user save.

## Verification and performance

The final complete check command exited 0: **21/21 suites passed**, with no script/error/failing-assertion diagnostics in those suite logs. Exact command output, source commit and per-log hashes are recorded in the evidence directory. The complete check script comprises 21 suites: art, input, actual weapon input, investigation, investigation edges, combat phase, broad run regression, reachability, streaming, tactics, pursuit, pursuit endurance, world generation, region metrics, hunt, normal-health Roadster playthrough, fleet edges, narrow-passage patrols, strategic state, physical strategy and physical capture playthrough.

New state checks cover 100 worlds, funded purchase, finite seating, deterministic mid-trip restore, wounds/IDs, supply loss/return, capture/access cancellation, allied delivery/tickets, partial multi-car loss, custody return/destruction, all battle budgets, deduplicated deaths/joins, physical casualty authority and 24 simulated strategic hours. Physical checks cover actual parking exit, disk save migration/backups, active leased pursuit reload, malformed fleet rejection, independent body/weapon aim, live guard controls, opposing cars passing, opposing pedestrians passing (including an 88-unit collision corridor), fort damage/repair and persistent-world death. Old cases retain investigation/trade/comics/Roadster and actual projectile damage checks.

Several fixtures isolate behavior with elevated HP, controlled/cleared defender rosters, suppressed unrelated alarms or authorized faction access. The capture bot uses two real defenders and a real 75-second hold. The pursuit endurance fixture is invulnerable to isolate ID lifecycle. These are automated mechanism checks, not evidence of human difficulty, phone touch usability or universal traffic freedom.

Graphical profiling uses an AMD Ryzen 7 5700U Linux host, Godot 4.7.2 Compatibility, Xvfb/llvmpipe (LLVM 23.1.4), 540×960, 120 simulated seconds, four moving viewpoints, scripted shooting/alarms and elevated HP. Software rendering shares CPU resources; frame time includes that renderer. No hardware GPU timing or phone thermal telemetry was available. A separately imported original v0.7.2 checkout ran a comparable scripted camera/alarm workload after implementation. Workloads differ in actual combat/vehicle population and guard rules, so timings are descriptive, not a controlled per-feature speedup claim.

The final completed rendered workload recorded 120.011 simulated seconds / 3422 frames: wall-frame median **35.983 ms**, p95 **48.616 ms**, physics-process p95 **9.159 ms**, process monitor p95 **62.460 ms**. Peaks: 15 enemy actors, 7 physical fleet vehicles, 2479 nodes, 803 draw calls, 11 2D collision pairs, 26 projectiles. End static-memory monitor: 64,655,726 bytes (61.66 MiB); state validation returned an empty error list. These figures do not meet a 16.67-ms software-rendered frame budget and do not establish phone FPS.

The original v0.7.2 comparison recorded 120.012 seconds / 3239 frames: median **37.905 ms**, p95 **51.395 ms**, physics p95 **8.748 ms**, 20 enemy actors, one operation vehicle, 2688 nodes, end static memory 66,646,975 bytes (63.56 MiB). Current vehicle population and combat rules differ. The measurements do not justify a universal performance improvement claim; current rendering remains a material cost on llvmpipe. GPU execution/VRAM/temperature on Poco X7 Pro are unmeasured.

Raw profile logs are retained as `profile.log` and `baseline-v072-profile.log`. The rendered sample used implementation c3afd24; subsequent investigation-only logistics and legacy-escort migration fixes are exercised by the final check suites and do not occur in this scripted workload.

## Known limits

- No connected Android device. Installation/controls/FPS/heating on Poco X7 Pro are unverified; the 60 FPS target is not a measured phone result.
- The APK is signed with the existing Godot debug/test certificate, not a production signing key.
- Far movement follows diplomatic road/street waypoints without full local collision simulation. Traffic recovery is local; arbitrary congestion layouts are not exhaustively verified.
- The two-minute rendered workload and 24-hour strategic simulation cover different timescales; neither establishes long-session phone memory/thermal behavior.
- The v0.7.2 baseline emitted shutdown resource-leak diagnostics. Its historical no-test report remains unchanged; its comparison profile was run only during this update. Current release evidence is recorded separately.

## Reproduce

```sh
GODOT_BIN=/path/to/godot CHECK_TIMEOUT=240 tools/check.sh
xvfb-run -a /path/to/godot --path . --max-fps 60 --script tests/war_profile.gd
xvfb-run -a /path/to/godot --path . --script tests/war_capture.gd
/path/to/godot --headless --path . --export-debug Android builds/beaver-mayhem-v0.8.0-arm64.apk
apksigner verify --print-certs builds/beaver-mayhem-v0.8.0-arm64.apk
aapt dump badging builds/beaver-mayhem-v0.8.0-arm64.apk
```

Payload inspection checks the imported six textures/new scripts, package/version/minimum SDK, ARM64-only native library, permissions, signing certificate equality with v0.7.2 and zip alignment. Published APK bytes are downloaded and compared with the local SHA-256. Build binaries, caches, source-art copies inside builds and signing keys are excluded from Git; GitHub Release owns the APK.
