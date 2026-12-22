# Metro passenger flow — isolated behavior preview (not released)

Start at the ×30 street entrance for **Старый рынок**, buy a ticket from the cashier, descend and look at the train doors from near the yellow line. Walk over the bridge to see the opposite direction. On a shared stop, follow the signs through the paid passage into the adjacent hall. This preview uses the existing 2.5D civilian art; it is not a new character-art set or an approved final environment.

**What is simulated:** each visible platform resident has one stable ID, appearance, direction and eligible line. Waiting residents use a common render batch. Approaching, queueing, crossing, riding, alighting and ongoing walks belong to the same record; cars and platforms never render two copies of that record. Held/closed doors, alight-only trains and reserved seats control passage. The graph is local to the visited station/trip: offscreen metropolitan residents are not globally simulated. Demand follows the existing daily density and owner/visitor mix. Dark blind entry/exit returns prevent live density changes from materializing people on the open floor. Transfers keep their identity while changing halls. A development portal is for behavior checks; the matched authored entrance/passage artwork is a separate preview for approval.

**Run, from an imported checkout with the three pinned metropolis atlas files present:**
```sh
godot --headless --path . --script tests/civilian_crowd_profiles.gd
godot --headless --path . --fixed-fps 60 --script tests/metro_flow_live.gd -- --world-30x-metropolis
godot --path . --rendering-method gl_compatibility --resolution 960x540 --fixed-fps 30 --script tests/metro_flow_live.gd -- --world-30x-metropolis frames=/tmp/metro-flow
ffmpeg -framerate 30 -i /tmp/metro-flow/%04d.jpg -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart /tmp/metro-flow.mp4
```
The movie capture is native Godot with the ordinary station, HUD, trains and simulation. The harness picks the interchange, walks/acts via viewport input and selects camera angles. It never directly moves an NPC. The second camera follows one returning transfer rather than an arbitrary member of the crowd. The no-graphics run includes an additional actual player trip with a rider on the same train, not represented by a cut in the short film.

**Latest local check (Godot 4.7.2, fixed ×30 atlas):** 14/14 live assertions; one tracked resident transferred to the ring while preserving ID/appearance, another rode with the player and exited at the next signed station; no observed closed-door crossings or duplicate IDs. Native-geometry entrance occlusion: all 1,512 observations blocked even at a 1.1-metre horizontal silhouette offset, with 53 positive sightlines to the formerly exposed location as a negative control. The paired legacy two-track suite gave 59/61 in both base and candidate: two pre-existing assertions still expect superseded architectural kits. At its identical viewpoint the one/two-train grouped render submissions dropped from 55/58 to 47/51 (not device FPS). Re-run gameplay capture and field measurements before release; visual or device acceptance is not implied by these tests.
