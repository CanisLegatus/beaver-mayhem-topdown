# Zhuchka R5c: guard-booth integration, acceptance still open

The actual room and booking loop still run in the same guard shift. Coffee and tea reuse the same kettle and cup. Three original CC0 cues follow thermostat heat, the physical stream and sip contact; SFX mute, focus and lookout-warning priority still apply. Replay after a solved FreeCell deal retains the earned 100% without resetting the clock or enabling multiple payouts.

Durak is a 36-card, two-player throw-in game. The rule engine owns legal moves; the opponent scores those moves from internal hand, known public cards, public history and stock size, never actual hidden hand/deck order. A deterministic test against a random legal policy across 650 deals yielded 598 Zhuchka wins, 51 human-policy wins and one draw. This is a regression baseline, not a rating against skilled players. Checking the yard preserves the live game; the watch never pauses for Durak.

## Runtime art and motion

Sculta authored the guard set and the high/low dog; Hullyeah decimated the reduced baseline and the result was separately UV-rebaked. Jolteon was used for studio quality checks, not for rendering the game. The production GLBs have 38 BoneDry joints; the offline BoneDry breath curve layers onto live Godot pose, planted IK, reactions and petting. A real BoneDry contact after the pose update triggers a visible card slide; the warning and yard controls remain available while the action is presented.

| Exact R5c model | GLB bytes | Asset triangles | Material primitives |
|---|---:|---:|---:|
| Detailed including optional fur strips | 3,088,396 | 16,780 | 14 |
| Reduced including optional fur strips | 1,558,128 | 8,420 | 11 |

Each profile has Godot's skinned screen-distance LODs. Both expose the same separately controllable optional fur, which cost 448 triangles and one visible draw in the measured booth state. Only the selected profile is instantiated. Actual embedded material inputs include coat albedo/normal/packed roughness-and-occlusion, radial iris pigment, and the nasal micro-normal and roughness.

## Measurements and release gate

On representative fixed booth composition with Linux X11 llvmpipe, 30 uncapped post-draw samples after 40 warmups: detailed with fur 78,706 visible primitives / 438 draw calls; detailed without fur 78,258 / 437; reduced without fur 68,760 / 270. The reduced booth also lowers its viewport and shadow workload, so the entire scene improvement is not attributable to the dog. CPU time spent updating an isolated rig was about 0.1 ms in the development fixture, not a mobile or total-frame benchmark. These are native desktop software-renderer observations; low-end Android performance was not measured.

The independent reviewer verified six real Godot frames, both rigs, an actual center-slot paw/contact event in monitored gameplay and the separate SFX bus. The visual pass improved eyelids, the pupil/iris, fitted collar and fur contrast. The design is intentionally readable but still stylistically simplified against the photoreal reference target: eye borders are hard, coat shading repeats in close views, and the tag engraving is only legible close up. Do not mark strict AAA acceptance fulfilled or publish a release based on this report alone.
