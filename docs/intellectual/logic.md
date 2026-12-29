# Five intellectual logic instruments

Owned modules: scripts/intellectual/logic/*.gd; five authored Russian books and their individual covers and diagrams in assets/books/intellectual. No dependency on guard controller. Surface setup/game|variant|extent|camera, show_view, camera ray pointer_press/drag/release, action_requested and optional commands_requested. Board geometry is modelled from bevel-ring profiles and revolved peg/robot surfaces using authored triangle meshes, not Godot BoxMesh/SphereMesh. Ink follows the actual sampled stroke. Mechanical lamp caps depress and return; robotic movement tween follows actual computed endpoint. Real recorded interaction sounds share the already shipped licensed guard foley and card-slap files; see assets/audio/jobs/guard/RECORDINGS.md. No audio generation.

## Rules and algorithm boundaries
- Mastermind 4/6, 5/7, 6/8 in both roles, repeated colors scored by exact matches first then multiset intersection. Hidden codes are absent from AI observation, including the generation seed. AI enumerates remaining codes in a packed integer array and evaluates bounded candidate partitions. It is not a proof of globally optimal play.
- Lights Out square boards 4–7, GF(2) Gaussian reduction and exact nullspace enumeration for minimum Hamming weight. Difficulty generation derives boards from legal presses, and validates actual distance to target.
- Sprouts normal/misere, 1–6 start spots via options.spots, arbitrary sampled curves, exact polyline intersection tests with numerical tolerance, topological face walk/region signatures, split path at midpoint by arclength, three-valence constraint, no false game over from routing budget. AI first tries direct curves and adaptive tiny loops; a vertical trapezoidal decomposition with exact geometric portals constructs curves through arbitrarily narrow representable gaps. Signed winding of oriented half-edge walks handles disconnected/nested regions and cancelling bridges. Any remaining numerical/search uncertainty is returned as unknown, never as no legal move. Finger drawing uses a finite-resolution polyline; nearly coincident curves are refused for visual clarity.
- Ricochet 8/10/12 modular reciprocal walls, 4 robots slide until obstacle, procedural generated goal, shortest-path BFS certificate. Bounded solve returns unknown rather than "impossible"; generated initial optimal path replayed. Board differs in size from commercial 16×16 multiplayer original; this is the solo navigational puzzle loop.
- Einstein 4 homes/3 categories and 5 homes/5 categories, actual world-themed labels. All-different domain propagation and exact bounded backtracking prove uniqueness before a puzzle is accepted. Notes and assignments are distinct actions; submit checks all clues. Hint returns actual ordered domain changes, clue numbers and the specific reason for each removal; if propagation stalls, it refutes each alternative by a checked contradiction or exhausted branch search. The host-visible label contains the reasoning, not only an internal explanation. Printed clue sheet supports paging.
- All saved state is Dictionary/Array/scalar values. Worker calls can use pure static methods; rendering/hit-testing stay on scene thread.

## Evidence
Run from actual repository:
```
godot --headless --path . --script tests/intellectual/logic/run.gd
godot --headless --path . --script tests/intellectual/logic/edges.gd
godot --headless --path . --script tests/intellectual/logic/deep_logic.gd
godot --headless --path . --script tests/intellectual/logic/capture.gd
xvfb-run -a godot --rendering-method gl_compatibility --resolution 1280x720 --path . --script tests/intellectual/logic/capture.gd -- /tmp/output
```
Capture fixture mounts the same physical Surface, simulates touch via actual camera projection, proves state changes and saves one image per game. It does not claim screenshots when the display is headless. Standalone fixture tests the board mechanics; real guard/work/home integration, physical Android frame pacing and material appearance require final common QA.


Deep QA: 2,285 assertions: nested rings, disconnected regions, dangling bridge, a 0.0006-width geometric portal, tiny legal loop, all available pairs across small AI games, 28 full games 1–6 spots normal/misere, 310 explained Einstein moves and 30 refuted branches. Each alternative of each explained placement independently checked against the clue solver.
