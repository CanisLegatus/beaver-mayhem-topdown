# Beaver Mayhem v0.9.0 — Living World Intelligence

## Delivery

Godot 4.7.2, GDScript, Compatibility renderer. Offline signed ARM64 **release** APK, package `org.canislegatus.beavermayhem`, versionName `0.9.0`, versionCode `14`. The v0.8 signing certificate is retained. APK verification confirms ARM64-only native libraries, no Internet permission, a non-debuggable manifest, valid signing and 16-KiB native-library alignment. The release also includes a Linux x86_64 ZIP.

- [GitHub Release](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.9.0)
- [Android APK](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/download/v0.9.0/beaver-mayhem-v0.9.0-arm64.apk)
- [Linux ZIP](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/download/v0.9.0/beaver-mayhem-v0.9.0-linux-x86_64.zip)
- [SHA-256 checksums](../SHA256SUMS-v0.9.0.txt)
- [Artifact metadata](evidence/v090/artifact.json), [asset verification](evidence/v090/assets.json), and [validation logs](evidence/v090/).

Publication and the authenticated APK re-download are verified in [publication.json](evidence/v090/publication.json). All three GitHub asset sizes/digests match local artifacts; the downloaded APK and checksum file match exactly. This repository is private: download links require an authorized GitHub login. Earlier releases, tags, reports and signing identity are preserved. Binaries, build caches and signing keys are excluded from Git.

## Implemented behavior

Faction memory now owns suspicion, hostility, active enforcement deadlines and a guard-ID lease. Province records retain local permits. Only an actual guard with line of sight claims a warning, sprints to interaction range and opens the existing dialogue; one guard then escorts the player without blocking the exit. The original deadline survives same-faction province changes and replacement of a dead/unloaded guard. Compliant departure ends enforcement while suspicion remains and decays. The warning panel displays a live countdown. Attacking a soldier or fleet vehicle records the actual attacked faction even when it is visiting another owner's province.

Target selection no longer requires permission to cross a border. Guards can hold their legal movement boundary while shooting a visible hostile target within weapon range. Projectiles, including missiles, respect real cover; a finite last-position search returns to patrol.

Persistent residents are generated before streaming, with stable IDs, faction, home/workplace references and offset schedules. Houses/workplaces can be shared, unavailable homes are reassigned, and chunk reloads do not create a new population. Residents work, go home, walk through accessible friendly territory and flee local gunfire. Occupation preserves local home/work routines without forcing evacuation; excursions still respect access. Sellers must physically be at their workplace during working hours. Missing sellers cannot trade through a stale panel or building trigger. Existing witness/refugee identities and physical evidence remain.

Traffic uses a local spatial index rather than global all-pairs checks. Pedestrians keep a chosen shoulder, wait for a vehicle stream and resume their task; drivers brake/stop for people and use bounded recovery. Shoulders are outside both lanes. Six fleet classes have individually enlarged bodies/sprites; Roadster presentation is enlarged as well. Roads, bay markings and navigation match the new dimensions. Stationary fleet footprints participate in route planning, so pedestrians do not repeatedly walk into parked cars.

Taverns sell carried full healing and running tonics; workshops sell permanent maximum-HP armor and automatic Resurrection; armories retain the existing damage/rate upgrades. Purchases enforce separate limits, actual currency and service availability before charging money. A lethal event consumes one Resurrection, suspends normal death/control for five seconds and restores 50% maximum HP. Temporary boosts/slows/confusion compose with existing movement and expire without permanently changing faction or base speed.

Three unique leader records exist independently of dispatch rosters: the original Musk, ancient mega-beaver and Raskolnikov. Original Musk IDs, wounds, position, cooldowns and ability counters migrate; dead leaders do not regenerate. Leaders travel through their own territory, stay out of offensive armies/transports and defend the chunk where they currently are. Local defenses share battle admission/ticket budgets; abstract resolution respects physical authority. Elder abilities include blue-fire projectiles/trails, telegraphed seismic strikes and animated movement underground. Raskolnikov uses a giant axe, slowing depression and radial repentance books with reversible target confusion. Attacks use finite cooldowns, windups, collisions, hazard budgets and owner-death cleanup.

Faction ground/roads, buildings, residents, decorations and parking infrastructure use generated artwork. Captured provinces convert from their perimeter inward in bounded persistent batches. Recapture transitions from the current partial appearance; collision geometry and infrastructure remain intact. The HUD, inventory/shop/status panels and four-character menu illustration are integrated with Android twin-stick controls and aspect-preserving panels.

The 16×16 world, 800-unit chunks, 25 full 3×3 provinces, neutral frontier, central HQs, live map, fleets, operations, supply, contracts, investigation, comics and Roadster remain. Format 4 stores optional new fields, writes atomically and retains v1/v2/v3 migration and first-overwrite backups. The old Linux user-data directory is retained while the visible window title/menu show the new version.

## Validation actually performed

The complete 24-suite `tools/check.sh` run passed after implementation. Focused living-world/physical/traffic reruns cover the final migration, countdown, occupation and faction-attribution fixes. Full logs are retained rather than treating import/export as gameplay evidence.

- Persistent model checks: faction warning memory/deadlines, compliant exit, replacement guard, quiet expiry, independent factions, civilian references/schedules/services, destroyed-home reassignment, partial conversion/recapture, unique leader travel/death and legacy Musk adoption. Seed 42 contains 818 persistent people; the generation suites also cover 100 seeds.
- Physical integration: actual sellers and catalogs, exact charges/limits, usable healing/boost expiry, armor and existing upgrades, repeated lethal events, save/load during Resurrection, ordinary death, a real cross-border projectile hit, guard approach/dialogue/escort, live countdown, all new boss attack types, reversible statuses and imported artwork.
- Traffic: one truck, multiple pedestrians, consecutive cars and opposing lanes at a crossroads complete safely without permanent blockage; driver-stop/stable-shoulder/resume assertions and parked-vehicle routing are exercised. Physical fleet regressions cover parking exit, opposing vehicles/pedestrians, actual wounds/passenger IDs, custody, leases, destruction/return and v1/v2/v3 save migration.
- Regression evidence includes investigation 17/17, main physical checks 52/52, tactical 40/40, pursuit 54/54, 96 streaming visits, 120 simulated seconds of pursuit, 100-seed geometry/strategy validation and a 24-hour strategic state run with no invariant errors.
- The normal-health input bot completed the real hunt/comic/Roadster flow on seed 42 in 75.85 simulated seconds, with 8 kills and 70 HP. A separate controlled capture fixture defeated two defenders and held the actual capture point, completing at 255.98 simulated seconds. These are scripted scenarios, not human difficulty or touchscreen assessments.
- The exported Linux binary launches headlessly and graphically (exit 0); its actual main menu was captured and inspected. The release template does not expose external `--script`, so no packed-binary input replay is claimed. Source-based gameplay suites use the same engine/version and game scripts.
- The APK passes `apksigner`, `aapt`, alignment and ZIP/payload checks. All 48 new prepared textures match their imported payload hashes; new compiled modules are packed, while original source atlases, tests, docs and keys are absent.

## Profiling and limitations

Long graphical profiling was interrupted by host shutdown. The completed isolated replacement is a **12.02-second** 540×960 Xvfb/llvmpipe Compatibility workload, with eight forced camera/streaming changes, scripted firing/alarms and elevated player/boss HP. It is a short stress sample, not a long stability or mobile benchmark. No parallel test workload ran during the recorded sample. Audio is Dummy; explicit audio teardown avoids the driver's exit-only retained-resource diagnostics in this harness.

Recorded: 352 frames; wall-frame median **33.265 ms**, p95 **58.438 ms**; engine physics-monitor p95 **11.657 ms**, process-monitor p95 **171.807 ms**. Coarse engine monitors include forced synchronous streaming; the wall-frame values describe the observed renderer cadence. Peaks: 12 enemy actors, 3 physical vehicles, 2,736 nodes, 670 draw calls, 8 collision pairs and 4 projectiles. End static-memory monitor: 64,744,184 bytes. State validation returned `[]`.

The rendered sample preceded the final faction-attribution and local-occupation fixes; focused gameplay reruns cover those fixes, and they were not reprofiled.

These software-rendered measurements do **not** meet a 16.67-ms frame budget and do not establish phone FPS. Poco X7 Pro installation, sustained FPS, heat, GPU memory, touch ergonomics and battery use remain unverified because no Android device is connected. A longer rendered stability run remains incomplete because of the host shutdowns; the 120-second profile remains available for a stable machine.

Traffic and civilian schedules are bounded lightweight simulations, not a formal proof against every possible map-wide traffic jam. Newly migrated invalid presentation positions are repaired onto accessible local navigation cells. New boss action animation combines generated sprites with procedural windup/movement/effect animation rather than an extensive directional frame library.

Forced native Linux shutdown under Dummy audio can report two retained music/rain resources. This occurs at process exit; no world-ID or streaming-entity accumulation was found in the gameplay checks. This noncritical diagnostic is recorded in the native smoke log, not hidden as a clean shutdown claim.

No known feature block from the implementation scope is intentionally left as a placeholder. The outstanding validation requirements are physical-device installation/play/performance and longer graphical endurance; they are not claimed complete.
