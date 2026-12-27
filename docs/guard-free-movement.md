# Guard booth: continuous walking preview

The accepted 3.00 × 3.50 m cabin, existing card views and the two existing
yards remain one actual SubViewport. The guard can stand up, walk from the
original chair, approach the door, open it and go outside, move around the
modeled side paths to the front yard, return, close the door, and sit down at
the original deal.

Controls:
- Seated: the normal touch gestures, context actions, and quick door peek
  remain. The small **Встать** button fits between the existing deck controls.
- Standing: left thumb joystick with a dead-zone and independent look drag;
  desktop WASD drives the same collider. **Сесть** appears in reach of the
  chair and returns via a brief raised-eye-to-seated pose.
- At the real door: contextual open/close; separate **Выглянуть** on the
  inside. A swinging leaf will not deliberately close into the body.
- Nearby supplies can be inspected using existing interfaces, then restored
  to the same standing position. The original aimed game action remains an
  established seated/window activity; no combat feature was added outdoors.

Construction:
- The standing capsule is swept by Godot physics against the actual meshes
  of the cabin shell, furniture, pipework, fences, bins and scenery; dynamic
  bounds follow the door, moving van, courier and dog. The feet follow
  sampled authored ground and the raised timber threshold. The physical
  gates and modeled side service access close the old camera-only surfaces.
- New 40 authored material batches / 21,576 triangles, with previous
  licensed CC0 concrete/brick materials. No primitive visuals used at runtime.
  Scene asset `keeper-walk-site.glb` and Blender source
  `tools/guard_sculta/guard_walk_site.py`.
- Two bounded 3D local workers reuse the exact accepted courier mesh and
  anatomical skeleton, with distinct cloth colors, no delivery bag,
  distance-driven planted foot gait and opposing arm swing. Their private RNG
  controls routes and delays; actual masonry portal screens conceal arrival
  and departure behind the front-yard boundary. Worker streams are spatial.
- Recorded footstep banks are the existing CC0 Fantozzi/mikeask edits
  (assets/audio/CREDITS.md). Outdoors the existing weather/road/guard
  ambience is unfiltered using its actual acoustic layer. New skins and
  courtyard pass are explicitly rendered before the loading overlay closes.
- Movement is a preview, not a new game mode or a campaign teleport. The
  390-second fatigue budget, 12-minute shift, money/stock/dog/wave/delivery
  rules and native pixel resolution are unchanged.

Validation:
`tests/guard_walk_runtime.gd` enters through the actual public guard-lab
menu and drives touch/key events, including simultaneous touch, phone
focus/return, physical closed/open door, crossing its threshold, walking
around the cabin to the front yard, actual worker movement, returning
and sitting at the unchanged deal. Initial headless pass 31/31; 33.19m
walked, 222 physical collider instances and ground sampled. The same test
can capture native screenshots/movie; its playback frame rate is not a
physical Android performance result. Added to normal release gates; targeted
Android export checker requires the new scene and all recorded footsteps.

### Combined preview verification (movement + approved NASA radio)

- Native real entry / 960x540 / 12fps sequential recording: 38/38 visual+route checks, 33.84 m walk, 222 physical colliders. 47.17 s uninterrupted gameplay after menu/startup trim; recorded audio peak -1 dBFS, mean -29 dBFS. Visible draw calls/primitives by viewpoint: seated 574/106166, standing 278/139158, rear threshold 254/140178, side 937/279017, front courtyard 294/88372, street/passer 204/69250, returned deck 535/106166. This is native desktop capture, NOT Android performance or FPS; teardown emitted four leaked ObjectDB instances / one resource at exit, not an in-play script error.
- Combined headless: walk 31/31; radio 3646/3646 (three approved no-repeat recordings and all wave sizes); free look 38/38; rhythm 19/19 (first yawn 265.25s, sleep 390.25s); yard repair 13/13; startup warm 32/32.
- Courier release fixtures: `--brief full` 36/36 (all 41 physical units accepted), `--brief claim` 37/37 (30 physical units; successful truthful claim restores missing units and records discount). Non-release default tea-only fixture 31/35 because it compares untouched pre-existing water/coffee/food/ammo stock to the delivery's zero counts; the two release fixtures explicitly zero all five categories and pass. No delivery mechanics were altered.
- Actual Android Metropolis V4 export-pack (~181MiB) targeted guard check: 4 compiled cabin/site assets byte-identical to imported stage, 23 supply meshes, 7 supply recording payload/remap pairs, 11 recorded footsteps, 4 oak maps, 9 courier maps. All three NASA audio payloads and remaps present; old dispatch recordings absent. Not a signed APK or physical phone test; no performance claim.
