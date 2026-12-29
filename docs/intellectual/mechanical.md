# Classical mechanical puzzles
Five independent provider models: fifteen, klotski, peg_solitaire, hanoi, soma. Each state is a plain Dictionary with game, variant, seed, turn, status, moves and piece arrays. JSON round trips normalize integral floats at the provider boundary. Input never mutates committed state before action validation. Timed records use host elapsed time, not an internal wall-clock; provider exposes move count.

Rules:
- 3×3/4×4/5×5 sliding puzzle, one or sequential contiguous slides, odd/even parity. Seeded legal shuffle; constructive reverse certificate maintained during play. IDA* Manhattan on 3×3/4×4 bounded; if it exhausts budget, a legal certificate is still available and explicitly not claimed optimal.
- Klotski canonical 4×5 ten blocks and two seeded alternative arrangements, variable rectangle footprints, exact BFS with equivalent blocks canonicalized. One cell traversed = one move; canonical minimum 116 verified.
- English 33, European 37, triangular 15 peg boards. English center vacancy; European top-left vacancy coordinates (2,0), independently found and replayed 35-jump witness; triangle apex. Orthogonal square or three triangular axes. Goal one peg anywhere. Bounded DFS memoized; timeout unknown.
- Hanoi 3–8 disks, rigid rods, only smaller on larger, minimal recursion from arbitrary legal state to right rod. 7–255 moves from initial tower.
- Soma seven genuinely distinct irregular polycubes, only proper rotations (24 before deduplication), collision by integral occupied coordinates, cube plus shifted upper-layer stepped volume, exact-cover/MRV solver, supports arbitrary legal packing and removal, not a single hardcoded target solution.

The visual surface builds physical rounded and turned meshes with wood/metal materials, true lathed disk/peg apertures, UV number ink atlas, actual ray selection; no 2D board fallback. Tiles/blocks drag along legal axes, rings/pegs lift and animate, Soma supports placement drag, height choice, separate X/Y/Z quarter-turn knobs. Authoritative state always comes from provider. Foley reuses repository guard/foley/drawer_contact.ogg, button_1.ogg, repair_close.ogg, documented in guard RECORDINGS.md; no generated sounds.

Each book includes original Russian instructional chapters, source links, vector geometric diagrams, clickable exercise data and full solver-verified paths for all demonstrated variants.

Tests (Godot 4.8):
`godot --headless --path . -s tests/intellectual/mechanical/run.gd`
`godot --headless --path . -s tests/intellectual/mechanical/surface.gd`
`godot --headless --path . -s tests/intellectual/mechanical/teaching_trace.gd`
`CARD_CAPTURE_DIR=... godot --rendering-method gl_compatibility --audio-driver Dummy --path . -s tests/intellectual/mechanical/capture.gd`
Observed rule suite 2407/2407 (all 17 combinations), including exact solve path and all 7 proper polycube families; physical pointer/JSON suite 25/25. Graphical capture fixture compiled; actual screenshots require graphics runner (no X display in local workspace). Physical Android performance unmeasured; heavy solver should execute on host worker, not render thread.


Additional 30/30 edge checks verify impossible parity, line-slide accounting, illegal collisions and a second distinct cube assembly produced by proper rotation of the solution. Real ten-image Godot 4.8 Xorg/llvmpipe capture was reviewed; materials changed to nonperiodic directional wood grain, Peg top was rebuilt as a genuinely perforated mesh, Klotski gate cut out, Soma pieces spaced in a same-scale two-row tray with a volumetric goal guide.
