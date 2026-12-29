# R28: strategic wars, fleet and economic work

The existing authority and order are retained: each 0.5-second strategic
slice has the same clock, faction iteration, garrison and convoy state,
reserve timers, RNG sequence and scheduled economic ticks. No quality
preset, rendering or combat balance changes, no profiler running in a
normal build, and no new workers or waits on the game thread.

## Changes

- `world_state.gd`: avoid running the active-operation scan on a defense
  ledger that is not yet eligible to expire; stop on the first relevant
  attack. No change to the original reserve-request order. A civic
  formation with no free deployment slots returns before allocating a
  zero-work roster.
- `fleet.gd`: idle strategic vehicles held by the same
  owner does not evaluate movement or boarding. An economic tick counts
  available role inventory in one pass rather than scanning the same
  world fleet for each role/province. Purchase eligibility, first role,
  parking slot, serial, faction balances and territorial order are
  unchanged. Destroyed vehicles remain excluded as before.
- `logistics.gd`: construct the four supply query groups in one territory
  pass, retain first capital on ties, reuse each owner's current permission
  within a single query only. Due tick readiness and background supply
  workers are unchanged.
- `outcasts.gd` and `logistics.gd`: on the fixed, bidirectional V7
  graph only, the infrequent camp-to-HQ assault search walks the much
  smaller region from the target. Reverse hop distances give the exact
  earliest shortest path when each forward junction takes the first
  neighbor stepping down in distance. This retains the frontier
  choice, start/finish translation, ordered path, normal forbidden
  origin exception, blocked destinations and no-path cases. No
  lookahead timing or altered RNG. Legacy worlds and other route
  policies use the ordinary search.
- Keep a bounded, transient exact route memo for successive frontier
  requests (success or failure). The coordinates and current allowed
  territory set must match the full request; a topology rebuild/restore
  clears the cache. Limit: 24 camps/2,048 waypoints per entry
  (up to 384 KiB waypoint bytes plus small request dictionaries).
  Cached arrays are copied on insertion/retrieval, not exposed to mutation.

## Evidence

Godot 4.7.2, Linux headless, packaged V7 entry: 50 strategic sectors,
63,497 road nodes, 41,552 resident records, 147 fleet assets, 16 camps.
Targeted interleaved before/after operation timings (milliseconds):

| Operation | Baseline P50 / P95 | Candidate P50 / P95 | Data |
| --- | ---: | ---: | --- |
| Frontier route, both valid/no path | 37.497 / 219.256 | 5.187 / 129.180 | 64 actual V7 requests across 4 real access states; 18 paths, 46 failures |
| Exact supply query keys/capital | 0.404 / 2.179 | 0.252 / 1.122 | 800 ordered comparisons |
| Fleet purchase tick | 0.546 / 0.610 | 0.384 / 0.695 | 64 repeats with replacement, blocked purchases and destroyed vehicles; P95 did not improve |

The frontier route baseline used the original R27 forward FIFO, not the
independently optimized R28 general solver. A controlled strategic
fixture ran 1,200 half-second slices with canonical connectivity
prepared outside the timed slice to avoid nondeterministic async
arrival. Five byte-serialized snapshots including RNG, faction cash,
rosters, all operations, battle tickets, fleet, ownership and roads
matched exactly; the fixture reached moving troops and active assaults.
The previous package had a worst strategic interval of 589.5 ms. A later
repeat with the general R28 route improvements and the old frontier
search marked the first raid at 222.0 in-game seconds: 321.1 ms; with
the narrower search, the same mutation/RNG was 87.7 ms. Uncontrolled
host scheduling between these runs and other areas of the tick remain
limits; this does not establish a general whole-frame improvement.

Economy phase P50 6.313 → 2.292 ms across 12 samples per fixture;
the whole strategy slice P50/P95/P99 1.270/4.859/11.053 →
1.413/8.972/15.808 ms on one contended pair. Worst was
589.521 → 87.708 ms, but >16.67 ms increased from 4 to 10.
Do **not** infer a qualified frame-rate improvement from that pair.
These are strategic CPU slices, not Android present times or GPU evidence.
Device FPS, VRAM and full game pacing still require actual hardware.

Tests:
- `tests/r28_world_war_exact.gd -- --district-identity-v7`: 1,076/1,076
  path, budgets, policy, canonical build order and cache coverage.
  Optional `--reference-search=/absolute/version-of-road_search.gd`;
  omitted uses the ordinary solver in the current revision.
- `tests/r28_frontier_route_ties.gd`: 4,096/4,096 deterministic tied,
  disconnected and permission-constrained undirected graph cases.
- `tests/r28_world_war_profile.gd -- --district-identity-v7`: fixed
  strategic fixture. One isolated ObjectDB shutdown
  warning also appears on baseline and is not included in timing.
- Existing `tests/civic_reinforcement_regression.gd -- --district-identity-v7 --seed=60`
  25/25: real dispatch, losses, donor floor, live vehicles and
  original IDs, interior follow-up and return.
- Existing `tests/far_strategy_aggregation.gd` 21/21: physical
  authority over abstract siege, transit/wounds/supply/save identity.
