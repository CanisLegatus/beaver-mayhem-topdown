# Beaver Mayhem v0.7.2 — Street patrols and motorized defense

Android ARM64 debug/test APK, versionCode 12, package `org.canislegatus.beavermayhem`. Existing debug signing configuration is unchanged. Prior releases are retained.

## Implemented changes

- Province conquest no longer triggers resident evacuation or new document relocation. Existing displaced-person IDs, archives and physical forwarding copies remain. Mandatory evacuation in older saves stops at the current position.
- Nonmerchant residents leave their rooms and tour both street arms through all nine chunks of their own province. Nearby gunfire triggers temporary flight toward a more distant street position, then walking resumes. Merchants retain their service positions.
- Guards use the same provincial street tours and converge on the latest local attack. New guard scenes materialize on an unobstructed street outside the camera, rather than appearing at the crossroads. Passengers may visibly disembark from an arriving truck.
- Hostile gunfire, guard damage or a faction assault starts a persistent 30-second alarm. It dispatches up to two trucks from other eligible provinces of the same faction, including distant ones, over friendly/access roads. Each carries 50–75% of its available roster; the donor retains at least ceil(25% of max(current garrison, normal capacity)). Normal capacity is 9 + 3 per barracks level. An unsafe donor or absent road route prevents its dispatch; there are no free replacement troops.
- Soldiers ride inside trucks, retaining IDs, wounds and ability state. Trucks unload at the first road waypoint inside the province, joining its garrison or active defender roster, then soldiers run toward the fighting. A disabled truck disembarks survivors at its wreck. A quiet alarm rearms after 90 seconds without shooting and without active operations.

## Architecture and preservation

`street_life.gd` provides cached street tours with persistent cursors in the existing person/soldier records. `world_state.gd` owns alarms, donor selection and vehicle operation state. `troop_vehicle.gd` owns physical truck movement/damage; the runtime streams its presentation and prevents concurrent abstract travel. Physical province battles suspend mathematical casualties.

The 16x16 world, 800-unit chunks, 25 complete 3x3 provinces, neutral frontier, live map/time, HQs, format-3 atomic save mechanism and legacy backup mechanism remain. Existing combat/investigation/trade/comics/Roadster code is retained, but regression behavior is not verified for this release.

## Build activity and limitations

At the user's explicit request, **NO TESTS WERE RUN**. No tools/check.sh, CLI suites, game/playthrough, device checks, migration exercises or performance benchmarks were run. Only Godot resource import/GDScript compilation and Android debug export were performed. The export process includes its own packaging/alignment/signing steps; those do not establish gameplay correctness or phone reliability.

Loaded navigation uses the existing obstacle-aware planner; unloaded walking remains waypoint simulation. Truck artwork reuses the existing Cybertruck/roadster sprites. There are no phone startup, touch-control, frame-rate or thermal measurements. Older versions' full test evidence belongs only to v0.6.0. No Linux executable was requested or built for this update.

## Artifacts

- `beaver-mayhem-v0.7.2-arm64.apk`
- `REPORT-v0.7.2.md`
- `SHA256SUMS-v0.7.2.txt`
- Release: https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.7.2
