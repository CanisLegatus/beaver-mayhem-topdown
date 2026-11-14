# v0.8.0 work log

Authority: instruct-v08.md; user confirms tests after implementation, 2026-11-14.

Baseline: main 62955a8, v0.7.2/versionCode 12. Existing instruction files were moved by the user into old-instruct; preserve them. Existing release metadata read using gh. No tests or profiling run before implementation, per latest user instruction. Baseline source: temporary operation vehicles; 64 actor global cap; streamed guards; save format 3; original road width 88.

Implementation sequence: shared balance/road/parking model; permanent fleet and operation integration; local battle tickets and LOD; guard memory/territorial pursuit and avoidance; ImageGen assets; save migration/UI; post-implementation tests/profiling; signed export/payload inspection/publication.
