# Beaver Mayhem — Living Provinces (v0.7.2)

Offline Godot 4.7.2 / GDScript / Compatibility action sandbox. Android ARM64 debug/test APK, versionCode 12. **This update was built without tests at the user's explicit request.** Successful compilation/export does not establish gameplay correctness or phone reliability.

The full 16x16 world remains. Capture 25 provinces of exactly 3x3 chunks; each has a physical headquarters and computer in the central chunk. The final outer row/column remain accessible neutral wilderness. A province capture changes ownership of all nine chunks.

**M / MAP** opens a live map with complete real-time information: owner, armies, roaming guards, HQs, player, witnesses, evidence and Trump. Red areas show battle deadlines: reach the province in time to fight physically; unattended battles resolve automatically. **Strategic time continues while the live map/command panels are open.** The news feed reports actual ownership changes.

Beaver provinces have beaver soldiers using protagonist artwork and logs; redneck provinces have lumberjacks; SpaceX has engineers and one Musk. Troops tour both street arms across all nine chunks and respond to local attacks. After 30 seconds, up to two other friendly provinces dispatch trucks with 50–75% of their available garrison, while keeping at least 25% of their normal capacity. Donors can be distant; a friendly/access road route is required. Passengers retain IDs and wounds, disembark at the province edge and run to the fight. Approach the computer and press **E / TALK** for faction treasury, income/upkeep, supplies, technology, construction, military contracts and province actions. **F / FACTIONS** opens the same command interface remotely.

The update adds supply routes/trucks, defensive reinforcements, fort wall-section damage/repair, construction protection, sabotage, supply escort and displaced-witness contracts. Occupation no longer evacuates civilians. Residents walk the streets of their own province, flee nearby gunfire temporarily and resume their walk after it stops. Existing refugee identities, archives and forwarding papers from older saves remain. Custody raids/convoy interception preserve the unique target. Diplomacy includes fear, negotiated fees and timed terms. Existing investigation, trade, comic, Roadster and persistent-world death remain.

Save format 3 includes province/logistics/refugee state and implements v1/v2 migration. Legacy saves receive a backup before the first format-3 overwrite. Migration and gameplay have **not been tested** for this version.

APK: `builds/beaver-mayhem-v0.7.2-arm64.apk`. Same package/signing identity, Android 7.0+ / ARM64. Release: [v0.7.2](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.7.2). Prior releases, including the separately tested v0.6.0, remain available.

Build only (the user explicitly requested no tests):

```sh
/path/to/godot --headless --path . --editor --quit
/path/to/godot --headless --path . --export-debug Android builds/beaver-mayhem-v0.7.2-arm64.apk
```

The first command imports resources/compiles scripts; it does not run the game or CLI tests. No phone startup, touch ergonomics, frame rate or thermal behavior is confirmed. The original CLI suites target the old chunk architecture and have not been adapted/run for this no-test request.

[Implementation and skipped validation](docs/REPORT-v072.md). Source MIT; existing original artwork/audio reused. No runtime network access.
