# Quarry voxel CPU — R27

**Scope:** terrain setup and the synchronous CPU work inside a successful shovel, bucket or auger cut. No change to grid size, edited volume, collision fidelity, ore, rendering/shaders, physics settings or cadence.

## Change

1. Seed generation writes the same x-fast scalar/material samples, but accumulates solid counts once per chunk column rather than once per solid sample.
2. Surface Nets vertices depend on only eight scalar/material samples and the corresponding ore tint. Keep packed vertex, normal and colour arrays for surfaced cells only, shared across chunk seams. Each removed sample invalidates its eight possible dual vertices, recycling slots. Reseeding ore clears the cache. Meshes and matching concave physics shapes are still fully rebuilt synchronously for all originally dirty chunks.
3. Reuse typed local face scratch arrays during mesh construction rather than allocating a list and a packed index array for every quad.

## Reproducible evidence

Base: voxel_quarry.gd blob 1b639152ced18268c881e5f2e712ded568ba201e from main at 09e3d6e. Godot 4.7.2, Linux headless, same project, same seed 103. Opt-in harness:

    godot --headless --path . -s res://tests/digger_voxel_perf_r27.gd -- cold-check

Alternated optimized/base/optimized/base as separate processes under one benchmark lock. 96 successful excavations per run (32 per tool), 997 excavated samples. The sensor/action results, ore, density, occupancy, geometry and collider signatures matched in every run.

| Variant/run | Terrain setup (ms) | Synchronous dig P50 / P95 / P99 / max (ms) | Digs above 16.67 / 33.33 / 50 ms |
| --- | ---: | --- | --- |
| Baseline 1 | 1301 | 7.94 / 39.57 / 73.68 / 73.68 | 13 / 5 / 3 |
| Optimized 1 | 793 | 4.32 / 10.73 / 20.58 / 20.58 | 1 / 0 / 0 |
| Baseline 2 | 1604 | 7.20 / 18.00 / 49.39 / 49.39 | 8 / 2 / 0 |
| Optimized 2 | 1550 | 4.43 / 9.18 / 13.97 / 13.97 | 0 / 0 / 0 |

96 samples are not enough to distinguish P99.9 from the maximum. These are elapsed CPU action durations, not whole-frame or GPU measurements. Headless allocator delta at setup: 16,424,704 to 18,366,748 bytes (**+1.85 MiB**). The cache is sparse and released with the terrain; static allocator figures are not Android peak RSS or VRAM. No physical device or GPU measurement.

Cold re-extraction of the 125 active mesh/collider chunks after all strokes reproduced the final signature. Godot regressions: voxel core 29/29, economic/ore checks 28/28, excavator/physics 24/24 (four real bucket contacts and supported travel over 29 m). Existing ObjectDB/resource cleanup warnings at standalone economy and machine test shutdown are not evidence of in-shift growth.

Independent reference script from the frozen baseline and candidate were instantiated side-by-side for three lease types (flat, hills, mound; seeds 102/103/104). Direct byte-array comparisons (not just hashes) of positions, normals, vertex colours, triangle indices and physics faces, before & after 48 mixed digs per seed, plus exact cut/ore/field/chunk ledgers: **4467/4467**.

Public player route: headless touch input from the main menu → test jobs → Копатель → paid check-in → pick up shovel/drill and radar → drill → mount, cut with bucket, drive and dismount: **33/33**.
