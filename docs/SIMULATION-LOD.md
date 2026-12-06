# World simulation: province state and local actors

The world model remains authoritative for ownership, garrisons, soldier and civilian identities, health, losses, supplies, access, and fleet assets. The camera and loaded world decide where actors need physical positions; the presence of a record is not a request to simulate a walk.

## Far world

- Ordinary residents and patrols do not need per-person background walking. Update province state, service and investigation events, and casualties without inventing steps between meaningful events.
- Offscreen assaults use the strength of the two rosters, technology, supply and fortifications. Physical combat has exclusive authority while the player can intervene. Casualties from a resolved battle remain real losses.
- Offscreen fleet movements are scheduled trips. Travel time comes from the approved road route; a distant vehicle does not need a moving collision body or a per-waypoint tick. Access changes and arrivals remain gameplay events.
- Materialize around the player on usable, natural slots: vendors at the active service, other residents near home/work or on streets, troops on patrol points and at posts. Do not generate a second identity, heal it by unloading, or reveal an abrupt spawn in the view. Inventory, evidence, unique characters and occupied fleet assets must not vanish during transitions.

## Local world

- Keep movement, collisions, threat reactions, shelter choice, shot visibility and combat timing intact.
- Share unobstructed route segments and cache grid results where their navigation dependencies still match. Update only the affected geometry where possible; use exact local clearance as the final check.
- Use small spatial buckets before inspecting static geometry, and query nearby combat targets rather than scanning distant vehicles for every fighter.
- Civilian destination schedules change with their activity phase, assigned home/work and local access. Movement and fear still update while following those schedules.

## Validation

Compare a fixed seed and input route before and after, separately for traversal, combat and an open map. Capture frame-time median, p95 and p99 as well as work counters. Desktop/headless numbers are not a claim about sustained Android FPS, thermal throttling or input lag. Repeat on the same handset and graphics settings. Verify entering and leaving the active zone, merchant availability, old saves, reinforcement boarding/arrival, and interception during transitions before shipping.

## Initial desktop comparison

Godot 4.7.2, OpenGL Compatibility on Linux (Mesa llvmpipe), 960×540, seed 42, same scripted profile on 0.10.5 (`ae0fc72`) and the optimization checkout:

| Scenario | Median before → after | p95 before → after | p99 before → after |
|---|---:|---:|---:|
| Traverse across streamed chunks | 26.27 → 24.54 ms | 35.92 → 31.75 ms | 45.95 → 36.68 ms |
| Dense combat | 41.68 → 30.25 ms | 61.41 → 37.98 ms | 89.08 → 45.76 ms |
| Open world map | 23.86 → 17.62 ms | 38.91 → 25.04 ms | 48.94 → 36.82 ms |

Reproduce with `godot --path . --rendering-method gl_compatibility --audio-driver Dummy --max-fps 0 --script tests/release_profile.gd -- --subsystems` in the same display environment. The recorded pair is a short fixture, not a statistically controlled device benchmark. The worker counters in that pair show 766 → 0 abstract civilian route jobs and 446 → 295 local route jobs; physical actors still use local navigation. Benchmarks and behavioral tests are separate. No phone run or Android release was performed here.

## Behavioral checks

- Focused Godot checks cover 58,920 exact obstacle comparisons, affected-only raster invalidation, shared path results, civilian schedule parity, local residency, and 21 distant military/logistics assertions.
- Existing physical scenarios cover seller access, pedestrian/vehicle yielding, garrison and convoy identities, migrations, save/restore, and a scripted real-input capture. A 120-second pursuit endurance scenario completed with a virtual wounded identity, no unload rewards and clean invariants.
- The standalone legacy `pursuit` suite has the same four failures as the untouched 0.10.5 baseline. Its outdated expectation that far pursuit records keep walking was replaced with a no-movement check (passing). The legacy `betrayal_arrival` fixture still inspects the deprecated pursuit car instead of the active strategic fleet; it fails identically before and after. Other investigation and reinforcement fixtures pass. Do not treat this as a wholly green historical test suite.

## Follow-up: combat candidates and frame scheduling

- Friendly projectiles still use the same segment, strict near-miss radius and both visibility rays. Small fights keep a simple scan; when enough combatants and simultaneous projectile sweeps make a live spatial index worthwhile, use only buckets covering the inflated segment, then apply the original exact test in combatant order. Position changes are reflected in the same physics tick. No change to damage, collision, AI reactions, or the physics step rate.
- Background strategic queues (routes, reserves, supply preparation, patrols and residents) share a soft main-thread budget and rotate when a queue cannot run in that frame. A unit already in progress may finish. The actual combat, capture, strategic clock and immediate reactions do not wait behind this budget.
- Copy physical soldier state for strategic consumers and handoffs, not every idle frame. Damage/death remain immediate, the map reads live positions, and saves still take the full actor snapshot.
- Static signposts and an idle effects canvas no longer rebuild draw commands every frame. Evidence is refreshed on collection/relocation/restore; the inspection prompt changes only at its range boundary. The aim marker retains its look and moves independently of effects.

For a reproducible simulation fixture, run `godot --headless --path . --fixed-fps 60 --script tests/release_profile.gd -- --subsystems --mobile-visuals --engineers-15` on both revisions. This measures CPU/simulation in a fixed-seed encounter with 15 engineers added to the existing world population; it does not render the scene and does not measure phone FPS. The focused gameplay regressions are `near_miss_index`, `runtime_loop`, and `investigation_redraw`.

One isolated near-miss run (Godot 4.7.2, headless Linux) included actor position writes and their index maintenance. For 1,920 sweeps: 99 scattered combatants cost 95.33 → 19.00 ms total; 15 local legacy engineers 31.52 → 28.55 ms; 15 strategic engineers 22.93 → 7.39 ms. This is the near-miss path only, not the cost of the encounter or a claim about a phone. An isolated first shot does not construct the index.

## Civilian alarm cohorts

Nearby outdoors residents on the same side of an obstacle can share a shelter search and a completed local escape corridor. Each resident keeps a separate waypoint cursor, a checked connector to the corridor, traffic avoidance, and a distinct final point when there is room. Geometry revisions invalidate the shared route. Indoors, across barriers, or if no connector is safe, use individual routing. The alarm radius, expiry and usual schedules are unchanged. The Godot regression fires a real shot and verifies five immediate reactions, one shared search (instead of five), and five separate endpoints.
