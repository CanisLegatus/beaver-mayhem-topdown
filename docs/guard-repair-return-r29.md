# R29 — return to walking after restoring power

Reported on Android v0.37.0: after finishing the diagnostic puzzle the
camera moved to the desk, and the player could neither walk nor stand.

The existing physical interaction suspends the walker before opening the
diagnostic view. Success previously selected the desk directly, leaving
`walk.active=false, walk.suspended=true`. The standing action then treats
the player as already standing and does nothing. Success now uses the
existing `walk.resume()` path when walking was suspended, which restores
the saved physical position, heading, FOV, movement and context UI.
The seated path retains its existing behavior. Grid repair still leaves
all nine individual circuits off; no changes to the puzzle or power rules.

## Reproduction and verification

Godot 4.7.2, headless, public job menu, check-in fixture, real touch
stand/walk/swipe/action inputs; outage and elapsed puzzle presentation are
deterministically triggered in the fixture, and all five answers use the
actual touch controls. At 60 Hz simulation cadence before the fix:
8/10 (both walker-active and camera-pose checks fail). After:
11/11 at 60 Hz and 11/11 at 30 Hz, including real joystick movement away
from the diagnostic panel without teleporting the physical player.

Before: active=false, suspended=true, camera=(0, 1.447, -3.42),
foot=(-1.411044, 0.018, -2.227791). After 60 Hz:
active=true, suspended=false, camera=(-1.411044, 1.578008, -2.227791)
and unchanged foot; walking to central aisle succeeds.
The test is included in the optional full regression, not every quick
internal release. No physical Android performance or device verification.
