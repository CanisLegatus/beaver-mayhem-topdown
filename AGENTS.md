# Beaver Mayhem

Work only in this project. Godot 4, GDScript, Compatibility renderer, offline Android ARM64 and Linux. Preserve working combat, investigation, trade, comics and Roadster.

Current street/defense override (v0.7.2): no occupation-driven resident evacuation. Residents tour their own province streets and temporarily flee local gunfire; merchants retain their service posts. Guards patrol all nine chunks and respond to local attacks. Start reserve dispatch 30 seconds after fighting begins; trucks take 50–75% of a donor garrison, leaving at least 25% of normal capacity. Donors may be distant but need a friendly/access road route. Preserve actual soldier IDs/wounds through boarding, transit and edge disembarkation.

Current requirements: `instruct-v09.md` (v0.9.0 Living World Intelligence), retaining nonconflicting Wheels of War and Living Provinces rules. v0.9 supersedes province-only warning memory, static merchant posts and province-only civilian tours with faction memory and persistent schedules. Historical instructions are in `old-instruct/`.

Keep the 16x16 world at 800 units per chunk. There are 25 full 3x3-chunk provinces with one physical HQ/computer in the central chunk. The outer row/column remain accessible neutral frontier; no partial provinces. Province ownership/capture, economy and news operate on all nine chunks together. The map shows live complete information, player, NPCs, target, headquarters and red battles/deadlines. Time continues in the live map/command panels.

Keep model data, streamed presentation, combat/AI, input, interface, economy, logistics and civilian state modular. Physical battle authority suspends mathematical casualty resolution. Preserve IDs, wounds, unique Musk/Trump, refugee identities and redundant physical evidence/forwarding records. Save format 4 migrates v1/v2/v3, writes atomically and retains legacy save backups on first overwrite. Preserve all prior releases and do not commit APKs, executable builds, caches or signing keys.

Historical v0.7.2 build instruction (superseded for v0.8.0): for that APK the user explicitly required **NO TESTS**, prioritizing speed. Do not run tools/check.sh, CLI suites, playthroughs, device checks or performance benchmarks. Resource import and GDScript compilation required by APK export are allowed. Fix compilation failures and record what was actually done. Do not describe this build as tested, reliable on a phone, or performance-verified. Export ARM64 debug/test APK, increment versionCode and preserve the signing identity. The previous full test evidence belongs only to v0.6.0.

Current v0.8.0 authority: `instruct-v08.md`, confirmed by the user on 2026-11-14. Implement Wheels of War and publish the signed ARM64 APK in GitHub Releases. The user explicitly authorizes testing AFTER implementation. The previous no-test restriction applies only to the historical v0.7.x builds. Preserve their historical reports. Profile and run automated/gameplay checks after implementation; report actual evidence and phone limitations.

Fleet authority: world_state.fleet owns persistent vehicle IDs, models, HP, bays, routes, cargo and passenger ID references. Operation/custody/pursuit rosters own soldier records. Never mint temporary operation vehicles or duplicate passengers. Leased pursuit cars must use a fleet asset. Physical presentation suppresses abstract movement and physical battles suppress abstract casualties. Reinforcement tickets accrue only upon actual unload or walking survivor arrival.

Balance and simulation budgets are centralized in scripts/strategy/war_balance.gd: 12 soldiers/side, 24/battle, 40 across physical battles, 12 physical fleet vehicles; 3 bays/base; near 1000, mid 1700, strategic 0.5 seconds. Preserve locally hostile guard response even when global reputation is friendly. Keep body movement orientation separate from weapon aim.

Current v0.9 authority: `instruct-v09.md`, read and authorized on 2026-11-14. Implement all systems, generate/integrate assets, test and profile after implementation, preserve signing identity, and publish GitHub Release v0.9.0 with signed ARM64 release APK. Report physical-device limitations honestly.
