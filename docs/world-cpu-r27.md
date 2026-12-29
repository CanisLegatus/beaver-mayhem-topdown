# R27 · open-world navigation and civilian presentation (CPU)

Godot 4.7.2, Linux headless, current production V7 layout, no device GPU or
Android-present timings. This is not a claim that overall FPS increased.

* Rebuild an axis-aligned obstacle footprint in AStarGrid2D with one clipped
  native rectangle fill instead of checking each cell inside the footprint
  in GDScript. Same center-based, half-open occupancy and clearance.
* Keep the last ordered eligible civilian roster when the people dictionary,
  count, ordered local zones, per-zone guest IDs and in-scope displaced IDs
  are unchanged. Invalidate on any change; return an independent copy. No
  changes to AI, radii, update periods, place-of-residence, spawn cap, save
  format, geometry, sounds or display settings.

## Measured operations

All timings below are **operation time**, not frame time. At native edition
entry, 41,552 total residents, one local province with 4,335 candidates. 200
interleaved before/after resident queries: P50/P95/P99/max 1.586/3.443/4.442/
5.495 ms → 0.008/0.022/0.196/0.384 ms. This work used to consume or exceed
the entire 1.2 ms civilian presentation budget before trying to spawn a body.

V7 entry, 6 local chunks, 106 obstacle footprints, 64 interleaved full builds
per variant: P50/P95/max 1.227/2.864/4.272 → 0.694/1.859/2.710 ms; identical
bitmap hash 1765893823. Generated region fixture (seed 42, 9 chunks, 334
footprints, 40 builds each): P50/P95/max 3.880/5.992/8.009 →
1.076/1.139/1.203 ms; identical bitmap hash 2031154839. Rebuild runs on the
world path planner and its background path lanes; it is not every frame.

## Reproduction

Run `godot --headless --path . -s tests/world_r27_nav_footprint.gd` for direct
cell parity, `tests/local_nav_reuse.gd` for incremental/cached/worker route
equivalence, and `tests/world_r27_resident_candidates.gd` for ordered ID parity
and arbitrary caller mutation, including displacement, guests and source reseat.
To repeat the packaged-layout interleaved A/B, save the previous revision's
`scripts/world/local_grid.gd` outside the project, then run:

    godot --headless --path . -s tests/world_r27_v7_nav_bench.gd -- --district-identity-v7 --reference=/absolute/local_grid_before.gd

The optional V7 wall-frame route is `tests/world_r27_v7_frame_route.gd` with
`-- --district-identity-v7` (without --fixed-fps). It uses the retained native
display settings and public movement controls. Android frame pacing and VRAM
require a phone trace.

## Regression status
368,640 exact grid checks, 15 local navigation/cache integration checks, 400
ordered roster membership and result ownership checks and four far-resident
locality/materialization assertions passed. The wider async_routes suite
passed 17/18 on both the pre-patch and changed code. The same final assertion
expects the supply connectivity cache to be empty after a stock tick; the
existing logistics implementation explicitly retains it, and baseline
state.validate() actually returned no invariant errors. This work does not
change supply behavior or suppress that failure.

## Whole V7 movement route (headless)

The same 1,200-frame public-control script on each version, starting at
(30800,205240). Input changes direction every 90 physics ticks (not fixed FPS).
The two runs ended about 81 world units apart because real simulation time,
async work and NPC spawns differ. These observations are not an attribution
of all tail cost or an Android FPS guarantee.

| Wall frame time (ms) | Prior | Candidate |
|---|---:|---:|
| P50 | 6.874 | 6.921 |
| P95 | 12.885 | 12.912 |
| P99 | 29.069 | 22.179 |
| P99.9 | 369.311 | 92.842 |
| Max | 372.813 | 191.294 |
| >16.67 / 33.33 / 50 ms | 29 / 11 / 9 | 26 / 6 / 4 |

Engine static allocation at route end: 784.56 → 784.67 MiB (not peak RSS
or device VRAM). There are still serious headless worst frames; median/P95
were essentially unchanged. One CPU-only host run cannot establish the
distribution of rare events on a phone.
