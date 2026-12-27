# Guard courtyard visual corrections — approval preview

Base: d022a533df3e1f7d50c7a282eb3a2e4f8c80381b. This is the visual follow-up only; no main/release changes. Room, walking body/colliders, ledger, acoustic Apollo radio, all activities and 390-second fatigue unchanged. Native resolution remains unchanged.

## Seam and environment

Root cause of the vertical split at x≈318 / x≈447 in the prior proofs: guard_sky.gd rendered only a finite 112×60 flat QuadMesh at Z=-61 in front of WorldEnvironment.BG_COLOR. Its edge exposed the unrelated flat background. The replacement is an enclosing 160m-radius unshaded celestial surface with a continuous view-direction/altitude gradient and the same sun/moon time path, cloud-cover attenuation and manual ambient/key light controls. The new shader has no UV-wrap seam, cubemap regeneration or extra local lights. The sky's more sophisticated scientific weather/atmosphere is a separate task, not claimed here.

The original near yard, gate, booth, courtyard, courier delivery path and street footpath remain; new original authored Blender mesh uses the existing brick/concrete PBR maps. Three layered urban blocks provide modeled paving/roads/curbs, floor bands, window openings/mullions/sills, roof geometry, shop canopies, trees, poles, and staggered joined townhouses to close aligned distant gaps. Final GLB: 141 geographic/material batches, 79,094 triangles, six embedded texture maps, 23 materials. New distant windows/lanterns emit a low intensity at night without illuminating the playable yard. No new lights, no new shadow casters, no new collisions. Four bearings prewarm with shift time frozen.

## Native visual and route evidence

Real entry Districts→Jobs→GuardShiftLab, actual input, not a concept render. On final modeled stage, 64/64 native route/panorama checks, 33.8411m walked, 222 physical colliders. Both front/rear access and returning to the same FreeCell state work. 31 native frames; 8 dusk bearings, 4 elevated dusk angles, 4 dark-night bearings, 4 daybreak bearings, 4 rear bearings, original 7 viewpoints. Night/daybreak selected by test time fixture so no claim of unbroken 12-minute shift. Film segments comprise 28.33s uninterrupted real walk/turn at dusk and 5.33s each at night/daybreak; nonfilmed portions of the test used disabled viewport rendering but ordinary physical motion. No montage within a segment. 960×540 capture, 12fps recording cadence, desktop llvmpipe NOT Android performance. Capture at exit reported usual ObjectDB/resource cleanup warnings, not gameplay script failures.

Pixel continuity on the four elevated dusk frames: clean sky-only 960×140 band rows 70..209; max adjacent RGB difference exactly 1/255 horizontally and vertically on each. Prior visible seam was 39/255 over 4 pixels at y52 (05b) and 35/255 at y110 (05). The final exact old-bearing courtyard screenshot also shows buildings filling the earlier left void and the remaining right gap behind two nearer faces.

Comparable original seven views (prior d022 → final geometry before indoor culling; same route, minor view/time/NPC differences):
| View | draw calls old→new | visible triangles old→new |
|---|---:|---:|
| Seated | 574→579 | 106166→109184 |
| Standing | 278→353 | 139158→181046 |
| Rear threshold | 254→302 | 140178→183994 |
| Booth side | 937→953 | 279017→320955 |
| Front yard | 294→366 | 88372→129736 |
| Passer (different moving NPC bearing/time) | 204→320 | 69250→115266 |
| Return (daybreak fixture rather than dusk) | 535→613 | 106166→130203 |

Outdoor cost increased, as expected from actual added city detail; no Android FPS or zero-regression claim.

## Invisible-only optimization

Only the eye fully inside the closed booth may cull **the new distant model**. It must be outside an expanded physical front aperture's actual six camera frustum planes; open/moving door, any camera tween, near-wall or outside geometry always retained. The conservative AABB test is evaluated after ordinary camera updates. The new model has no light contribution to the yard because its casters are disabled and its emission isn't a local light.

Paired native viewport capture test at actual input-achieved camera pose, frozen time, toggles only the new model:
- Seated deck: byte-identical viewport, 1477→1473 draws, 109184→107846 triangles.
- Closed door: byte-identical viewport, 353→279 draws (previous baseline 278), 181046→140838 triangles (previous 139158).
- Front window: visible, byte-identical, 474→474 draws.
- Open door: visible, byte-identical, 508→508 draws.
- Outside: visible, byte-identical, 282→282 draws.
- Overall 13/13, including actual input/door crossing. No visible pop in tested portal transitions; conservative culling never rejects an aperture on the screen edge.

## Regression and package

Headless real route on final geometry: 31/31, distance 33.1944m, 222 colliders. On the initially integrated neighborhood (before adding purely distant last row): radio 3646/3646, repair 13/13, 3D topology 51/51, free-look 38/38, startup warm 36/36, rhythm 19/19, courier full 36/36 (41 actual goods), claim 37/37 (30 initial goods and shortage complaint). Final modeled stage re-exported actual Android Metropolis V4 pack (~190MiB): targeted checker passed five cabin/site/neighborhood meshes and embedded materials byte-identical to imported stage, 23 supply meshes, 7 recordings, 11 recorded footsteps, 4 oak maps, 9 courier maps. This is not a signed APK test nor a physical Android benchmark.
