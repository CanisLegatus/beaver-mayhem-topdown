# Fixed World ×30 preview (standalone)
The retail app, World ×10, and their save slots are not release targets. Never point a stable tag or main branch here.

## Candidate build
Push the approved candidate to `experiment/world-30x`. Its build workflow runs Godot 4.7.2 (pinned SHA-256 for engine + templates), Android 35, JDK 17, NDK 28.2, ARM64. It works in a clean git archive: produces `assets/world30/world.bmw` offline, benchmarks against the **source of the distributed ×10 APK**, verifies the save and transit paths, exports the exact world tested and packages both chess/Go engines. No travel debugger or bake script should be present in the APK.

The world pack is an ordinary Android asset stored without outer ZIP compression; internally compressed pages remain independently seekable. Size, SHA-256, branch, signature and 16 KiB package alignment are checked. The package ID is `org.canislegatus.beavermayhem.world30`. A fresh test signing certificate is used for each distinct build, so installing another build of this preview may require uninstalling *that preview* (which clears its local saves). This does not touch the ordinary game or World ×10.

## Perf evidence
`QA-10.json` / `QA-30.json` measure the same real main scene, menu button, full roulette and first player movement, fresh Linux headless process, seed 60. The clock includes engine startup, asset reads and the same user-flow animation; no physical GPU or OS disk cache flush is implied. Records RSS and process peak up to that first movement, not frame rate. A slower candidate or startup peak >110% of ×10 fails the build.

## Explicit promotion
After review of the exact green Actions candidate, create lightweight tag `v0.21.0-world30x-preview.1` on that full SHA. This is the approval action, not an instruction to rebuild. Do not tag earlier. The tag workflow verifies the branch has not advanced; the latest matching source build must have succeeded, on the right branch and workflow. It checks every artifact hash, creates a draft prerelease with a direct ARM64 APK, validates uploaded asset digests/sizes, rechecks both refs, then publishes. On inconsistency, keep any partial draft unpublished. Do not move or overwrite an existing tag.
