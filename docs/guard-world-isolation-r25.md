# R25: dormant city and safe campaign resume
Godot 4.7.2 x86_64 headless runtime; not an Android performance capture. Compared R24 with R25 in public guard lab and a real guard contract at the worksite (seed 42, generation 8). Flags checked on actual nodes, not inferred from visibility.

| Eligible global script callbacks outside the guard table | R24, lab / campaign | R25, lab / campaign |
|---|---:|---:|
| Inside the dormant World subtree, process or physics | 0 / 0 | 0 / 0 |
| Street vehicle mix, district beds, day/night horizon, street work badge | 4 / 4 | 0 / 0 |
| All script nodes outside the table that still receive process/physics | 8 / 8 | 4 / 4 |

The remaining four are Game (world ownership/restoration checks), sound (menu release), UI (layout) and the jobs screen (shift presentation). They are not simulation steps. The booth's own ambience, local 3D emitters and animations remain live. The 2D world is neither destroyed nor reloaded on exit. The horizon completes its normal fade; pre-disabled callbacks remain disabled on exact restoration. A market festival, if present, normally ignores its parent's process mode; its visibility still stops audio at entry, and its calendar poll is now suspended. It was not present in the two measured fixtures. The per-player relic cleanup can still finish a one-shot cleanup if already active. Separate station rolling-stock loaders only exist in their station scene. No autoload campaign service in project settings.

**Callback microbenchmark:** median of 7 × 10,000 manual cohorts of the four selected callbacks (release builds of the Godot editor, wall microseconds/cohort). Lab 4.903 → 0.029; campaign 4.913 → 0.026. R25 figures are the empty-loop overhead, not a simulator cost. This is not a GPU/frame-time measurement and does not explain an entire multi-millisecond hitch. In the actual shift runtime the four are not called after the audio tail. Whole-frame statistics must come from the separate A/B benchmark.

**Stale save preflight, not a flaky delivery test.** A real 9-visit night passed FreeCell, ledger, night and deal validation, but the outer save preflight still capped plans at six entries. Cash and stores loaded; the entire active contract including its paid delivery disappeared. Preflight now shares GuardNight.MAX_VISITS with the authoritative validator. Saves are not rerolled; malformed rows and over-limit plans are still rejected. Existing disk/phone/coffee test went from 100/102 to 103/103 (the restored-contract branch has one additional assertion). 6/6 boundary cases, including 7, 9, 20, 21 visits and a malformed row.

Reproduce from the project directory using the exact project Godot, with a scratch XDG_DATA_HOME:
- `godot --headless --fixed-fps 60 --script tests/guard_world_callbacks_r25.gd -- --bench-guard-global`
- `godot --headless --fixed-fps 60 --script tests/guard_drip_coffee.gd`
- `godot --headless --script tests/guard_schedule_resume_r25.gd`

The callback test compares campaign state before/after an active guard interval: economy, RNG, moving population, factions, fleets, operations, route queues, navigation revision, chunks and player identity/position. It verifies the real city clock and outside sound sources restart on exit. Worker jobs already submitted before entry are allowed to finish asynchronously; the guard does not cancel valid work or synchronously join it on the input frame. This audit is not a physical Poco/Redmi, acoustic hardware or native renderer test.

Final combined runtime proof: 13/13, exit 0. Eight sampled worker queues (world preparation, chunks, local navigation, grid navigation, civilians, two soldier schedulers, logistics) had zero outstanding jobs throughout the sampled interval; completed counts stayed at [0,0,1,0,0,0,0,0]. Real outside street/horizon processing was active before entry and active again on exit. The runtime snapshot check is over a short interval, not a 16-minute physical Android trace.
