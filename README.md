# Beaver Mayhem — Wheels of War (v0.8.0)

Offline Godot 4.7.2 / GDScript / Compatibility action and strategy sandbox. Android ARM64 **debug/test APK**, versionCode **13**, package `org.canislegatus.beavermayhem`; existing signing identity retained. No runtime Internet permission or LLM dependency.

[Download v0.8.0](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.8.0) · [APK](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/download/v0.8.0/beaver-mayhem-v0.8.0-arm64.apk) · [Technical report](docs/REPORT-v080.md) · [SHA-256](SHA256SUMS-v0.8.0.txt)

Install the APK on Android 7.0+ ARM64, allowing installation from the browser/file manager. It can update previous builds with the same package and certificate. Keep your existing app data: saves v1–v3 migrate to format 4, with a backup before the first overwrite. This is a debug/test build; physical installation, FPS and heat on Poco X7 Pro have not been measured.

## Play

Move with WASD/left touch stick, aim/fire with mouse/right touch stick, interact with **E / TALK**. **M / MAP** opens the live world map; **F / FACTIONS** opens command. Both keep strategic time running. Visit witnesses and physical evidence, trade for weapon upgrades, find Trump, and continue after the comic/Roadster reward. Death preserves world progress and costs half your carried cash.

The full 16×16 world uses 800-unit chunks, 25 complete 3×3 provinces and an accessible neutral outer row/column. Every province has one central HQ computer and three physical parking bays. Residents tour their own provincial streets, flee nearby shooting temporarily, and retain their identities; merchants remain at service posts.

## Wheels of War

- Six distinct ImageGen vehicles: Tesla Semi/Cybertruck, two industrial lumberjack trucks, and two timber-built beaver vehicles. Each province starts with one supply truck and two infantry transports. Fleet vehicles are persistent, damageable assets, purchased with faction cash, wood and industry; destroyed assets need funded replacements.
- Only existing available vehicles dispatch troops or supplies. Soldiers retain real IDs and wounds; infantry seating is 4/8/6 by faction. Surviving vehicles return to their home bays. Interception loses cargo and leaves surviving passengers wounded at the wreck, walking toward their destination.
- Local battle tickets count enrolled living soldiers. Confirmed deaths deduct once; reinforcements add tickets only after actual arrival. Physical battle budgets are 12 soldiers per side, 24 per battle, 40 globally; reserve waves are bounded.
- Defense requests begin after 30 seconds. Eligible friendly/allied provinces need road access, actual spare transport and sufficient reserves; donors retain at least 25% of normal strength.
- Guards warn, negotiate, accept paid temporary local passage, remember intrusions and attacks, and stop unauthorized pursuit at hostile borders. Military operations and access treaties retain their intended crossings.
- Roads have opposing lanes; local yielding, recovery and shared pedestrian avoidance reduce head-on deadlocks. The beaver faces actual movement while weapon aim remains independent for twin-stick controls.
- Near physics, reduced-rate medium AI and distant strategic simulation share authoritative records. Unloaded soldiers and cars continue to exist; physical battles suspend mathematical casualties.

## Develop and verify

```sh
GODOT_BIN=/path/to/godot tools/check.sh
xvfb-run -a /path/to/godot --path . --max-fps 60 --script tests/war_profile.gd
/path/to/godot --headless --path . --export-debug Android builds/beaver-mayhem-v0.8.0-arm64.apk
```

The check script imports resources and runs automated state, input, physical, migration, investigation, navigation and scripted playthrough suites. See the report for actual release evidence and fixture limitations. Linux software rendering is not a phone benchmark or a 60 FPS guarantee. All earlier releases and their historical test/no-test reports remain available. Source MIT; generated artwork provenance is in [ASSETS](docs/ASSETS.md).
