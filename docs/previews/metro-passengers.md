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

### Continuous interchange and endpoints

A passenger transfer now follows the departing platform, both right-angle bends and the receiving platform. Crossing the middle (even repeatedly) changes the coordinate system of the **remaining** steps, not the actor, its progress, or its appearance. After a rider has physically cleared the other portal, an unloaded hall can retain its exact landing coordinate until the hall streams in. At most six people per interline passage in either direction combined; idle waiting residents never receive movement updates. At endpoints, a berth with arrivals but no eligible departures does not attract a waiting queue. A local rider can cross the footbridge and take the other track rather than waiting forever.

Verified by following real residents to an actual waiting bay at **all 11 fixed ×30 interchanges**, 15 neighboring hall pairs both directions: 30/30 complete journeys, 89/89 route assertions, 45,216 moving samples. No missing ID, no rendered batch slot disappearing, no cut across either elbow; largest horizontal step 0.06568 m at 30 Hz. In the independent four-direction check at Сосновая the observer stopped for 155 frames before the middle; the tracked rider continued and remained in the camera frustum. The transfer markers and player controller are natural; test code does not write passenger positions.

- `tests/metro_flow_live.gd -- --world-30x-metropolis hub-index=N`: choose one of the 11 hubs (0–10), verify the correct boarding track, paid entry and continuation to the next station.
- `tests/metro_interline_walk.gd -- --world-30x-metropolis hub-index=N`: follow one ordinary transfer to a concrete waiting bay on the new line for every adjacent hall, first forwards then backwards.
- `tests/metro_interline_budget.gd -- --world-30x-metropolis`: compare fixed player view at the middle hall in Сосновая, 7,200 timed station updates at a 30-Hz simulation rate. The same script can be run by absolute path on main. Headless Linux CPU p95 in four ABBA runs: main 0.347–0.356 ms, complete moving-passenger candidate 0.464–0.579 ms (peak 41 residents / 3 transfers in this particular window). No GPU/device or maximum-density claim.

### Saturated frontier and hall-swap cost (separate candidate)

At a shared frontier station (Восточный парк; lines Г4 / В5), the dedicated `tests/metro_interline_rush_cpu.gd` holds only the demand clock at 08:00, walks the real player through the full paid U twelve times and lets the actual services run. Each run samples 20,305 complete station updates. No fake passengers, forced boardings or per-character camera tests. Both halls/berths and alight-only foreign services occur. Each round trip brings fresh peak turn-up in the hidden hall and passengers keep moving while the observer crosses.

The unobserved far queue is now staged in slices of no more than ten per update *only while the observer is in the central blind part of the U*. The real corridor walkers survive synchronously. If the camera leaves that region, abandon any unfinished staging and resume normal arrivals at the city entrance instead. The batching uses the frame geometry, not 128 camera/frustum checks. Maximum front-of-house demand remains 64 waiting berths per travel direction; numbers below include people already walking, boarding or alighting.

| Linux x86_64 headless / Godot 4.7.2, two runs per version | main | physical transfers initial | staged queue candidate |
|--|--:|--:|--:|
| Peak platform / all visible records including old close-detail layer | 128 / 140 | 141 / 161 | 139 / 162 |
| Maximum moving flow / in corridors at once | 10 / 0 | 40 / 6 | 41 / 6 |
| p95 station update while ≥120 on platform and ≥6 moving, ms | 0.44–4.38 | 1.43–4.56 | 0.61–1.00 |
| Median of actual hall-change frames, ms | 2.97–7.56 | 6.02–13.88 | 2.43–3.27 |
| Worst of 12 actual hall changes per run, ms | 6.99–13.95 | 15.56–29.35 | 4.31–15.51 |

Numbers measure elapsed Linux main-thread update time (including host descheduling); main deliberately does *less work*, and the ranges reflect a shared host. This is not a GPU benchmark, a guaranteed 16.7 ms frame, or a physical Android test. One expensive hall-change frame is still possible. Keep the 160 shared-flow/12 detailed caps, and use the exact same test to check the Android budget rather than extrapolating desktop FPS.
