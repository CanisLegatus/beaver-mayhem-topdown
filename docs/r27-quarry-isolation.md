# R27 — quarry isolation from the dormant city

The public test-job entry for the quarry previously set the Game mode to
`jobs` but left the ordinary city viewport and world's active nodes running.
Reuse the existing guard-shift world hold **before** the new quarry begins
building/warming. This retains the world and resumes its exact previous
processing, visibility and audio callback settings on ordinary exit. It
does not change the quarry's shift timer, resources, controls, terrain,
weather rendering or resolution.

Godot 4.7.2, Linux headless, same public menu entry and excavation seed 2468:
`tests/digger_world_isolation_r27.gd` (audit, not a frame-duration benchmark).

| Metric | Baseline | R27 |
|---|---:|---:|
| Active city-world process/physics callback nodes | 35 | 0 |
| Active city sibling controller polls | 4 | 0 |
| City viewport render update | UPDATE_WHEN_VISIBLE | UPDATE_DISABLED |
| City world / texture visible | yes / yes | no / no |
| Regression assertions | 7/9 | 9/9 |

The baseline fails the hidden-world and callback checks; optimized passes
both, including full public quarry construction, paused pre-check-in clock,
unchanged city time, position and identity, and exact process/viewport and
controller flag restoration on exit. Both runs show the same preexisting
three ObjectDB instances / one resource cleanup warning at test shutdown.
GPU frame time/VRAM and Android hardware behavior were not measured.
