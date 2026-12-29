# R29 – first powered night turns

Report: on a Poco X7 Pro, noticeable hitching after powering the lights at
night and turning/walking. A physical phone and its GPU trace are not
available. No claim that these changes establish the cause or eliminate the
device hitch. Desktop headless uses Godot's dummy renderer, not phone GPU.

There were two concrete host-side gaps:

1. All powered warm-up covered only the desk, forward yard and rear yard,
   at the entry illumination. The pre-existing standing 360-degree and
   district warm views ran *after* restoring the unpowered state. The first
   powered turns at night therefore had an unexercised combination of
   materials, local lights, and night sky/exposure.
2. On each illumination refresh, the room emitted constant bulb/material,
   marker, and visibility commands and the dog's two real corneas resent
   optical parameters even if the sockets and lamps hadn't changed.

The loading veil now runs six genuine night/all-circuit bearings (four
standing, both doorway sightlines) and two blackout / actual camera-mounted
flashlight shadow bearings. Uses the real astronomical profile, light
objects and camera, no new scene/material, no gameplay toggle or battery
charge. Restores the actual current sky/exposure and the prior grid mask
before revealing play. At most eight additional light-variant render
passes plus one restore, and the large cloud tile at the night/time jump is
under the opaque loader. This is coverage, not measured GPU compilation
time. Unchanged native viewport, MSAA, light energy, range, cull mask, shader
and shadow behavior. Does not reduce the number of sources or target FPS.

The cozy set now submits switch-dependent fields only when their exact
electrical mask changes, and intensity/darkness uniforms when the actual
input changes. The corneas retain exact optical data: fixed terms once,
window transform and size only on real change, desk origin and radiance
only on real changes. No time bin or material simplification. Dog contact,
moving window and gaze keep their update authority.

Actual public job loading check and original/candidate methods on the
*same mounted* lamps, window and dog corneas. 68 interleaved batches × 128
calls per variant and mode. Bench `tests/guard_night_light_r29.gd`; for A/B
pass `-- --reference=/absolute/scratch` containing the original R28
`guard_cozy_set.base.gd` and `zhuchka_release_face.base.gd`.

| Host CPU method cost | old P50/P95 (µs) | new P50/P95 (µs) |
| --- | ---: | ---: |
| all-off, steady dark | 8.539 / 14.844 | 3.914 / 5.375 |
| all-on, steady dark | 8.039 / 10.727 | 3.523 / 5.664 |

The same warm/regression script passed **128/128**, including 64 exact
lamp/emission/marker/glass/cornea state comparisons, original clock/grid/
inventory/sky restoration, six distinct powered-night bearings and two
blackout flashlight shadow bearings. Actual touch-controlled walk from street
to panel, all nine independently activated switches, nighttime lights,
overload and restoration: `guard_power_runtime_r15.gd` **98/98**. Existing
weather warm matrix with extra night stages: **175/175** (before flashlight
was inserted, which the final R29 script independently checks).

This is a targeted CPU optimization and better first-use coverage. The GPU
cost of more visible lights is not removed; on-device first-render shader
compilation, mobile driver light selection, frame pacing and VRAM remain
unmeasured. Tested using Godot 4.7.2 Linux host / headless. No shader/graphics
change and no default runtime profiling.

## Forecast-aware loading gap audit (follow-up)

Existing load path already mounts real rain/splash/puddle batches only for non-clear forecasts; storm lightning, wet and dry variants were submitted behind the opaque loading veil. Animals, low/high skins, helmet, fight FX, municipal service team, van, muzzle/smoke effects and beacon lights were mounted/submitted only on infestation shifts.

Additional missing combinations corrected: the wet passes now project exposure from the latest full-rain point bounded by the actual forecast (clamped to the reference night time), restore the authoritative clock and weather values synchronously, and then submit both yards with actual powered fixtures. Storms additionally warm powered rain without a flash; any precipitation forecast warms wet blackout with the actual flashlight beam, and powered wet-only tail. The rear district (normally hidden when the door is shut) is visible only during powered loading bearings, then restored. One actual indoor light-layer incident pass warms the intruder and service collector while preserving actor state, visibility, transforms, and original layers. Existing pooled battery cells are shown together for their real inspection camera and restored without touching stock or counts.

Audio audit: weather ambiences and thunder, room/yard/footstep/card banks, real interaction and door foley, supply/delivery/radio cache, dog and raccoon voice/fight/pressure clips, and service reports/bursts/shouts are loaded at scene setup or held as preload constants. This establishes resource residency, not first-use decoder/Android mixer latency. No fake or muted playback or decoder-retention pool was added: the decoder is instantiated for each actual playback and warming transient decoders does not prove subsequent reuse. No simulation, stock, timers, event RNG or audio triggers are invoked by the new passes. No changes were made to audio sources or rendering quality.

Final extended real-menu heavy storm/infestation seed 13 regression: 207/207 (powered wet/no-flash 1, powered wet-tail 1, wet beam 1, room incident 1, max battery 1; blackout rain 3, blackout flash 1, blackout wet-tail 1). The test observes the exact prior rear visibility while the loading veil still owns input, then verifies actual portal visibility policy when gameplay resumes; at startup outdoors normal processing may legitimately reveal that district. GPU timing and decoder costs on Android remain unmeasured.
