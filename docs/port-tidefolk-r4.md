# Optional North Harbor R4 overlay
Apply only on top of the exact R3 preview, SHA256
6c72099bd04bc28d84ea9efe64d629eedc571eea368d63736a46171d5b990c44.
R3 itself remains unchanged. This overlay replaces `lab.gd` and the one
R3 test's expected B1 cast count, and adds models, source and verification.

The Silt Keeper, Pearl Scribe and Brine Warden are original locally authored
amphibious meshes, not beaver reskins or recolored scene primitives.
Three anatomical/material variants use 14 physical animation pivots each,
including 8 separate tentacles, mantle and 2 webbed feet. Part geometry is
batched by bone-relative material in Blender. Six occupied spaces and two
corridor walkers produce eight locally alive residents, with distinct names,
context lines and work movement. Rooms include shell records, brine hatchery,
ceremonial vault, tidal council and gate wardens; artwork includes stone carved
alcoves, fittings and shell artifacts. This one playable enclave does not
simulate an off-screen civilization, long-term population, or persistent quests.

Additional headless tests: `tests/tidefolk_visual.gd` verifies all rigs and foot
movement; `tests/port_enclave_runtime.gd` verifies actual elevator travel
in/out, 8 actual Tidefolk, all 3 rigs, room and actor schedules. Native
`tests/port_enclave_stills.gd` uses real runtime geometry, cameras curated for
stills; not an uninterrupted visit film. No Android measurements.
