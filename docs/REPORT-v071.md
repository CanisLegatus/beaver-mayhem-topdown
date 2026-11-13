# v0.7.1 — Living Provinces

User explicitly requested an APK **without tests**. No tools/check.sh, CLI tests, gameplay playthroughs, screenshots, device runs or performance benchmarks were run for this update. Resource import/GDScript compilation and Android export are build operations, not gameplay validation. Prior v0.6 test results do not validate this version.

## Implemented code

- The existing 16x16 world is preserved. 25 complete provinces cover a 15x15 area, each exactly 3x3 chunks. The outermost row/column remain neutral accessible wilderness rather than partial provinces. One physical HQ with floor, walls, south doorway, computer and faction flag occupies each central chunk. Existing homes, named witnesses and papers are retained; base/fort pads reserve scenery space.
- Ownership, garrison, capture, development and faction news now operate on provinces. A capture transfers all nine chunks. The computer shows faction treasury, materials, income/upkeep, technology, supply, stock, HQ health and buildings. The map and computer read current model data rather than stale intelligence.
- The live map shows player/aim, unique target, civilians, papers, armies, supply convoys, bases and ownership. Red provinces show active battles and a live intervention countdown. Arrival before the deadline enables physical battle; an unattended battle resolves after the window. Physical soldiers own casualty resolution while present. Opening the map keeps strategic time running and hands physical actors back to the persistent model.
- Provincial defenders are finite persistent rosters spread over their nine chunks. Beavers use the protagonist artwork and logs, rednecks use lumberjacks, SpaceX uses engineers and one persistent Musk. Defenders patrol rather than standing still; an HQ attack calls them toward headquarters. Rich tactical controls now include flank/separation, dodge, windup, beaver log fire, lumberjack melee and engineer/Musk deployables/rockets. Deployables choose hostile faction targets rather than assuming the player is always the enemy.
- Logistics uses real reserved-road paths, connected supply, province stocks, treasury-funded cargo and finite supply trucks. AI budgets defense, fortification, reserves, supply replenishment, infrastructure, technology and attacks using relative strength, border risk and supply. Defensive reinforcements move existing units. Empty/inadmissible routes cannot create instant attacks.
- Forts contain six independently damaged persistent wall sections; destroyed sections lose collision and can be repaired. Siege projectiles and orbital effects can damage infrastructure. Sabotage requires working at an actual enemy HQ for 15 seconds and disables its economy/building progress temporarily.
- Contracts now cover defense, recovery, repair, construction protection, cargo escort, sabotage and finding displaced witnesses. Offers reference real jobs/operations/deliveries/people; payment consumes faction funds and requires recorded contribution/outcome. Construction protection requires time near the actual worksite; supply escort requires accompanying a meaningful portion of its route.
- Occupation can evacuate civilians along real roads to friendly HQ refuge quarters. Their names, IDs, memories and dialogue survive; live/abstract movement shares persistent positions. Original papers move to physical HQ archives, leaving distinct physical forwarding copies. Repeated evacuation keeps earlier forwarding copies. Investigation facts continue to refer to existing people, archives and the unique target.
- Factions can launch funded custody raids and convoy interception forces; escorts are reserved real soldiers. Offscreen interception consumes the same rosters, while nearby troops fight physically. The unique target changes custody instead of being cloned. Player escort includes road-based continuation outside the loaded area and keeps up with ordinary player movement.
- Fear now accompanies reputation/trust. Negotiations have fees, expiry, available conditions, recorded agreements and a temporary coercive ceasefire at high fear. Existing agreements, betrayal and AI alliances remain.
- Save format 3 stores provinces, roads, rosters/ability budgets, cargo, contracts, refugee/archive state, custody and diplomacy. Version-2 saves aggregate old chunk ownership/buildings and retain surviving IDs/wounds into provinces; version 1 receives the new faction layout around old player/investigation progress. Legacy files are backed up before first version-3 overwrite. Migration is implemented but not exercised in this no-test build.

## Build status and limitations

Android ARM64 debug/test APK, application identity `org.canislegatus.beavermayhem`, versionCode 11 / versionName 0.7.1. APK compilation/export outcome and SHA-256 are recorded with the artifact. A successful export does not prove startup, combat balance, navigation, migration, mobile UX, sustained 60 FPS or Poco X7 Pro performance. Those checks are intentionally skipped per the user instruction. No Linux release was requested or exported for this update. Older releases remain available.


## Refugee interaction follow-up

The final code review identified refugees sharing one destination position. This follow-up assigns distinct camp positions with walking clearance, avoids existing people/houses/scenery, and persists the real destination chunk/address. E/TALK chooses the nearest reachable NPC instead of the first resident in a registry. This correction was compiled/exported without a gameplay test, as requested.

## Export receipt

Resource import/GDScript compilation and Android export completed with exit 0 and no SCRIPT ERROR/ERROR diagnostics. APK `beaver-mayhem-v0.7.1-arm64.apk`: 50564655 bytes. SHA-256 `b6628fc963e760c4fd047af12843725647c5f5b196a7ce0696dfe5f7c659be7f`. Debug/test signing and packaging were performed by Godot. No independent APK, phone, gameplay, migration or performance tests were run.
