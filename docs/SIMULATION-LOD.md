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
