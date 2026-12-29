# R28: active guard-shift cast CPU

This pass targets active actors, not rendering quality or the waiting state
already optimized in R22–R26. The original 25-animal/PEST/storm sign-in
through the public menu, Linux Godot 4.7.2 headless (1,200 real host frames),
measured the infestation callback at P50/P95/P99 1.553/3.406/6.210 ms and the
whole loop at 6.876/9.683/18.777 ms. There were 14/2/2 entire frames above
16.67/33.33/50 ms. This identifies a meaningful main-thread slice; it does not
identify every outlier or measure the phone's screen-present time.

## Production changes

- Keep the imported animation-name membership table for each raccoon rig;
  use the same animations, rates, blends and near/far choice. Calculate shared
  yaw/tilt damping once per callback instead of once per raccoon, and avoid
  writing the identical yaw. Reuse typed local path inputs in interpolation.
- Use the existing count of actors physically inside the room to skip a
  duplicate Zhuchka contact-candidate scan when nobody could be contacted.
  Preserve the update/release of an ongoing fight even with no new candidate.
- Derive each exact retreat path once per departure time. Keep the original
  route interpolation for all arrivals, returns and billing routes. An
  experimental packed segment length/direction cache slowed an interleaved
  lane microbenchmark (P50 1.639→2.472 µs, P95 3.111→4.616 µs) and was removed.
- Set the one shared theatrical flash light's final state once per sample
  rather than hiding/re-showing it on successive active samples. Same final
  light owner, position, energy, rendered effects and audio cues.

No texture, resolution, camera, update cadence, collision geometry, stock,
AI authority, audio recording, game balance or save data format is removed.
No new tracing is enabled in the production process.

## Reproduction and limits

- Public entry and full frame reference:
  `godot --headless --path . -s tests/guard_frame_pacing_r25.gd -- --events-only --frames=1200`
  (no fixed FPS).
- Deterministic direct CPU callback and scene-state A/B:
  `godot --headless --path . --fixed-fps 60 -s tests/guard_active_r28.gd`
  (real booth, meshes, rigs, 5,400 advances per revision, 25 animals;
  original/candidate projects with only these three files differing).
  This is callback duration, **not** whole frame or GPU. Headless also
  does not measure renderer cost of light visibility invalidation.
- Two-script reference verification:
  `godot --headless --path . -s tests/guard_active_routes_r28.gd -- --team=/absolute/before_team.gd --state=/absolute/before_state.gd`.
  Preserve originals from R27. Route/actor state parity: 228,160/228,160
  across fixed path samples, active ticks and 25-raccoon position
  interpolation with moving aperture schedules.
- Live asset/scene regression pass: logic 22,627/22,627, motion 418/418
  (46 physical aisle edges), panic 13/13 (25 actors/25 real fence crests),
  mass room/pressure/sack runtime 15/15, service team 23/23, retreat 16/16,
  Zhuchka brawl 9/9. No compilation or functional errors in those tests.

## Exact scene-state and timings (one fixed-input pair)

CPU callback times below are in microseconds on the shared Linux host;
measurements include normal script execution and host scheduling delays.
Do not infer phone FPS from these timings. Earlier public real-time
repetitions started the cast from different host-driven frame conditions;
they were not accepted as deterministic parity evidence. In this fixed-clock
run, 1,350 snapshots over 5,400 updates per side produced byte-identical
SHA256 `1b3faf611529d671a5d9d0a57afcd0f8362d93b91426c4717af08831097d049d`.
The snapshots include authoritative animal state, animation phases, near/LOD
membership, all animal transforms, each visible responder's bone positions
and rotations, and the per-sample final FX and light values.

| 1,800 calls each phase | P50/P95/P99/P99.9/max before | P50/P95/P99/P99.9/max after | Calls >16.67/33.33/50ms |
|---|---:|---:|---:|
| Active 25-animal roster | 706/2141/4718/79101/138669 | 825/2780/4183/9839/10594 | 3/3/3 → 0/0/0 |
| Service | 382/986/2627/7219/7650 | 492/2131/3492/23495/34237 | 0/0/0 → 3/1/0 |
| Retreat | 214/769/1122/33325/69414 | 190/1108/2267/14866/25902 | 6/1/1 → 1/0/0 |

Actual flash-light visibility notifications (same visible output at each
sample): service 884→202, retreat 64→16. These counters establish that
duplicate visibility changes were removed, not what that saves on Android.
The final host timing repeats are **mixed**: the active tail improved but
median and P95 worsened; service got slower in this sample, and retreat has
a shorter maximum but worse P95/P99. A fixed callback workload guarantees
output parity, not identical scheduler interference or FPS improvements.
A real Android capture is still necessary to validate frame pacing, CPU/GPU
times, thermal effects and memory. No physical device or GPU data here.
