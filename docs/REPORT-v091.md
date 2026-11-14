# v0.9.1 — playtest corrections

The patch addresses the eight reported playtest issues, predictive throws, and menu cheats. Android versionCode is 15; save format remains 4 with optional new fields. Existing save migration/backups and signing identity are retained.

## Changes

1. Physical impulses no longer accumulate into cached AI locomotion every frame. Log knockback uses class mass, a 320-unit impulse cap and independent damping.
2. Civilian home assignments select residential buildings, with separate interior slots. Work and vendor service points are indoors; existing saved residents walk to their updated destinations.
3. Emergency traffic avoidance applies to combatants as well as residents and the keeper. It sorts threats, checks all approaching vehicles, finds a reachable refuge and runs there; drivers retain braking and bounded reversing.
4. Live map and command panels keep nearby physics, NPCs, projectiles and battle authority running while suppressing player input.
5. Battle admission leaves visible reserves in the world. Completed operations transfer original survivor records, and fleet loading waits for soldiers to approach a boarding point. Blocked exits retry unloading.
6. Streaming restores actual saved coordinates without off-camera relocation; motion snapshots include movement, impulse, attack/charge/dash timers and navigation. Persistent rosters retain soldier IDs and wounds across travel and battle completion. Distant walking and combat phases advance rather than resetting on presentation changes.
7. Provincial lumberjacks can start their charge through the strategic combat motor; its phases advance every physics frame.
8. Each class has centralized patrol/combat/sprint/dodge speeds. Engineer running speed is below the player's; its short dodge expires independently of AI update cadence.
9. Throws solve interception from observed target velocity and windup delay, include bounded angular error and aimed/short/long variants, and land at finite planned distances. Released ordinary shots do not home; Musk retains finite rocket guidance.
10. Main/pause menus expose Test Options: toggle immortality and set cash to $1,000,000. Defaults remain off; options are saved. The existing HUD displays a GOD indicator when enabled.

## Verification scope

Only necessary focused checks are selected: the new v0.9.1 regressions, four traffic integration scenarios, GDScript compilation and APK metadata/signing/archive/hash validation. No full suite, endurance test, benchmark or physical Android/device check is claimed. Full v0.9.0 test and profiling reports remain historical evidence for that release alone.

The isolated release source passes **31 focused regression assertions** and **four traffic scenarios**; both logs are under `docs/evidence/v091/`. Compilation/export succeeded without GDScript errors. Main menu and Test Options captures were visually inspected; a text/button overlap was fixed before the final export. The rendered Dummy-audio capture reports the known forced-shutdown diagnostic (4 ObjectDB instances / 2 retained resources); this is not counted as a clean shutdown check. Parallel HUD changes remain preserved in the shared workspace and excluded from this APK.

The signed release APK is 56,411,031 bytes. SHA-256: `36ce5df16ead2d624695bf0ab734d9037bfadfe68cf346e9b89ac38f176648d8`. Android metadata confirms `org.canislegatus.beavermayhem`, version 0.9.1/code 15, ARM64 only, no Internet permission. ZIP integrity, 16 KB alignment and apksigner verification pass. Certificate SHA-256 matches v0.9.0: `e4d1bfe409ce48efb1858dbe372dd256088f22c851e038e70701f330782e35c7`; the historical signing identity is preserved. Code was exported from clean isolated commit `c9e3e63`; subsequent report-only commits do not alter the APK source.

Phone performance, thermal behavior, touch controls on hardware and long-running balance remain unverified for this patch. This is a targeted automated correction release, not a guarantee that every possible traffic/war arrangement is covered. No physical Android device was connected. GitHub upload/download verification is recorded separately in the publication receipt.
