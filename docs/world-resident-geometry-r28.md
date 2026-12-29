# R28: exact resident placement without a full chunk sort

Baseline: `3e5e2677333cb00770680fd656ffe4f5abcc3202` (R27 preview). Production
changes are in `scripts/world/world_runtime.gd` and
`scripts/strategy/runtime.gd`. The placement fallback originally builds and
sorts every reachable center, calling GDScript on each compare, before its
first clearance test. Most of the time the result is uniquely nearest.
Compute that candidate first and keep the original sort only when the
nearest distance is tied or the candidate is currently blocked. An interior
point confidently inside its reachable cell has a unique nearest center;
points close to a floating-point bisector use the exact distance scan instead.
Physical obstacle queries, the coordinate conversion (including the coast),
and legacy tie behavior remain unchanged. No persistent placement cache.

The resident creation loop also checks loaded chunks, maximum distance and
concealment before checking the expensive residential footprint membership.
These are pure rejection filters, not changes to eligibility, order, roster
size, deadlines, physical doors, spawn rules or animation. The route tour
hash is computed once for the exact same offsets rather than three times
per point. There is no per-frame instrumentation in production.

## Actual packaged V7, paired old/new operations

Godot 4.7.2 Linux headless, same live V7 chunks, same candidate in both
variants, alternating order for each pair. Values are operation durations,
not frame present times. Time measurements below are from the locked run.

| Operation | n/variant | Before P50/P95/P99/max (µs) | After P50/P95/P99/max (µs) |
| --- | ---: | --- | --- |
| All world placement queries | 420 | 11 / 849 / 919 / 963 | 11 / 91 / 116 / 811 |
| Of those, actual fallback | 73 | 796 / 926 / 963 / 963 | 86 / 120 / 811 / 811 |
| Complete spawn point choice | 261 | 22 / 49 / 89 / 177 | 20 / 47 / 80 / 89 |

All 420 world results and all 261 spawn results match exactly including
31 successful spawn choices. Placement signature 1420099621, spawn
signature 3650849998. At this sample count P99.9 is the maximum. No result
warrants a device frame rate, graphics cost or end-to-end stutter claim.
The 1,152 additional direct comparisons cover empty/sparse/dense rasters,
negative coordinates, outer boundaries, exact ties, rounding-near-ties,
and newly obstructed or all-obstructed centers. As before, only genuinely
eligible NPCs are materialized by the normal scene budget.

Tests:
```sh
godot --headless --path . -s tests/world_r28_resident_profile.gd -- --district-identity-v7
godot --headless --path . -s tests/world_r28_resident_raster_parity.gd
godot --headless --path . -s tests/resident_occupancy.gd
godot --headless --path . -s tests/far_resident_locality.gd
godot --headless --path . -s tests/local_civic_crowd.gd
```

No physical Android device was available. CPU measurements do not measure
GPU/VRAM, and the same preexisting standalone Game shutdown ObjectDB warning
appeared with and without the change.
