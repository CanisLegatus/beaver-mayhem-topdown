# R28 world routes — exact-answer performance

Base: `3e5e2677333cb00770680fd656ffe4f5abcc3202` (R27 preview). The
three original runtime scripts were byte-compared with that commit.

- Strategic road searches use typed FIFO and predecessor tables with the
  same order, predicates, neighbors, and tie-breaking. The road index
  already excludes disconnected nodes. If a distinct destination's actual
  graph node is forbidden by the request's travel policy, the FIFO could
  never enqueue it; skip that unreachable search only. The origin remains
  seeded, and a requested unrestricted fallback still works.
- Local route destination picks skip empty inner rings; blocked-source
  searches skip a discarded first lookup while preserving clearance rays,
  exhaustive candidate range and tie order. No routing cadence or budget
  change; the worker-lane API is unchanged.
- The coarser vehicle detour fills exactly the same inclusive integer
  rectangle in native code instead of marking one point at a time.
  Each vehicle also reuses its own two main-thread collision queries; the
  background route finder does not access the live physics space.

## Actual packaged V7, Linux headless Godot 4.7.2

In-process alternating order (AB then BA) on the real campaign layout
`world30-s60-g12-district-identity-v7`, 63,497 road nodes. Elapsed
times are durations of individual calls, not CPU utilization or
presented-frame times.

| Operation | N each | P50 before → after | P95 before → after |
|---|---:|---:|---:|
| Regional route mix | 24 | 79.35 → 61.58 ms | 84.21 → 63.62 ms |
| Unrestricted crossmap, 1,719 points | 12 | 106.20 → 80.46 ms | 169.80 → 183.37 ms |
| Forbidden finish, 3 origin/target pairs | 36 | 48.55 → 0.263 ms | 179.60 → 0.502 ms |
| Restricted allowed route, 394 points | 12 | 14.06 → 11.15 ms | 28.62 → 22.47 ms |
| Vehicle detour build & solve | 80 | 291 → 117 µs | 551 → 373 µs |
| Blocked pedestrian destination snap | 110 | 4 → 3 µs | 16 → 9 µs |
| Blocked pedestrian source with body checks | 110 | 175 → 162 µs | 430 → 428 µs |

The original run had host contention (e.g. one discarded-route sample
885.74 ms), and one crossmap tail is worse; the small sample sets do not
establish P99.9 or a general end-to-end frame-time win. A genuinely
allowed cross-map query can still be expensive; most long route batches
run on existing worker lanes. No physical Android performance, GPU or
memory measurements.

Exact compatibility checks: public V7 boot and route inputs, all paths
and FIFO insertion order byte-equivalent at the Variant-array level,
supply connectivity and fallback equal, 80 vehicle searches (68
reachable), 110 blocked-cell resolutions. Initial focused run 291/291.
`local_nav_reuse` 15/15, `war_navigation` two opposing physical
patrol bodies pass the 88-unit passage, `civic_law_world` 29/29.

Reproduce with the three reference source files from the base revision
copied outside the project:

```
godot --headless --path . -s tests/r28_world_route_cost.gd -- --district-identity-v7 \
  --reference-road=/tmp/road_search_before.gd \
  --reference-planner=/tmp/route_planner_before.gd \
  --reference-vehicle=/tmp/vehicle_nav_before.gd
```

All measurement code is opt-in in the test script; no release profiler is
enabled.

Supplemental direct physics fixture: 800 live 2D collision decisions with a
vehicle collider and 11 physical obstacles, 328 blocked casts, identical
true/false results and exact list/order of remembered rectangles (802/802).
Reuse of the query parameters saves a small allocation cost per call:
final shape cast P50/P95 6/11 → 5/10 µs, orientation P50/P95
5/6 → 4/5 µs. Orientation maximum was worse (54 → 96 µs); small
headless microbench fluctuations do not establish device frame pacing.

For just this focused 2D collision parity test, pass
`-- --collision-only --reference-vehicle=/tmp/vehicle_nav_before.gd`
to the same script. It does not initialize the campaign in that mode.
