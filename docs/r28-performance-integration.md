# R28: deeper guard and global logic performance

Base R27 preview 3e5e2677333cb00770680fd656ffe4f5abcc3202. Six Sol 6.2
Medium work lanes, focused on new measured costs. No new gameplay,
native-resolution reduction, FPS cap, visual/audio degradation, NPC population
reduction, or default production tracing. Separate user-requested progressive
vehicle camera widening is documented in r28-vehicle-camera.md.

## Global simulation, NPCs and routes

- The road graph's impossible forbidden-destination traversal: 63,497 nodes
  in real V7, P95 179.60 → 0.502 ms, unchanged fallback policy and FIFO answers.
  Allowed regional P50 79.35 → 61.58 ms; unrestricted crossmap P50
  106.20 → 80.46 ms but its P95 worsened on the contended host. Valid
  routes can still be expensive; remaining tail work is not hidden.
- Vehicle detour solve P50 291 → 117 µs, repeated collision-query objects
  reused without changing shape results. 291/291 real V7 route checks,
  802/802 direct physical query fixture, 15/15 cached/worker route checks,
  civic law 29/29 and actual narrow-passage movement pass.
- NPC reachable-point fallback P50 796 → 86 µs, P95 926 → 120 µs.
  420 placement queries, all positions exactly equal; 261 spawn decisions
  unchanged. 1,152 synthetic raster/tie/blocked comparisons, occupancy
  21/21, far resident locality 4/4, local crowd 23/23.
- Strategic state/war/economy: see individual R28 lane evidence; do not
  conflate abstract tick duration with presented frame time.

## Guard booth

- Phone stable-state CPU ABBA P50 41–43 → 12–13 µs, P95 75–125 →
  16–24 µs. Mutating inputs mixed. Courier 18-bone pose calculation
  P50 33–35 → 20–21 µs; complete pose and phone output signatures equal.
  Context HUD P50 53–54 → 30–42 µs for desk/free look; yard 44–48 →
  26–38 µs. Exact visibility/input/text parity. Public order 36/36,
  complaint 37/37, HUD 71/71, rear door/free look 13/13, ledger 161/161,
  warm lifecycle 256/256, shared PEST rig 23/23.
- Environment CPU: second exact six-actor route-shape reuse comparison
  P50 6.068 → 4.119 µs, P95 10.443 → 6.965 µs. District-view reject
  P50 8.225 → 5.230 µs, P95 35.123 → 19.590 µs. Three repeated solar
  queries P50 6.629 → 3.830 µs, P95 24.570 → 4.955 µs. Comparison
  10,600/10,600; public weather 529/529, sky portals 2000/2000,
  scientific-sky 9/9, R26 atlas transition retained, no shader
  candidate merged without rendered parity.
- Guard active NPC lane: see individual R28 evidence. Real state tests
  include full mass infestation, service-team retreat, dog interaction,
  save/resume and many portal/pose samples without changing gameplay.

## Limits

These are Linux host Godot 4.7.2 operation durations and headless scene
wall-time observations, not physical Android GPU/present measurements.
A previously failing optional broad yard-stage fixture (47/51) was
reproduced on its original files; it was not hidden or fixed here.
GPU/VRAM, memory pressure on Redmi A5, and actual Poco frame pacing
remain to be measured with the released APK on devices. No release started.

## Strategic raid / guard active-cast evidence

- Exact alternate search and bounded memo for V7 frontier raids: median
  37.5 → 5.2 ms across 64 requests (18 found, 46 unreachable), P95
  219.3 → 129.2 ms. First raid tick at game time 222s 321 → 88 ms
  in one contended pair already using the common R28 BFS; five serialized
  strategy/RNG snapshots match. Full tick P95/P99 mixed/worse, no
  universal frame-time win. Supply policy P50 .404 → .252 ms; fleet
  P50 .546 → .384 ms, fleet P95 .610 → .695 ms. Exact V7 1,076/1,076,
  route ties 4,096/4,096, live reinforcement 25/25, far strategy 21/21.
- Guard active cast: 5,400 identical fixed steps per variant,
  1,350 checksummed snapshots of actor positions/rigs/effects/light
  with identical SHA-256. Active 25-raccoon callback P50/P95/P99
  .706/2.141/4.718 → .825/2.780/4.183 ms after reverting a slower
  path-segment cache; P99.9 79.101 → 9.839 ms. Service
  .382/.986/2.627 → .492/2.131/3.492 ms, retreat
  .214/.769/1.122 → .190/1.108/2.267 ms (mixed/worse).
  Redundant lamp-visibility events on service 884 → 202, retreat
  64 → 16, exact resulting light states. Exact route samples 228,160/228,160;
  infestation logic 22,627/22,627; motion 418/418, panic 13/13,
  mass runtime 15/15, service team 23/23, retreat 16/16.
- Atmosphere prototype (surfaceless llvmpipe) had 16/16 identical RGBA8
  captures but mixed timing; NOT integrated. Existing scientific cloud
  shader/transitions preserved; warm lifecycle 154/154.

## Final integration: real public PEST/storm entry

Godot 4.7.2 headless, `tests/guard_frame_pacing_r25.gd -- --events-only
--frames=1200` (no fixed FPS). All runs exit 0, same seeded 25 animals,
real service timeline, full rain, and player position.

| Run (1,200 frames each) | P50/P95/P99/P99.9/max wall ms | >16.67/33.33/50 ms |
| --- | --- | --- |
| Early R27 reference, before agent contention | 6.876/9.683/18.777/141.008/174.906 | 14/2/2 |
| Final integrated R28, contended host | 7.017/16.712/36.705/253.752/298.296 | 61/15/7 |
| Later R28 rest + three original active-cast files (A) | 6.852/10.710/14.483/22.159/34.537 | 5/1/0 |
| Later full R28 (B), same sequential run | 6.888/9.802/14.308/25.099/56.964 | 7/1/1 |

The last A/B isolates the active-cast changes only, with the other R28
changes present on both sides. The service timeline has seven actual shots
per run and similar elapsed in-scenario time (22.66 → 22.62 s).
Raccoon callback P50/P95/P99 1.559/3.813/6.285 →
1.497/3.642/5.601 ms. Whole wall P95/P99 modestly lower but rare tail
worse. Static allocator 716,529,081 → 718,596,809 bytes;
observed RSS 811,140 → 813,260 KiB. No net overall frame-pacing improvement
is established by the noisy R27-versus-R28 runs; device verification is
required. Do not equate exact state parity, removed redundant visibility
notifications, or isolated microbenchmarks with universally faster frames.
