# BEAVER MAYHEM — FACTION WARS (v0.6.0)

Offline portrait top-down action sandbox for Linux x86_64 and Android ARM64. Godot 4.7.2, GDScript, Compatibility renderer. The existing 12,800×12,800 world (16×16 chunks) is preserved.

Three factions now earn resources, pay upkeep, construct infrastructure, research technology and launch finite military operations over existing road connections. Distant battles resolve strategically; nearby armies become physical actors whose actual wounds and losses determine the result. Fight for a control flag, eliminate its garrison and hold it for 75 seconds, or commission a 3/6/10-soldier assault. Build and repair forts, improve relations, sign agreements and follow dated political reports. Death loses half carried cash and respawns at a friendly functioning fort or the original safe start; the world, upgrades, investigation and diplomacy remain.

The original polenomyot, lumberjack combat, engineer/Musk abilities, Cybertrucks, persistent pursuit, trade, interiors, seven-witness investigation, redundant physical papers, comic and Roadster remain. Trump is one persistent entity: take control of his territory, escort him to a friendly fort or intercept a faction transport. A functioning protective fort provides a strategic bonus. Complete the Roadster reward and continue the same world.

The static geographic atlas never shows the player, GPS, live people or quest markers. Read district signs and lot numbers. The separate political screen shows dated observed/allied reports rather than omniscient enemy garrisons. Autonomous war does not erase witnesses or their redundant evidence.

## Play

[Release v0.6.0](https://github.com/CanisLegatus/beaver-mayhem-topdown/releases/tag/v0.6.0) (private repository; access required). Previous releases are retained.

Linux: extract `beaver-mayhem-v0.6.0-linux-x86_64.tar.gz` and run `./BeaverMayhem.x86_64`. WASD moves, mouse aims, left click fires, E talks/inspects, M opens atlas, J journal, F factions. Escape closes menus/pauses; F5/F9 save/load; R respawns after death or continues after the Roadster reward. `./BeaverMayhem.x86_64 -- --seed=42` reproduces geography.

Android: install `beaver-mayhem-v0.6.0-arm64.apk`, Android 7.0+, ARM64. Same application identity, version code 9. This is a **debug-signed test APK**, not production signing. Left thumb moves; right thumb aims/fires. TALK, MAP, JOURNAL, FACTIONS and pause are touch buttons. Strategic panels scroll; BACK TO WORLD returns control. No runtime network access.

FACTIONS → LAND selects a geographic lot, command faction, construction/investment, capture or a paid assault. Capture requires approaching the actual flag. Faction funds and carried player cash are separate. Build friendly relations through contributions and contracts; donations have a five-world-minute reputation cooldown. Pacts expire, and attacking a faction breaks its agreements. Trade agreements discount shops; military access/alliance provide intelligence.

## Build and verify

```sh
GODOT_BIN=/path/to/godot tools/check.sh
xvfb-run -a /path/to/godot --path . --script tests/capture_v06.gd
xvfb-run -a /path/to/godot --path . --script tests/performance.gd
/path/to/godot --headless --path . --export-debug Android builds/beaver-mayhem-v0.6.0-arm64.apk
/path/to/godot --headless --path . --export-release Linux builds/linux-v06/BeaverMayhem.x86_64
```

`tools/check.sh` imports headlessly, checks original combat/input/world/pursuit/investigation, runs the physical hunt, validates 100 full-size strategic worlds, simulates 24 world hours, exercises physical faction/persistence scenarios and performs the input-driven capture playthrough. Export needs matching templates, Java 17, Android SDK and the existing local signing configuration. Never commit APKs, binaries or keys.

Save version 2 retains existing progress and adds strategic state. Version 1 saves migrate on load; malformed/unknown files are rejected before changing the session. Saving flushes and checks the temporary file before atomic rename.

## Scope and measurements

This is a compact strategic simulation. Physical army soldiers use basic faction combat; established patrols retain the richer special abilities. Separate contract types currently cover defense and fort repair. Witness relocation, a detailed logistics network, advanced alliance negotiation and further mission archetypes are not implemented. Escort navigation requires keeping the passenger within the streamed region. Menus pause world time, and the application does not simulate offline time.

The 60 FPS target is **not established**. A Linux llvmpipe software-rendering stress test is documented with its actual results; no Android device is connected, so Poco X7 Pro startup, performance and physical touch ergonomics remain unmeasured. Headless fixtures and high-HP bots do not establish human difficulty.

See [strategy architecture](docs/STRATEGY.md), [testing](docs/TESTING.md), [delivery report](docs/REPORT-v06.md), [prior architecture](docs/ARCHITECTURE.md), [balance](docs/BALANCE.md) and [assets](docs/ASSETS.md).

Source: MIT. Original generated/illustrated art and synthesized audio. No third-party game assets or runtime network services.
