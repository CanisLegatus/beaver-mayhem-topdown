# v0.8.0 work log

Authority: instruct-v08.md; user confirms tests after implementation, 2026-11-14.

Baseline: main 62955a8, v0.7.2/versionCode 12. Existing instruction files were moved by the user into old-instruct; preserve them. Existing release metadata read using gh. No tests or profiling run before implementation, per latest user instruction. Baseline source: temporary operation vehicles; 64 actor global cap; streamed guards; save format 3; original road width 88.

Implementation sequence: shared balance/road/parking model; permanent fleet and operation integration; local battle tickets and LOD; guard memory/territorial pursuit and avoidance; ImageGen assets; save migration/UI; post-implementation tests/profiling; signed export/payload inspection/publication.

Post-implementation corrections: preserved old suite intent while replacing obsolete per-chunk/free-vehicle fixtures; corrected road-compatible mansion/door geometry, capture roster authority, allied reinforcement faction grouping, local hostile-guard projectiles, leased pursuit restoration and legacy escort overflow. Custody return/destruction is tied to its active target vehicle ID so an empty returning truck cannot move Trump. Replaced the remaining event-only betrayal car/free soldiers with an actual reinforcement/assault request. Added an actual collision-walled 88-unit opposing-pedestrian scenario.

Verification: complete check script now has 21 suites; retained evidence is under docs/evidence/v080. Separate rendered 120-second Linux workload completed on llvmpipe: median 35.983 ms, p95 48.616 ms, physics p95 9.159 ms, state errors []. Original v0.7.2 source was profiled after implementation (median 37.905 ms / p95 51.395 ms), with differing actual vehicle/combat populations and shutdown resource diagnostics. This comparison does not establish phone performance. The interrupted incomplete profile was replaced by a confirmed complete run.

Android export: v0.8.0 / code 13, 50,837,560 bytes, ARM64-only, Android API 24 minimum, no Internet permission. apksigner matches the v0.7.2 certificate exactly; zipalign 4-byte and 16-KiB native-library checks pass. All six packed vehicle texture hashes match current imported resources; new fleet/ticket/security/balance/vehicle/event scripts are present. Source artwork, tests, docs and signing keys are absent from the APK. No connected Android device; no phone installation, FPS or heat claim.

Publication completed: GitHub Release v0.8.0, source tag 7c8848dd1b5ce7c6464a2d48d1ef9bf6230d4339. Both APK and SHA256SUMS are uploaded. Downloaded the published 50,837,560-byte APK and checksum file; bytes match the local artifacts and GitHub asset digest. Previous releases remain. Receipt: docs/evidence/v080/publication.json.
