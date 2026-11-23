# Beaver Mayhem — Living World Intelligence (v0.9.5)

Offline Godot 4.7.2 / GDScript / Compatibility action and strategy sandbox. Android ARM64 **release APK**, versionCode **19**, package `org.canislegatus.beavermayhem`; existing signing identity retained. No runtime Internet permission or LLM dependency.

[Download v0.9.5](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.9.5) · [APK](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/download/v0.9.5/beaver-mayhem-v0.9.5-arm64.apk)

Test Options in the main and pause menus can toggle immortality or set your balance to $1,000,000. The options are off by default and persist in saves. Prior releases remain available.

This repository is private; sign into an authorized GitHub account before opening release downloads.

Install the APK on Android 7.0+ ARM64, allowing installation from the browser/file manager. It can update previous builds with the same package and certificate. Keep your existing app data: saves v1–v3 migrate to format 4, with a backup before the first overwrite. Physical installation, FPS, heat and touchscreen comfort on Poco X7 Pro have not been measured.

## Play

Android opens in landscape and supports both horizontal rotations. The minimap is in the upper-right corner, health is in the upper-left corner, battle and convoy information is at the top, and quick items sit between the two corner sticks. The square world map is fully visible beside the legend and live news.

Move with WASD/left touch stick, aim/fire with mouse/right touch stick, interact with **E / TALK**. **M / MAP** opens the live world map; **F / FACTIONS** opens command. Both keep strategic time running. Visit witnesses and physical evidence, trade for weapon upgrades, find Trump, and continue after the comic/Roadster reward. Use **I / BAG** for carried items, **1** for full healing and **2** for a running tonic. Resurrection automatically rises after five seconds with half maximum HP. Ordinary death preserves world progress and costs half your carried cash.

The full 16×16 world uses 800-unit chunks, 25 complete 3×3 provinces and an accessible neutral outer row/column. Every province has one central HQ computer and three physical parking bays. Residents have persistent homes, workplaces and varied schedules, take safe friendly-territory excursions and flee nearby gunfire. A world day lasts 12 minutes. Shops open 09:00–21:00 when the seller is at the post. A local resident takes a vacant post three game days after a seller dies.

## Living World Intelligence

- Guards must see you and physically approach before issuing a warning. One guard escorts the player; the faction remembers suspicion and the original deadline across provinces. Local permits remain local.
- Border garrisons only fight across the line in an active military engagement. Hostile guards can respond to the player within a shared border zone. Bystanders block incoming fire without starting another battle.
- Fleet vehicles cruise faster than a sprint on clear roads and slow on turns. Pedestrians yield to traffic, and moving vehicles use bounded contact and static detours.
- Taverns sell healing and running tonics, workshops sell armor and Resurrection, and armories retain the existing weapon upgrades. Each item has art, prices and individual stock/upgrade limits.
- Beaver marsh settlements, corporate SpaceX infrastructure and rural lumberjack towns have generated buildings, residents, terrain, roads and decorations. Captured provinces change appearance gradually from their perimeter inward.
- Exactly one Musk, ancient mega-beaver and Raskolnikov persist in the world. Leaders travel through their own territory, defend their current chunk, retain wounds/death and stay out of troop transports/offensive armies. New bosses use blue fire, seismic/burrow attacks, giant axes, depression and temporary repentance confusion.
- Compact HUD, inventory/status displays and a new four-character menu illustration. Existing investigation, physical evidence, comics, Roadster, fleets, logistics and capture continue.

## Retained Wheels of War systems

- Six distinct ImageGen vehicles: Tesla Semi/Cybertruck, two industrial lumberjack trucks, and two timber-built beaver vehicles. Each province starts with one supply truck and two infantry transports. Fleet vehicles are persistent, damageable assets, purchased with faction cash, wood and industry; destroyed assets need funded replacements.
- Only existing available vehicles dispatch troops or supplies. Soldiers retain real IDs and wounds; infantry seating is 4/8/6 by faction. Surviving vehicles return to their home bays. Interception loses cargo and leaves surviving passengers wounded at the wreck, walking toward their destination.
- Local battle tickets count enrolled living soldiers. Confirmed deaths deduct once; reinforcements add tickets only after actual arrival. Physical battle budgets are 12 soldiers per side, 24 per battle, 40 globally; reserve waves are bounded.
- Defense requests begin after 30 seconds and retry while the alarm is active if no vehicle can depart. Eligible friendly/allied provinces need road access, actual spare transport and sufficient reserves. Donors retain at least 25% of normal strength.
- The live map and HQ panel show capture blockers, siege progress, troop counts and reinforcement phases. Manual HQ holding continues while the map is open.
- Guards negotiate and accept paid temporary local passage, remember faction-wide intrusions and attacks, and stop unauthorized movement at hostile borders. Military operations and access treaties retain their intended crossings.
- Roads have opposing lanes; local yielding, recovery and shared pedestrian avoidance reduce head-on deadlocks. The beaver faces actual movement while weapon aim remains independent for twin-stick controls.
- Near physics, reduced-rate medium AI and distant strategic simulation share authoritative records. Unloaded soldiers and cars continue to exist; physical battles suspend mathematical casualties.

## Develop and verify

```sh
GODOT_BIN=/path/to/godot tools/check.sh
xvfb-run -a /path/to/godot --path . --max-fps 60 --script tests/war_profile.gd
/path/to/godot --headless --path . --export-release Android builds/beaver-mayhem-v0.9.0-arm64.apk
```

The check script imports resources and runs automated state, input, physical, migration, investigation, navigation and scripted playthrough suites. See the report for actual release evidence and fixture limitations. Linux software rendering is not a phone benchmark or a 60 FPS guarantee. All earlier releases and their historical test/no-test reports remain available. Source MIT; generated artwork provenance is in [ASSETS](docs/ASSETS.md).
