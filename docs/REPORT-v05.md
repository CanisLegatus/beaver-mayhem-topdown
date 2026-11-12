# Beaver Mayhem v0.5.0 — The Hunt for Trump

Published 2026-11-12T20:29:25Z as [v0.5.0](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.5.0). All four uploaded assets match local size and SHA-256; the tag resolves to 60020df789dd2b6f7b5354841e28be8156618ca0. Previous six releases were verified present. Receipt: [release-receipt.json](evidence/v05/release-receipt.json).

## Implemented

The existing game now has deterministic named 2×2 districts, road/lot signs and four geographic atlas sheets with static roads, river and buildings. Player positions, live NPC/quest markers and automatic navigation are absent. Seven main procedural witnesses and existing residents retain identity, dialogue history and important consequences. Offline topic dialogues, roadside physical papers and a scrollable learned-fact journal support investigation. Links and ordinary outcomes change with seed. Multiple pre-existing paper sources reveal the real physical Trump location even after witness death or escape; the original trading, quest interaction, comic and Roadster finale remain.

Betrayal calls a delayed road-routed Cybertruck with three persistent passengers. Defeat and escape update caller/event state and preserve alternative leads. Configurable 1–3 / 4–7 / 8–12 group budgets and lower encounter frequency leave quieter travel; squad-only awareness, virtual pursuit, finite transport and Musk combat remain. Save/load uses a versioned atomic local file and restores player/upgrades, NPC/evidence memory, groups, transport, shots and fields.

## Weapon diagnosis

The baseline bare-click path already created a log. Reproducible defects were found in event/global-pointer coordinate disagreement and gameplay events consumed by GUI propagation. Input now routes before GUI propagation with explicit HUD exclusions; mouse aim uses captured event coordinates transformed to world space. The viewport fixture verifies a moving log damages an enemy, two-finger movement/fire and shooting after atlas, journal and dialogue. The user's original total failure was not reproduced on a physical phone; no phone-specific root cause is claimed.

## Actual checks

`tools/check.sh`: successful headless editor import and sixteen CLI suites. Integrated 51/51; tactical 40/40; pursuit 54/54; investigation 16/16 with 100-seed reference/topology/determinism/redundancy checks. Critical cases include all witnesses dead, ambush escape, safe rejection of unknown save versions and direct discovery without a mandatory dialogue chain. The separate betrayal test confirms actual road travel and three-passenger disembarkation.

The input-driven hunt fixture physically visits two witnesses, experiences betrayal, travels to paper evidence and finds Trump. It uses extra HP to isolate traversal. The preserved original quest bot also wins on seed 42 with starting HP 75, ending HP 75, 16 kills, 14 explored chunks and 42.783 simulated seconds. These fixtures do not establish human difficulty or success on every seed.

Streaming visits 96 cells, stays at nine loaded chunks and at most 26 active enemies in that route. Pursuit endurance covers 120 simulated seconds and 27,088.66 units over 21 chunks, observes virtualization and maintains identity/reward/capacity invariants with at most 34 active enemies and two cars. World/interior and region checks pass. Actual Godot captures were reviewed; seven images are preserved.

## Performance

Isolated Linux graphical stress on Mesa AMD Radeon Graphics / Compatibility, 64 initial live enemies with bounded abilities/rain/shadows/projectiles: wall-frame median 16.632 ms, p95 21.584 ms; process p95 13.260 ms; physics p95 26.721 ms; engine FPS 60. Final fixture population 55, fields 57, nodes 1452. This is a finite desktop observation, not a stable-60 guarantee or phone measurement.

## Builds

Android: `beaver-mayhem-v0.5.0-arm64.apk`, debug/test signed, package org.canislegatus.beavermayhem, version 0.5.0 / code 7, ARM64 only, min SDK 24, target 36. ZIP integrity and v2/v3 signatures pass. Certificate SHA-256 matches v0.4.1. No runtime permissions. Debug signing is explicitly not a production release-signing claim.

Linux: `beaver-mayhem-v0.5.0-linux-x86_64.tar.gz`, containing the embedded-data executable, run instructions and game/Godot/third-party notices. Headless and graphical 180-frame startup checks pass. SHA-256 manifest and final validation logs are preserved in evidence/v05. APKs, archives and signing keys are not committed.

## Limits

No Android device or emulator was connected. Installation/update, physical touch, suspend/audio, thermals, battery and Poco X7 Pro FPS are unmeasured. Main witnesses use fixed homes; generic civilian routines remain simple. The investigation is a bounded procedural graph and offline templates, not unlimited narrative generation. Population/road limits can defer support and reduce deployed encounter counts. Save v1 is a local trusted-file format with required/link validation, not exhaustive corruption recovery; no undocumented old-save migration is claimed. Transient animation/navigation phases resume from reconstructed actor states rather than an exact frame replay. Historical releases and source specifications are retained.
