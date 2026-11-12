# v0.2 game design

Explore a dangerous, procedurally generated woodland at night. A beaver launches wooden logs, dodges fixed-course axes and engineering documents, and escapes short-lived guided rockets. Lumberjack melee is lethal at starting HP. The goal is to find a unique satirical Trump NPC, interact, complete a four-panel comic and witness his Roadster takeoff.

The 12800×12800 world has a forest perimeter and noise-based forest, field, lumber town and suburb regions. Each 800-unit chunk has connected crossroad corridors and seeded vegetation, props and buildings. A visible winding river and bridges frame the safe southern spawn. Roads are regular by design for reliable connections; terrain, settlement density, props, interiors and quest location vary with the seed. Junkyard, engineering camp and SpaceX configurations are extension points, not claimed as fully realized additional first-level regions.

Enemies acquire the player through range/FOV/LOS. They remain hostile after sighting, but search the last visible location when contact is lost. A new population may appear only after a territory was unloaded and the player traveled at least three chunks away; never in the visible camera/player area. Active population is capped.

Enter buildings through their south doors. Roofs fade with proximity hysteresis. Houses/cabins have partitioned living space; taverns have counters and seating; shops and utility buildings have their own furniture. Merchants are visible animated characters. Physical coin pickup funds healing and capped log damage/rate upgrades. Merchants provide a district/direction rumour and mark a target area on the exploration map.

Four short offline satirical comic scripts vary by seed. Dialogue pauses combat. The finale walks Trump through a clear exterior route if necessary, approaches the sports car, boards, ignites two engines, and scales/moves the car upward with shadow, flame, smoke, light and sound. Victory occurs after takeoff. No persistent metaprogression.

## v0.3 — Tactical Mayhem & Living World

The quest, money reset, comic and jet Roadster finale remain the v0.2 game loop. Combat adds slow heavy log shots, recoil, knockback and enemy-to-enemy collisions. Lumberjacks pressure from flanks, throw faster axes, dodge, occasionally counter logs and warn before lethal charges. Engineers use a three-blueprint fan, cover-adjacent firing lanes, up to two turrets, support/electric drones and finite fire. Rare Musk commanders channel road convoys, three orbital patterns and temporary area shields. All major transient systems have ownership, cooldown and activity budgets.

Biome regions have a measured 3.60× characteristic linear size versus the prior noise generator. Terrain interpolation and UVs are continuous in world coordinates. Forest silhouettes, structured crop patches and equipment, inhabited settlements, five footprint forms and large mansions replace the earlier sparse homogeneous landscape. Door paths and navigable rooms are checked against actual physical geometry. Camera zoom is 0.82 versus 0.90 (about 9.8% more linear view). LOW visuals preserve warnings and mechanics while reducing optional effects.
