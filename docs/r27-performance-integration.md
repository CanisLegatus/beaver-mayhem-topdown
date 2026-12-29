# R27 · world, quarry, metro frame pacing

Base: v0.37.0 / main 09e3d6ee45018ed3dc2c26d5e5b0ee2f385527ee.
Six independent optimization lanes, Godot 4.7.2. No native-resolution,
MSAA, texture, visual or gameplay quality reductions. Test instrumentation
is opt-in only; no profiler running in the shipped game. Operation
microbenchmarks are not whole-frame measurements, and neither headless
desktop nor software GL establishes Android present-time, GPU or VRAM.

## Integrated CPU results

| Operation (host) | Before → after P50 | Before → after P95 |
|---|---:|---:|
| Regional navigation raster, generated fixture | 3.880 → 1.076 ms | 5.992 → 1.139 ms |
| V7 navigation raster, public layout | 1.227 → 0.694 ms | 2.864 → 1.859 ms |
| V7 4,335 candidate residents | 1.586 → 0.008 ms | 3.443 → 0.022 ms |
| Coastal navigation page preparation | 44.20 → 2.44 ms | 92.19 → 12.93 ms |
| V7 map visible services, one explored chunk | 144.761 → 0.035 ms | 340.639 → 0.381 ms |
| Quarry excavation (two A/B repetitions) | 7.20–7.94 → 4.32–4.43 ms | 18.00–39.57 → 9.18–10.73 ms |
| Metro map layout at 180 sizes, 33 stations | 2.107 → 0.466 ms | 4.421 → 0.895 ms |
| Metro passenger poses (12 passengers, 1,000 updates/phase) | ~0.089–0.138 → 0.044–0.059 ms | see direct profile |

Quarry: 192 successful cuts per variant; >16.67/33.33/50 ms operation
counts 21/7/3 → 1/0/0. Sparse CPU cache +1.85 MiB allocator delta.
Exact sampled geometry, normals, colors, indices, collider, occupancy
and ore parity. The previously hidden physical city also stays resident
without drawing or updating: 35 active world callbacks and four sibling
polls → zero, exact restoration on exit (9/9 real lab entry).

Metro commuter poses and transit map geometry/signage yield equal
signatures across A/B. Actual street button through station, ticket,
platform, train, neighboring halls and return trip: 67/67.
Metro station light and compressed audio resource warm-up (separate
lane): 682/682 public entry/exit, actual cue playback and fixed light
selection; full cache is released on exit. See lane notes.

World topology/navigation/roster parity is tested; baseline already
has one unrelated failing assertion in optional async_routes (17/18
both versions, actual invariant validation returns []), not suppressed.
Time continuity, movement, geometry, audio and resolution settings
remain authoritative. Actual Poco X7 Pro/Redmi A5 frame pacing, memory
pressure and GPU/VRAM remain for device playtest.

## Quarry scene lifecycle

Same public entry, same seed 13 (storm), 12 ore sales:
first request 700 → 52 µs, P50 775 → 50 µs, maximum 4025 → 72 µs,
unchanged physical sale/ledger and exactly one animation per sale.
Stationary stick redraws in 442 intervals 443 → 0. Unused legacy
model residency removed (separate load 2,171,832 allocator bytes).
Same 57 collision shapes and 45,278 triangles, exact fixture hash.
Lightning pipeline is staged before the controls unlock, then restored dry;
GPU execution cannot be established from headless state.
The single whole-scene headless pair was **not faster**: P50/P95/P99/max
3.05/7.47/10.02/12.63 → 3.53/8.99/12.96/25.22 ms, >16.67 ms 0 → 2.
Do not infer overall device performance from this noisy host pair.
Final shared-code run: public quarry entry at seed 2468, check-in,
actual walking/touch, shovel, drill, radar, mounting, bucket and travel,
33/33. See quarry-scene-performance-r27.md for detail.

## Additional measured host results

* V7 1,200-frame public-control headless world walk per variant:
  P50/P95/P99/P99.9/max 6.874/12.885/29.069/369.311/372.813 →
  6.921/12.912/22.179/92.842/191.294 ms. Counts >16.67/33.33/50 ms
  29/11/9 → 26/6/4. Engine static allocation 784.56 → 784.67 MiB.
  Identical controls and start, end position differs ~81 world units because
  of wall-clock/async scheduling; one pair is not causal proof. Serious
  spikes still exist. No actual Android measurements.
* Metro repeated ABBA light selection, 9,000 poses: identical signature;
  P50 101 → 3 µs, P95 522–614 → 26–27 µs. First PA request P50
  1.02–2.21 → 0.34–0.43 ms, first train/door effect P50
  1.33–3.08 → 0.49–0.90 ms. Stress-cache all 78 voices + effects:
  +2.61 MiB static allocator, 28–61 ms moved to scene entry.
* Quarry clear/rain/storm and work/cabin lamp state restoration 23/23.
* Public live port travel 39/39: five piers, nine streamed pages.

* Map scope parity 39/39: 370 original services, empty and dense
  revealed areas, boundary doors, unordered and eager legacy fallback,
  zero extra page reads. Real HUD pinch/pan/reveal-and-return 11/11
  in two separate districts, visible marker count grew from 3 to 6.

No release was started. This is an integration preview for acceptance.
