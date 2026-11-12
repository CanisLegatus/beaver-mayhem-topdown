# v0.6.0 — Faction Wars: The Living World

## Implementation

The original full-size world, art, actual log damage, rich patrol combat/pursuit, trading, interiors and physical investigation remain. New modules implement permanent faction/territory/economic data, constrained AI investment/war decisions, road-connected finite armies, physical/abstract battle authority, roster wounds/casualties, capture, three paid assault scales, physical forts and infrastructure, technology, reputation/trust, five expiring player agreement types, inter-faction ceasefires/threat alliances, observed intelligence/news, defense/repair contracts, achievements and unique Trump custody/escort/convoys. Death and the Roadster reward continue the same world.

The original v0.5.1 shooting fix is preserved and retested: player logs use canvas coordinates matching logical viewport clipping. New faction attribution follows reflected logs, so a reflected projectile can still hit the player. Both real mouse input and simulated Android twin-stick input create damaging physical logs.

Save format 2 synchronizes strategic soldiers and prior pursuit state, includes seeded RNG/time, and checks/flushes the temporary write before atomic rename. Structural/invariant validation occurs before session replacement. Version 1 loads with existing progress and new faction state; malformed and unknown versions leave the running game unchanged.

See [STRATEGY.md](STRATEGY.md) for actual mechanics and implementation boundaries. Historical releases and specifications are retained.

## Verification

`tools/check.sh` completed with exit 0: headless import and all **19 CLI suites** passed. Evidence and source hashes are retained in `docs/evidence/v06/`.

- 100 full-size investigation seeds retain valid addresses, real objects, connected witness/target roads and physical target evidence after all witnesses die.
- 100 full-size strategic seeds each advance 12,000 world seconds in 50-second steps. Schema, budgets, ownership, road routes, soldier uniqueness and deterministic save continuation pass. The final recorded run produced 537 resolved/active operations and 472 territory outcome records across the sample.
- Separate 86,400-world-second (24-hour) simulation passes bounded-history and world invariants.
- Original integrated game: 51/51; tactical combat: 40/40; pursuit: 54 checks passed. The wounded pursuit endurance fixture travels 16,226.86 units over 21 chunks in 120 game seconds, retains HP/identity, uses virtual presentation and awards zero unload loot.
- Physical faction fixtures verify marching, distinct 6+6 rosters, actual faction projectile damage, wounds across unload/reload, defeat by physical elimination, neutral patrols, fort collision/damage/repair, unique NPC delivery, moving convoy interception by real logs, persistent-world respawn, version-2 restoration, version-1 migration and corruption rejection.
- Full-size input capture route: 5,945 physics ticks / 99.083 game seconds, two actual guard kills, seven visited chunks, 75-second hold, territory changed. Fixture HP is elevated.
- Physical hunt visits witnesses/evidence and discovers the real target. Separate normal-health quest bot completes the comic/Roadster in 55.283 game seconds, 14 kills, 16 explored chunks, HP 13, one attempt on seed 42. This is one integration route, not human balance validation.
- Political/diplomacy/news/fort screenshots inspected; 540×960 Xvfb captures and native Radeon capture logs retained.

## Performance

An isolated 15-second native Compatibility stress fixture starts 64 mixed enemies, including four explicit Musk load instances, with bounded abilities, rain, lighting and rockets. This artificial load does not change the gameplay's unique population rule. Mesa AMD Radeon Graphics on Ryzen 7 5700U, native framebuffer 739×394 with a logical 540×960 viewport: HIGH wall-frame median **16.697 ms**, p95 **22.297 ms**, process p95 **13.936 ms**, physics p95 **23.540 ms**, engine FPS **60**; final fields 42, population 23, nodes 1300. Window dimensions reflect compositor layout; this is not a 1080p or phone measurement and p95 exceeds a sustained 60-FPS budget.

An earlier Xvfb/llvmpipe software stress observation, with concurrent QA work, reported median/p95 81.943/112.018 ms and FPS 10. It is explicitly not used as a controlled comparison to the native run. LOW on the same native framebuffer: median/p95 **16.644/22.114 ms**, process p95 **13.498 ms**, physics p95 **27.102 ms**, engine FPS **60**; final fields 37, population 24. These finite observations do not establish sustained 60 FPS. Build/publication results are recorded below.

## Scope and remaining limits

This is a compact integrated implementation, not every suggested mission/AI variant in the master document. Defense and repair are the implemented contract archetypes. Refugee/witness migration, relocation of documents, sabotage/supply-escort contracts, detailed logistics, fear scores and a rich inter-faction negotiation tree are not implemented. Strategic soldiers use a basic faction combat controller; original local engineers/Musk retain their existing special abilities. Fort damage has a persistent visible state, rather than per-board destruction. Escorting requires staying within the streamed area; long-distance physical formations and convoy traffic remain simple.

Tests distinguish pure simulation, controlled physical fixtures, high-HP traversal/capture bots and the separate normal-health quest playthrough. These are not human difficulty measurements. No Android device is connected. Poco X7 Pro startup, performance, thermal behavior and real touch ergonomics are unmeasured. Android is a debug-signed test APK with the existing package/signing identity, not a production-signed release. The 60 FPS target is not established; graphical measurements below identify software rendering explicitly.

## Builds and release

Linux x86_64 release export completed; the executable embeds its PCK. Independent 120-frame headless and native Radeon startup runs exit 0 without script errors. System libraries resolve. The archive contains the executable and launch instructions. The release template does not expose the editor's `--script` runner: an attempted external fixture was stopped without a result; exported-build input replay is not claimed. Source input/physical gameplay tests are the successful checks reported above.

Android export completed and `apksigner` verifies v2/v3 signatures. APK ZIP integrity passes; its only native libraries are `libc++_shared.so` and `libgodot_android.so`, both ARM64. Package `org.canislegatus.beavermayhem`, versionCode 9, versionName 0.6.0, minSdk 24, targetSdk 36. Certificate SHA-256 matches v0.5.1. `android:debuggable=true`; there is no INTERNET permission. This remains a debug/test APK. ADB lists no attached devices; device launch is untested.

Release files:

- `beaver-mayhem-v0.6.0-arm64.apk` — SHA-256 `9c3a45a64a01e17f8706f8fe28901851e70deb3ec250152909460ade1801185c`
- `beaver-mayhem-v0.6.0-linux-x86_64.tar.gz` — SHA-256 `da50bd561e236e3f4663f31a60034244a3d6f632b0334d712e94389be6dfc48d`

`SHA256SUMS-v0.6.0.txt` also covers the attached report. New release: [v0.6.0 — Faction Wars: The Living World](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.6.0). Publication/tag/remote artifact verification is recorded in `docs/evidence/v06/release-receipt.json` after upload. Prior releases are retained.

Publication verified at 2026-11-12T22:25:14.849562+00:00. Release published at 2026-11-12T22:21:35Z; tag commit `01d8e1c4a7ed74f66f364b8e60a387a4c79aa6e6`. All four uploaded asset sizes and GitHub SHA-256 digests match local files. Prior releases v0.1.0 through v0.5.1 remain available. The attached report/checksum are immutable preparation artifacts; this paragraph and the receipt record the subsequent publication verification.
