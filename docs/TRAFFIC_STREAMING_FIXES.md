# Priority traffic and smooth background work (source-only)

User authorized implementation and focused checks, explicitly prohibiting builds while parallel UI work continues. No APK/native export, release, version bump or publication was performed. UI assets, HUD code and UI tests were left to that separate work. Changes are available in the shared working tree; nothing was staged or committed by this task.

## Transport

- Fleet vehicles collide with static world geometry only. People, deployed turrets/drones and other fleet vehicles cannot stop their movement. Existing lane offsets remain; physical car/car blocking and pedestrian braking loops are removed.
- A shared swept contact query destroys small deployed blockers and pushes actors/civilians sideways with bounded displacement and impulse. Static clearance prevents displacement through walls. Direct 9,999-damage vehicle hits were removed from pursuit and legacy field-car contacts.
- Vehicles retain persistent fleet IDs, HP, routes and passenger references. Impulses do not move fleet vehicles; combat damage still does.
- Static detours use a local grid plus full oriented swept-body clearance. Unexpected static colliders encountered by a sweep are incorporated into subsequent route planning. Rotation is checked against static geometry. No teleporting or unconditional passage through buildings/water is used. Impossible static destinations can still require a corrected world route; this is not an all-maps reachability guarantee.
- Leased pursuit cars use the same priority/contact/detour behavior and retain the fleet heading on setup.

## Background work

- Ordinary walking queues chunk construction. Buildings, props and interior navigation repair are processed in small steps. Only completed geometry enters the loaded 3x3 set; ordinary streamed civilian presentation is then created one person per frame. Startup/save-load/explicit forced streaming remains synchronous.
- Chunk construction and navigation rebuilding share a cooperative 2,000 µs slice. The previous completed path grid remains usable until a new one is complete. Stale work is restarted on a newer topology revision; out-of-window staged chunks are freed.
- Soldier/structure/vehicle/civilian maintenance uses four separate 0.1-second phases. New soldier/civilian presentations have a four-instance cap and 1,200 µs soft budget, with at least one instance allowed to make progress.
- Physical path requests are capped at six per process frame. Distant route planning is queued, limited to four plans per frame within a 1,000 µs slice, and skipped if the record becomes physical, boarded or dead. Strategic world time and casualty authority are unchanged. Pure-model/manual fixtures still support synchronous planning.
- Soldier decision cadence changes smoothly from 0.1 to 0.25 seconds between 1,000 and 1,700 units. Initial AI clocks are staggered; reserve decisions no longer run every physics frame. The existing soldier unload hysteresis, canonical records and combat-phase timers remain.
- Civilian free-position selection now orders reachable candidates by distance before checking geometry. Previously it checked every candidate against the world before comparing distances, causing a measured publication spike during this implementation.

These budgets are cooperative: an indivisible engine/node operation may overrun a slice. They are not hard real-time deadlines. Global strategic/economic work, rendering and parallel UI work can still contribute frame spikes.

## Focused checks

All final selected checks pass without script errors:

| Check | Assertions/scenarios |
| --- | ---: |
| `tests/traffic_priority.gd` | 8 |
| `tests/stream_budget.gd` | 10 |
| `tests/living_traffic.gd` | 4 |
| `tests/v091_regressions.gd` | 31 |

53 checks total. Priority tests cover stationary people, turret destruction, deliberately overlapping opposing truck lanes, fleet damage, full-body nonpenetration of a static obstacle, actual detour arrival, and a leased pursuit car pushing the player without instant death. Streaming checks cover natural walking across chunk boundaries, complete-only publication, civilian identity uniqueness, navigation convergence, path budgets, phase scheduling, cancellation and stale navigation revisions. Existing checks cover safe yielding, persistent soldier identity/wounds, charge/dodge timing, live-map physics, real boarding/unloading and save roundtrip.

The final short seed-42 headless walking fixture on this desktop recorded 215 construction steps, maximum stream slice **2.570 ms**, maximum chunk publication **0.645 ms**, and maximum navigation slice **2.022 ms**. End-to-end observed frame intervals: median **6.395 ms**, p95 **9.779 ms**, maximum **18.543 ms**. These wall-clock numbers include the current desktop/shared-workspace load, exclude graphical rendering, and are not phone FPS or thermal measurements. During the implementation the same fixture exposed a roughly 26.5 ms publication spike before the civilian-placement optimization; this is not a controlled comparison against a released APK.

Logs: `docs/evidence/traffic-streaming/`. No full suite, long benchmark, physical Android check, APK build or publication was run for this task.
