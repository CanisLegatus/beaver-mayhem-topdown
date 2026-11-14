# v0.9 verification

`GODOT_BIN=/path/to/godot tools/check.sh` runs 24 suites, including living_world, living_physical and living_traffic. `CHECKS="living_world living_physical"` selects a focused rerun. The complete run passed; later focused checks cover the final migration, faction, save-directory and civilian fixes. Actual logs and scope limits are in [REPORT-v090](REPORT-v090.md) and evidence/v090.

For rendered profiling: `xvfb-run -a GODOT --path . --max-fps 60 --audio-driver Dummy --script tests/living_profile.gd`. The default workload lasts 120 simulated seconds. A short host-safe sample can use `-- --duration=12`; it is explicitly a short stress sample and must not be described as 120-second endurance or phone performance. `tests/living_capture.gd` records current menu, faction worlds, inventory, map and boss presentation.

The exported Linux binary was launched independently and its actual menu inspected. Its template does not expose external --script, so source CLI tests are not described as packed input replay. Android static/signature/payload checks pass; no phone is connected. Longer graphics profiling was interrupted by host shutdown; only the completed short result is reported. Historical reports below retain their original scope.

# v0.8.0 post-implementation verification

The user explicitly authorized and required testing after implementation for Wheels of War. This supersedes only the earlier no-test build restriction; historical v0.7.x reports below remain unchanged.

Run `GODOT_BIN=/path/to/godot tools/check.sh`. It imports/compiles and runs 21 suites, stops on failures/errors and retains separate logs under `builds/qa/`. `strategy.gd` extends `war_state.gd` for 100 generated worlds, roster/fleet invariants, real transport, wound/ID preservation, deterministic reload, resource purchases, capture, agreements/rewards and 24 simulated strategic hours. `war_edges.gd` checks multiple Cybertrucks, partial convoy loss, allied tickets, busy fleets, revoked access, custody return/destruction and all physical battle budgets. `strategy_physical.gd` extends `war_physical.gd` for actual parking exit, disk migration/backup, active fleet/pursuit leases, malformed fleet rejection, twin-stick body/aim, live guard panels, two-way car/pedestrian traffic, fort repair and world-preserving death.

Existing input, investigation, navigation, streaming, abilities, pursuit, 120-second pursuit lifecycle and hunt/comic/Roadster suites remain required. Province and finite-transport fixture assumptions replace obsolete per-chunk/free-car expectations. Physical strategic/custody fixtures use controlled rosters and elevated HP; the capture bot uses two actual defenders and a real 75-second hold. The pursuit endurance fixture is deliberately invulnerable to isolate identity lifecycle. These are automated scenarios, not a human difficulty or touchscreen usability assessment.

Graphical Linux workload: `xvfb-run -a GODOT --path . --max-fps 60 --script tests/war_profile.gd`. It renders 540×960 for 120 simulated seconds, visits four areas, fires continuously, starts defense alarms, uses elevated HP and reports frame/physics/process percentiles and entity/render budgets. `tests/war_capture.gd` captures actual fleet/command/map views. Xvfb/llvmpipe is software rendering. No phone was connected; Poco X7 Pro installation, touch ergonomics, FPS and heat remain unmeasured. Final evidence and precise limitations are in [REPORT-v080](REPORT-v080.md).

The following sections are historical release records.

# v0.7.2: no-test APK release

The user explicitly prohibited tests for v0.7.2. Only resource import/GDScript compilation and ARM64 Android debug export were performed. No CLI suite, playthrough, device check or performance benchmark was run. Export success is not a gameplay or phone-reliability claim. See [delivery report](REPORT-v072.md).

# v0.7 current user override

See [REPORT-v07.md](REPORT-v07.md) for the current 3x3-province/live-map implementation. This version was built without tests at the explicit user request. The v0.6 descriptions and test results below are historical and do not validate v0.7.

# v0.6 verification

Run `GODOT_BIN=/path/to/godot tools/check.sh` before export. Each CLI test has a configurable 300-second wall-clock timeout (`CHECK_TIMEOUT`). Logs are retained in `builds/qa`; verified release evidence is copied to `docs/evidence/v06`.

New checks: `strategy.gd` validates 100 full 256-territory seeds, advances each through 12,000 world seconds in 50-second steps, checks schema/invariants and seeded save continuation, and runs a separate 86,400-second (24-hour) simulation. `strategy_physical.gd` exercises actual faction projectiles, army unload/reload, physical defeat, pact behavior, fort collision/damage/repair, unique NPC delivery, convoy physics/interception, death, save v2, malformed-save rejection and v1 migration. Its scene placement/time/budgets are controlled fixtures and player HP is elevated; it is not a human playthrough or performance benchmark.

`strategy_playthrough.gd` traverses the full-size world using actual movement/fire controls, kills a finite two-defender fixture and holds the real flag for 75 seconds. Elevated HP isolates completion from human difficulty. `hunt_playthrough.gd` still physically visits witnesses/evidence/target. The normal-health original playthrough remains separate.

`run.gd` now asserts persistent-world respawn instead of the superseded reset-on-death behavior. `pursuit_endurance.gd` starts its wounded pursuer one row behind the moving player, ensuring the streaming lifecycle is exercised before sprint/transport catches up; its identity/wounds/zero-loot assertions remain intact.

Graphical captures: `xvfb-run -a GODOT --path . --script tests/capture_v06.gd`. Software rendering under Xvfb/llvmpipe is recorded explicitly. Physical Android device testing and 60 FPS on Poco X7 Pro remain unmeasured.

---

# v0.3 verification — 2026-11-12

`GODOT_BIN=/path/to/godot tools/check.sh` performs headless editor import and nine CLI suites, failing on script errors, Godot errors, failed assertions or nonzero exit. It preserves individual logs in `builds/qa/`. Graphical capture and stress are separate because a headless run cannot validate rendered output.

## Coverage

- Input regression: eight touch/mouse/UI/cancellation/focus checks, retained from v0.2.
- Compact rocket/phase checks: lethal melee, launch arc and finite life.
- Integrated game: 51 assertions including actual touch movement, real door/roof collision, transactions/upgraded shots, projectile collision, LOS memory, bounded revisits, unique Trump, comic, boarding/takeoff, death/reset and restart cleanup. The footprint and damage expectations were updated for v0.3 rather than retaining obsolete rectangular-house assumptions.
- Quest reachability: 40 keeper/Trump paths across 20 additional seeds.
- Streaming: 96 forced fixture traversals/revisits with actor/chunk/object/memory observations. Fixture traversal suppresses old actors' attacks; separate live combat and performance tests cover attacks.
- Tactical combat: 40 checks. Real swept reflection into the player, cooldown vulnerability, distinct flank positions, actual side-dash and warned charge/recovery, physical impulse transfer and collision cooldown, three separate blueprint trajectories, blocked-wall repositioning without firing, turret ownership/attacks, travelling support shield and one-hit consumption, electric damage/slow expiry, finite fire, owner cleanup, area shield interception/expiry, three orbital warning patterns and real delayed damage/fire, two routed cars with eight engineers, non-overlapping staggered approaches, departure, actual lethal moving-car collision and global hazard cap.
- World data: 100 deterministic seed fixtures, all four biomes, all five forms, seven building uses, eight tree silhouettes, over one million generated props and rare mansions across the sample. Terrain continuity samples and separate visual boundary captures.
- Actual interiors: 25 seeds × four representative region locations, 118 door approaches, 163 residents and 2284 navigable room samples, all connected in the completed run. Furniture/divider chokes found by this check are repaired in physical geometry and navigation together.
- Regional scale: 20 seeds using the exact prior v0.2 noise rule versus v0.3. 1051 versus 81 connected interior regions, mean area ratio 12.98, characteristic linear ratio 3.60. This measures connected-region size, not a larger overall world.
- Input-driven quest bot: real movement, aiming, collision, evasion, optional paid healing/upgrades, explicit interactions, comic and actual takeoff. No teleports, extra health or forced victory. Its predictive controller is much more precise than a human thumb; success is an integration result, not a human difficulty rating.

`tests/tactical.gd` removes local static geometry only in the isolated combat fixture, then creates actual collision obstacles when testing blocked firing. It raises HP only for orbital/convoy lifecycle observations, resetting it before the lethal vehicle assertion. `tests/performance.gd` and staged visual captures explicitly raise HP to keep a load/scene alive. Those are not survival claims.

## Graphical and export checks

`tests/capture_v03.gd` captures the real Godot viewport: menu, forest, field, town, exterior/interior mansion, inhabited tavern/trade, lumberjack group, engineer drones/turrets, orbital warnings/shield/impact/fire, actual arriving cars and deployed engineers, log impact, comic, Roadster and victory. Boundary captures use zoom 0.78/0.82/0.90. Images are in `docs/evidence/v03/`; `tests/capture.gd` remains the historical v0.2 fixture.

The Linux stress fixture starts 64 actual enemies (mixed roles including four commanders), then runs normal AI/projectiles, deployables, effects, rain and shadows. Timing is desktop-only and is recorded from the final run, not inferred for Android. Merged static walls and cached tactical recomputation addressed the initial 46 FPS result.

Android APK checks include signature, package/version, ARM64-only native ABI, permission list, payload exclusions and SHA-256. The Linux archive includes the matching engine export template, embedded game data, game and Godot/third-party notices and launch instructions. Both exported binaries receive startup checks; graphical source captures inspect the running game.

## Limits

No phone or emulator is connected. Installation/update on physical Android, physical twin-stick feel, audio routing, suspend/resume on device, thermal/battery effects and sustained 60 FPS on POCO X7 Pro remain unverified. Generated-world samples are broad but finite, not a proof over all seeds. Human combat difficulty and extended listening/play sessions remain to be tested. Existing v0.2 measurements remain preserved in `docs/evidence/v02/` and the prior release report.


## v0.3.1 revalidation

`tools/check.sh` now includes `art_assets` ahead of the previous nine suites. The completed run has 59/59 generated images, all 28 generated world-prop kinds loadable, original actor action frames present, integrated 51/51, tactical 40/40, quest reachability 40/40 and 96 streaming traversals. The 100-seed diversity and 25-seed actual-interior checks still pass (118 doors, 163 residents, 2284 connected room samples). Final normal-input quest bot: seed 1, attempt 1, 68.767 simulated seconds, HP 59, 53 kills, ten explored areas.

The independent provenance audit reports 30 procedural replacements, 29 additional images and 51 byte-identical retained original images. Actual graphical captures for this patch are kept separately in `evidence/art-refresh/scenes/`; historical v0.3 captures remain intact. `tests/capture_v03.gd -- --capture-dir=res://docs/evidence/art-refresh/scenes` selects the new output directory.

Performance is measured separately after CLI/capture jobs exit. All phone/device limitations above still apply; `adb devices` lists no device.


## v0.4 pursuit verification

`tools/check.sh` now runs headless editor import and twelve suites, adding `tests/pursuit.gd`. Its 50 assertions cover sprint closure/return to combat, suppressed sprint firing and close-combat recovery, shared sightings/damage/swept near-misses, hidden-player alarm privacy, staggered ranged windups, persistent HP/identity/ability and attack clocks, no unload rewards or resurrection, complete wall detours and physical reacquisition, a 60-unit corridor, dynamic turret clearance, formation patrols, actual Cybertruck boarding/travel/disembarkation with reserved seats and a finite per-group ride budget, actual chunk-unload pursuit movement and unchanged population epochs, four civilian identities/routines, asset loading, deferred-restart isolation and player ordinary-hit grace with lethal bypass.

`tests/capture_v04.gd` adds real graphical pursuit and civilian scenes. Its extra HP keeps staged actors alive; it is not a survival test. Captures and current provenance audit live under `docs/evidence/v04/`, preserving prior evidence. The recorded player trail is an explicit bounded tracking abstraction after lost sight. Offscreen travel uses a coarse road graph without physical combat; loaded actors use physical collision and fine shared navigation.

Final CLI, quest-bot, timing and export results are recorded in `REPORT.md`; failed development bot attempts are not successful checks. No Android device is connected, so phone performance and ergonomics remain unmeasured.


The v0.4 endurance suite is included in `tools/check.sh`; it can also run independently:

```sh
godot --headless --path . --fixed-fps 60 --script tests/pursuit_endurance.gd
```

This runs 120 simulated seconds of continuous real movement input around a multi-chunk road loop with live AI, attacks and vehicles. The player has explicit fixture HP and does not fire. It checks persistent wounded identity/HP, no duplicate active/car references, no rewards, active caps and actual traversal; this is lifecycle coverage, not ordinary-health survival or a timing benchmark. Completed result: 23,119 world units, 22 visited chunks, virtualization observed, 64 maximum enemies and two cars, all invariants passed.


The quest controller uses real movement, aiming, purchases and interactions. It now considers electric drones/turrets, physical movement clearance, fatal vehicle trajectories for both transport systems, and nearby merchants. The script allows thirteen finite seed attempts with an overall 120,000-frame ceiling; it does not require every seed to win. `tools/check.sh` supplies `-- --seed=42` for deterministic initial menu-world allocation for the first actual run; the controller reuses that world instead of immediately starting a redundant second one. Successful and failed attempts remain visible in its log. This is a route/integration check, not a human difficulty assessment.


The v0.4 graphical benchmark measures callback-to-callback wall time with `Time.get_ticks_usec()` rather than treating engine-smoothed process delta as a literal frame interval. Its wall median/p95, engine FPS and process/physics monitors are reported separately. Run it after other Godot jobs exit; fixed-FPS CLI fixtures are not performance measurements.

## Squad awareness and player projectile boundary correction (2026-11-12)

The user's corrected scope replaces the v0.4 cross-squad sighting broadcast with squad-only awareness. Members of the same squad share contact immediately, including distant/virtual members; other squads need their own perception, damage or nearby projectile. The existing bounded trail mechanic remains available to confirmed pursuers.

Friendly projectile movement is clipped to the actual viewport using the canvas transform, preserving collision checks up to the edge and deleting the projectile in that physics step. Already offscreen friendly shots are removed before collision/awareness processing. The boundary refers to the projectile center, with no offscreen lifetime allowance.

Validation: `tools/check.sh` completed successfully (headless editor import and all thirteen CLI suites); pursuit 54/54 and tactical 40/40. The input-driven quest bot won on seed 1 on its fourth attempt in 80.817 simulated seconds (HP 59, 48 kills, 12 explored chunks). The 120-second endurance check traversed 22 chunks with at most 64 enemies and two vehicles, and all lifecycle invariants passed. New pursuit assertions cover isolation of a neighboring squad and its contact/trail state, immediate same-squad contact beyond the old broadcast radius, damage isolation, camera-edge deletion, no hits/alarms farther along the clipped-away trajectory, and deletion of already offscreen shots. The tactical fixture now resets camera smoothing after teleporting the player so its projectile tests begin inside the view. QA logs are in `builds/qa/`. No graphical or physical-device playtest or Android export was performed for this correction; no phone performance claim is made.


## v0.5 checks

Run `tools/check.sh` before Android export. It imports headlessly and executes the prior suite plus `weapon_input`, `investigation`, `investigation_edges` and `hunt_playthrough`.

- Weapon fixture routes viewport events through GUI propagation, checks real log damage, modal round trips and two-finger movement/fire. Direct calls to `launch` are not its only evidence.
- Investigation fixture covers 100 seeds, district determinism, road connectivity, references and target-document redundancy after all witnesses die; then checks actual delayed support and save/load.
- Critical cases cover ambush escape, all-witness death, every configured enemy count, unknown save version and discovery without a mandatory quest chain.
- Hunt fixture physically traverses the world by movement input, interviews two witnesses, escapes toward a real paper and reaches the pre-existing target. It uses high player HP and does not establish normal-health difficulty.
- `tests/capture_v05.gd` records actual atlas, witness home, dialogue, lead, journal, evidence and document screens. `tests/performance.gd` measures graphical stress separately from fixed-FPS tests.

Android APK export/integrity/signature/ABI validation is separate from physical-device testing. `adb devices` currently reports no devices; installation, real touch ergonomics, suspend/audio and Poco X7 Pro FPS/thermal behavior remain unmeasured.
