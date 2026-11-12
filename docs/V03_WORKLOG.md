# v0.3 work log — 2026-11-12

- Read v0.3 and previous directives, existing architecture and source. Baseline v0.2 import and all six prior CLI suites passed before editing.
- Separated reusable tactics, impulse/collision handling, abilities, field-object registry and lifecycle from the existing character/game loop.
- Added heavy weapon and real impulse transfer; preserved finite rockets, touch routing, transactions and quest/finale.
- Added seeded flanks, separation/evasion, reflected team-changing logs, warned charge and recovery, attack trajectory tests, engineer fan/deployables and Musk support/orbital abilities.
- Built original deterministic Pillow assets and synthesized audio. Inspected actual viewport captures rather than accepting file existence as visual QA.
- Replaced per-chunk edge blends with continuous world-space color/UV terrain. Replaced small noisy regions with coherent warped regions; measured 3.60× characteristic linear size against the previous generator.
- Added five footprints, courtyard mansions, partial room dividers, thematic furniture and neutral residents. Real seeded QA found blocked raster doors and disconnected floor cells. Added reserved entrances, connected-component checking and local collision/presentation repair; compact narrow-wing furnishings preserve furniture and clearance together.
- Increased encounters with finite population/deployable/hazard/reinforcement budgets. First stress run was about 46 FPS; merged wall colliders and cached steering/separation brought the test back to 60 FPS on this desktop. No phone measurement inferred.
- Enhanced the input bot with trajectory prediction, warning evasion, lead aiming and normal paid healing. The final observed quest run used seed 1, one attempt, 89.383 simulated seconds, HP 59, 48 kills and ten explored areas. It used normal input/collision/interaction and the actual comic/Roadster ending.
- Visual review exposed two vehicles overlapping at the crossroads and staged capture death. Offset landing sites/staggered approaches now have a real body-overlap regression check; staged captures stand off the road and assert scene state before saving finale/reinforcement frames.
- Completed nine-suite check.sh, additional 40-check tactical suite, 100 world data seeds, 25 actual interior seed samples, 96 streaming revisits, graphical capture and desktop stress. Logs and images are preserved in docs/evidence/v03/.
- Exported Android ARM64 with versionCode 3; verified its same package/certificate as v0.2, native ABI, absent permissions and excluded development resources. Exported a standalone Linux x86_64 binary using the matching 4.7.2 template with embedded game data and Godot/third-party notices.

Phone installation, touch ergonomics, audio/device suspend behavior and POCO X7 Pro thermal/FPS testing require a physical device. Linux captures/performance fixtures and bots cannot establish those outcomes.

Published GitHub v0.3.0 at 08:51:50 UTC. Server SHA-256 digests and sizes match all four local release assets. Earlier v0.1.0/v0.2.0 releases remain present. APKs and signing keys remain outside Git.
