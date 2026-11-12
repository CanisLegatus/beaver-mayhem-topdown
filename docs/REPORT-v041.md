# Beaver Mayhem v0.4.1 — Squad awareness correction

Published 2026-11-12T19:12:29Z; all three GitHub assets match local size and SHA-256. Receipt: `evidence/v041/release-receipt.json`.

Release: [v0.4.1](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.4.1). Prior release reports and binaries remain preserved; v0.4.0 report is `REPORT-v04.md`.

## Changes

Sighting, damage and swept projectile near-misses now share contact only within the affected squad. Neighboring squads require their own detection; they no longer inherit contact or access to the recorded player trail via another squad's alarm. Persistent identity, health, transport and the confirmed pursuers' existing bounded trail mechanic remain.

Friendly projectile motion uses the actual viewport canvas transform to account for camera zoom, smoothing, limits and window size. Movement/collision/near-miss checks stop at the camera boundary, and the projectile is deleted in that same physics step. A projectile already outside the view is deleted before these checks. The boundary uses the projectile center. Trading, quest, comic and Roadster finale are preserved.

## Checks and builds

`tools/check.sh` completed successfully before Android export: headless editor import and all thirteen CLI suites. Tactical 40/40, pursuit 54/54, integrated 51/51. New regression assertions cover isolated neighbor awareness/contact, distant same-squad contact, damage isolation, camera-edge deletion and no collision/alarm farther along the clipped-away trajectory. The tactical fixture resets camera smoothing after its player teleport.

Endurance: 120 simulated seconds, 23,816.64 world units, 22 visited chunks, virtualization observed, at most 64 active enemies and two pursuit cars; lifecycle invariants passed. Final input-driven normal-health quest bot won on seed 66 on its second attempt in 64.633 simulated seconds, HP 59, 23 kills, ten explored chunks. Failed attempts are retained in the log; this is integration coverage, not a guarantee of success on every seed.

Android: signed debug ARM64 APK, `org.canislegatus.beavermayhem`, version 0.4.1/code 6, min SDK 24. ZIP integrity and v2/v3 signatures pass; certificate matches v0.4.0. No runtime permissions; development/source-art payload excluded. Linux: x86_64 embedded-data release executable, headless and graphical startup checks of 600 frames each completed without script/Godot errors. Archive includes executable, instructions and game/Godot/third-party notices. SHA-256 and actual QA logs are in `evidence/v041/`.

## Limitations

No Android device is connected. Physical installation/update, touch ergonomics, audio/suspend behavior and phone FPS/thermals remain untested. The graphical Linux check is startup coverage, not a new visual gameplay review or performance benchmark. Fixed-FPS tests are not device performance measurements. Generated-world coverage is finite. APKs, archives and signing keys are excluded from Git; only source, documentation and QA evidence are committed.
