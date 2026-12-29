# Logic surface frame-cost profiling

Measured actual Surface.show_view in an isolated copy using root's identical profile_games.gd harness before and after the rendering-only changes. Command: Godot 4.8 headless, --group=logic --n=40 --frames=60. 40 alternating authoritatively validated state pairs and 40 identical view refreshes each. Times are milliseconds of synchronous view-refresh wall time, NOT Android GPU time or device FPS. The cloud was shared and concurrent load differed between runs; isolated direct cost measurements show the trend but external-scheduling tails remain possible.

| Game/variant | Changed P50/P95/P99 before | After | Unchanged P50/P95/P99 before | After | Nodes before→after |
|---|---:|---:|---:|---:|---:|
| mastermind/code6 | 3.718/5.425/13.558 | 0.238/0.484/0.809 | 4.011/10.777/12.236 | 0.036/0.129/1.072 | 258→336 |
| lights_out/7x7 | 6.074/13.425/35.902 | 0.498/1.676/2.715 | 12.178/22.508/29.096 | 0.161/0.961/1.249 | 119→119 |
| sprouts/normal | 1.238/5.333/6.178 | 0.241/0.735/1.166 | 1.227/3.178/5.653 | 0.075/0.17/0.271 | 32→36 |
| ricochet/12x12 | 7.0/29.535/44.774 | 0.16/0.465/1.021 | 9.687/39.239/48.194 | 0.041/0.315/1.275 | 241→241 |
| einstein/hard | 1.843/2.34/2.606 | 0.328/0.446/1.77 | 1.918/3.651/4.37 | 0.059/0.177/4.336 | 89→114 |

Implementation: unchanged observations skipped, stable physical node identities, cached authored mesh resources/materials, only changed light caps/pegs/robot positions and labels/printed clues/ink geometry updated. Robot tween retarget uses actual current position and cancels previous motion. Focus transitions cancel outstanding transient gestures without rewriting saved rules. Mastermind preallocates hidden code pegs for the mounted variant (78 extra hidden nodes in code6); Einstein preallocates 25 hidden value tiles for the mounted hard grid; no per-move growth. Sprouts keeps previously drawn paths, hiding them if a historical view is shown. The test validates these object identities and count bounds.

Surface pool QA: 4,035 assertions green; 33 headless physical interaction assertions; real graphical capture via Xorg/TCP Mesa llvmpipe 43 assertions. Before vs after actual captured 1280×720 PNGs for all five games: exact pixel equality for every image (mean absolute channel difference 0.0000; no changed pixels). No render resolution, model detail, lighting, texture quality, sound or rules reductions. No claims of physical Android frame pacing.

Commands:
- godot --headless --path . --script tests/intellectual/logic/surface_pool.gd
- godot --headless --path . --script tests/intellectual/shared/profile_games.gd -- --group=logic --n=40 --frames=60
- godot --rendering-method gl_compatibility --resolution 1280x720 --path . --script tests/intellectual/logic/capture.gd -- /tmp/output (graphical display needed).
