# v0.9 balance overrides

Authoritative new item values: `scripts/systems/inventory.gd`; fleet/battle budgets remain in `scripts/strategy/war_balance.gd`.

| Item | Base price | Limit | Effect |
| --- | ---: | ---: | --- |
| Full healing | $24 | 5 | Restore maximum HP on use |
| Running tonic | $35 | 3 | 1.45× movement for 20 seconds, composed with slows/recoil |
| Resurrection | $110 | 2 | Automatic 5-second rise, 50% maximum HP, one item per lethal event |
| Armor | $75 × (level + 1) | 4 | Permanent +25 maximum HP per level |
| Log damage | $25 × (level + 1) | 4 | Existing +25% damage per level |
| Fire rate | $30 × (level + 1) | 4 | Existing +10% frequency per level |

Existing trade treaties retain their 15% price discount. Inventory is carried separately from permanent upgrades. A 360-second day uses per-person offsets and 180 seconds of working time. Far civilian planning is distributed over eight strategic slices (up to four seconds between updates); nearby motion uses cached physical navigation.

Faction suspicion rises by 20 per detected intrusion and decays by 0.35/s after 45 seconds without contact. The nominal 18-second warning shortens modestly with accumulated suspicion (minimum 8 seconds). Ignored warnings cause 90 seconds of hostility; direct attacks cause 180 seconds. Local permits remain $35 for 300 seconds. Leaving in time clears active enforcement, not historical suspicion.

Roads are 192 units wide with 46-unit lane offsets. Supply/infantry dimensions: SpaceX 68×176 / 60×112; redneck 66×150 / 66×142; beaver 66×142 / 68×130. Parking outlines are 78×190; actual three-bay geometry remains within the original reserved parking sites. Battle budgets remain 12/side, 24/battle, 40/physical battles, 12 physical fleet vehicles.

Mega-beaver HP 850, Raskolnikov 750; both have twice the ordinary visual size. Musk retains 190 HP and existing special abilities. Blue fire ticks for 8 damage/0.6s over four seconds; seismic damage 70 within 230 units after a warning; giant axe 60; books 12 damage and four seconds of temporary confusion. Ability cooldowns are centralized in `boss_abilities.gd`. Slows refresh duration and multiply normal movement instead of altering permanent speed/faction.

The following sections retain earlier balance history; newer values above take precedence.

# v0.8.0 transport and simulation balance

Authoritative values: `scripts/strategy/war_balance.gd`. Fleet limit 3 per base; start 1 supply + 2 infantry. Seats: Cybertruck 4, lumberjack troop truck 8, beaver carrier 6. Supply trucks carry cargo only; current supply dispatch loads 40 stock. HP: Semi 300, Cybertruck 200, logging supply 260/troop 220, beaver supply 240/carrier 260. Purchase cash/wood/industry: Semi 230/30/45; Cybertruck 140/15/30; logging supply 180/40/25, troop 160/40/20; beaver supply 150/80/15, carrier 145/65/20. AI replacement purchases require cash >=500, wood >=180, industry >=80 and a vacant bay; normal purchase still spends the model cost.

Battle budgets: 12/side, 24/battle, 40 across physical battles; waves every 4 seconds. Physical fleet cap 12. Near radius 1000, medium 1700, medium AI interval 0.25s, strategic step 0.5s. Warning 18s; paid local permit $35 for 300s. Reserves dispatch after 30s, 50–75% of donor roster, preserving ceil(25% of max(current strength, 9+3*barracks level)). No available infantry seats means no troop dispatch. Small Cybertrucks can require multiple actual cars.

Transport HP below 30% halves speed. Destroyed transport loses cargo; deterministic half of passenger IDs survive with up to 40 additional wounds and must walk to join a battle. Loss/arrival updates are idempotent. These are game balance rules, not a realistic crash model.

Historical balance follows.

# v0.3 balance

Combat tuning is in `scripts/balance.gd`; biome encounter profiles are in `world_data.gd`.

| Entity | HP | Speed | Attack damage | Interval | Windup |
|---|---:|---:|---:|---:|---:|
| Beaver | 75 | 230 | log 44 | 0.52 s | immediate recoil |
| Lumberjack | 44 | 158 | axe 24 / melee or charge 90 | 0.95 s | 0.26 s throw / 0.65 s charge |
| Engineer | 84 | 125 | 16 per blueprint, three-projectile fan | 1.15 s | 0.34 s |
| Musk | 190 | 100 | rocket 62 | 2.25 s | 0.60 s |

Log/axe/blueprint speeds: 720/650/640 units/s. Existing finite-guidance rocket timing is preserved. Logs impart 470 units/s of velocity, decay at 600 units/s² and transfer 58% through sufficiently fast enemy contact. Relative speed sets bounded collision damage (4–15); pair cooldown 0.65 s prevents contact damage loops. Fatally struck bodies may still transfer their remaining physical impulse.

Recoil pushes the beaver at 95 units/s, briefly lowers movement and offsets the camera. Rate upgrades add 10% of base frequency, four levels maximum: interval 0.52/(1+0.1*level), minimum about 0.371 s. Damage adds 25% of base per level. Coins remain physical, worth $8; healing starts at $15, damage $25, rate $30, upgrade costs scale by level.

Flanking has independent seeded angle/radius variation plus cached local separation. Evasion is a 460 units/s, 0.22 s dash with 2.5+ s cooldown. Eligible lumberjack counters have 32% reaction chance, 0.28 s window and 4 s cooldown; logs change team and then travel without homing. Charges warn for 0.65 s, move at 750 for at most 0.4 s and recover for 0.85 s after missing. Projectile impact can interrupt a charge.

Each engineer owns at most two 24-second turrets, with 8 s deployment cooldown. Turrets aim at a visible position, show a delayed 1.1 s shell impact and fire every 2.7 s. Shell damage 10; orbital damage 30. Fires last 4 s, dealing 5 per 0.6 s tick. Support shields block one log and last at most 6 s. Electric drones deal 5 and slow for 1.2 s, refreshing rather than multiplying the status. Drones have 24 HP and a 9 s life; turrets have 48 HP. Owner death/unloading cleans them up.

Musk channels radio/orbital/shield actions for 0.8 s. Convoys: two vehicles, four engineers each, at most two successful calls per commander, 30 s cooldown, global concurrent convoy and reinforcement limits. Cars have a warned approach, dwell, depart; collisions use a swept oriented body approximation. Orbital patterns contain seven separated strikes with at least 1.35 s warning; patterns leave physical escape gaps. Area shields last 5.5 s, cooldown 19 s, and can be bypassed by moving inside. Musk prefers the shelter while active.

Forest/field/town/suburb groups start at 6/7/9/7 plus 0–1, with safe-start and off-screen rejection, 64 population ceiling, 28 deployables and 32 hazards globally. Rare Musk weight is 1/10 in suburbs. Limits can suppress a deployment in an already saturated fight; they never disable an entire ability type.

A predictive input bot can complete the quest, purchase healing and finish the actual Roadster sequence. This proves an input-driven route, not human difficulty, comfortable touchscreen play or phone FPS. Those need real playtesting.


## v0.4 pursuit changes

Patrol speed is 70 units/s and sprint is 315 versus player 230; sprint stops at the visible screen edge and suppresses shooting/deployments. Pickup sprint also stops within 180 units of the player; leaving sprint imposes 0.45 seconds before a new attack/charge. A local 550-unit alarm and 105-unit swept near-miss radius activate neighboring squads. After a confirmed sighting, lost-sight groups can follow the player's sequential recorded trail. Unconfirmed near-miss/damage alarms only share local last-known information. Far separation (1250 units), long trail backlog or lack of movement can request transport. Pursuit cars move at 440, warn stationary for 1.2 seconds, carry existing wounded members and reserve up to four active slots; two pursuit cars maximum, two successful rides per squad per run, and 24-second group cooldown. Car routes cannot overlap admitted pursuit routes or a Musk convoy. No despawn kills/coins and no population regeneration on distant revisit.

This increases encounter persistence substantially. Previous bot difficulty observations do not apply to this version. Input-bot evasion is not a human difficulty rating. Weapon damage/cadence, enemy weapon damage and physical lethal charges remain unchanged from v0.3.1.

Within a squad, new ranged windups are admitted 0.30 seconds apart; melee/charge rules are unchanged. This separates the initial alarm volley without changing individual weapon damage, speed or cooldown.

Player ordinary-hit grace is 0.18 seconds, preventing multiple projectiles draining health in the same physics step. Existing lethal lumberjack melee/charges (90) and vehicle hits bypass it. This gives mobile reaction time without reducing enemy pursuit speed, weapon damage or finite group pressure.


## v0.5 exploration balance

`Balance.GROUP_SIZES`, `GROUP_WEIGHTS` and `ENCOUNTER_CHANCE` configure encounter budgets. Tier weights are 50/35/15%; sizes 1–3, 4–7, 8–12. Forest forces the small tier. Forest/field/town/suburb encounter chances are 18/28/35/55%; remaining biome configurations are extension points. Safety, blockers and active-capacity checks can reduce actual deployed counts. Each populated chunk is one independent group. Betrayal support has three passengers and uses normal population reservations. Lost-contact chases can disengage after 180 seconds, no rides remaining and 2000 units separation. These are initial values, not device-performance or human-difficulty claims.
