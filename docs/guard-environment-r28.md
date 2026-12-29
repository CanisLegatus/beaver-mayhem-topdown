# R28: exact guard-yard presentation work

Base: R27 preview `3e5e2677333cb00770680fd656ffe4f5abcc3202`. This round does
not change authored routes, AI, light levels, lens, render resolution, MSAA,
forecast, clock, shaders, cloud atlas dimensions/ray-march steps or wetness.
No profiler is active in the runtime game.

- Cache the exact thirteen points and double-precision segment lengths of up to
  16 approach/retreat shapes. Positions and fence-climb phases still use the
  same distance integration, subtraction order and interpolation. Full
  gate/sack/bend/alignment key, bounded FIFO; new routes and evictions remain
  exact. Single visitors, recovery and simultaneous radio actors share it.
- Reuse the same ephemeris fraction for the yard's window material, roadside
  lighting and the booth's exposure when they ask for the same instant, no
  quantization. New time/clock-profile samples still use the original model.
- Test the same conservative district casement/frustum using the AABB support
  corner, not allocating eight corners for each look update. Opening doors,
  moving camera transitions, the aperture tolerance and outside logic retain
  their original paths. Only submit district visibility changes.
- In the existing R26 near-full weather headroom, both portal visibility
  outcomes choose the identical fast tile interval. Skip the portal query only
  there; otherwise classify the previous way. Explicit full rebuild, cache tile
  size, dimensions/sampling and steady hidden/visible cadence are unchanged.

## Measurements and checks

Godot 4.7.2, **Linux headless host CPU**, 52 interleaved before/after batches of
512 operations per lane, same fixture inputs. These are isolated calling
costs, not whole frames nor Android GPU/VRAM.

| Operation | P50 µs before → after | P95 µs before → after |
| --- | ---: | ---: |
| Exact guard visitor route lookup/sample (mixed authored gates) | 6.068 → 4.119 | 10.443 → 6.965 |
| District reject, solid cabin side view | 8.225 → 5.230 | 35.123 → 19.590 |
| Three consumers of one ephemeris sample | 6.629 → 3.830 | 24.570 → 4.955 |

`tests/guard_environment_cpu_r28.gd` passed **10600/10600** with the authentic
baseline script supplied (4096 position/climb samples, 2400 frustum cases,
900 solar samples, 3200 traffic snapshots and boundary/size checks).
Taking extra visibility/light getters on each passing car was not a measured
win and was reverted. Original route list-cache attempt was also discarded;
the above result uses the final full-key index and typed segment arrays.

Public entry through the normal menu and real storm/timer/recorded audio/
thief scenario: `guard_weather_revision.gd` **529/529**. R26 transition test
retains 768×768/10-step visible sampling, zero full redraws during the tested
normal transitions, identical .34s stable hidden behavior, explicit full
refresh still works. Weather warm matrix **154/154**, R24 sky portal
**2000/2000**, R14 sky **9/9**, real five-visitor radio wave **3943/3943**
(headless fixed-step functional run). The old
`guard_yard_3d_stage.gd` off-tree headless fixture remains 47/51 in both this
variant and a baseline overlay with the three original scripts (same kettle,
sip, sun and moon assertions); not counted as passed. This does not establish
Android frame pacing or the origin of a user's on-device hitch.

A candidate cloud shader hoisting tile-constant math into vertices produced
16/16 byte-identical RGBA8 atlas draws in standalone surfaceless EGL llvmpipe
with the authored LUT/volume, but timings were mixed (full storm 49.2→38.6 ms,
partly cloudy 122.9→133.8 ms in one contended software run). It was not
installed: this is neither Godot frame parity nor proof of a phone gain.

To reproduce the operation A/B, copy the original `guard_yard.gd` and
`guard_walk_site.gd` scripts from R27 to a scratch directory as
`guard_yard.base.gd` and `guard_walk_site.base.gd`, then:
```sh
godot --headless --path . -s res://tests/guard_environment_cpu_r28.gd -- --reference=/absolute/scratch
```
Without the option, this script still compares deterministic routes, portal and
solar outputs against the original formulas.
