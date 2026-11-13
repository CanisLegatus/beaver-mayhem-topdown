# Current overrides: v0.7.2

The historical specification below describes v0.6; current v0.7 province/map/save requirements in AGENTS.md supersede it.

`street_life.gd` caches tours covering both road axes in all nine chunks. Person/soldier records persist positions, province and tour cursor. Loaded actors use obstacle-aware navigation; unloaded movement follows abstract waypoints. The world remains 16x16 chunks, with 25 complete 3x3 provinces. Merchants keep shop positions. Occupation does not initiate evacuation or move evidence; old refugee/archive/forwarding records are retained. Gunfire triggers a short local fear response, followed by ordinary street walking.

`world_state.gd` records the first hostile shot/damage or faction assault as a defense alarm. After 30 simulation seconds, it chooses up to two eligible provinces of the defending faction, including distant provinces. A donor sends 50–75% of its current roster and retains at least ceil(25% of max(current roster, normal capacity)); normal capacity is 9 + 3 per barracks level. The route must use friendly or military-access roads. Dispatch does not create replacement soldiers or require a recruitment payment. The alarm rearms after 90 seconds without fighting and without active operations. Already contested provinces do not donate.

Reinforcement operations travel with soldiers boarded (no parallel walking actors), keeping IDs, HP and ability state. `troop_vehicle.gd` provides physical collision/movement/damage; abstract travel stops while the vehicle is physical. Unload at the first road waypoint inside the target province, then join its garrison or the active operation's defender roster. Truck destruction disembarks the surviving roster at the wreck. Ordinary guards materialize outside the camera and run to the most recent attack location; legitimate truck disembarkation can be visible. Physical province battles suspend abstract casualties.

New alarm/tour/truck fields use existing format-3 dictionaries. Prior saves retain their refugee identities and documents; any in-progress mandatory evacuation stops at the current location. No validation suites or gameplay/device/performance runs were executed for this release.

---

# v0.7 current user override

See [REPORT-v07.md](REPORT-v07.md) for the current 3x3-province/live-map implementation. This version was built without tests at the explicit user request. The v0.6 descriptions and test results below are historical and do not validate v0.7.

# Faction Wars simulation (v0.6)

The world remains 16×16 chunks, each 800 units. District names still cover 2×2 chunks. Geography and permanent investigation objects are generated before faction state. A political owner does not rename a district or delete its residents.

`strategy/world_state.gd` is a pure persistent model. It stores 256 territories, faction budgets, a seeded RNG, world time, construction, technologies, treaties, player reputation/trust, military operations, intelligence, event history and the one Trump entity. `runtime.gd` owns presentation and bridges existing actors/projectiles to that model. `structure.gd`, `convoy.gd`, `interface.gd` and `contracts.gd` keep geometry, transport, menus and transactional mission rewards separate.

## Economy and decisions

A configurable 50-second economic tick earns income/wood/industry and pays soldiers, buildings and active armies. Recruitment costs money and is bounded by barracks capacity, available budget and neighboring friendly road territory. Beavers produce more wood and maintain cheaper forts; rednecks have cheaper troops and stronger industry; SpaceX pays more upkeep and researches faster. Cash/material stockpiles and technology (0–3) are bounded. Construction takes world time, consumes faction funds/materials and produces fort, barracks, workshop, resource or technology infrastructure. Player investments also consume carried cash. Fort health persists, affects abstract defense and supplies physical cover; repairs cost faction cash. Great Dam construction needs three forts and substantial player/faction investment, adds a persistent river visual and economic benefit.

AI scores adjacent, road-connected enemy holdings using resources, defenders and fort strength. Armies reserve actual source soldiers and money before preparing, traveling and assaulting. Each faction can run at most two active operations; a target has only one admitted operation. The intervention window starts at 180 seconds. Supply loss weakens an operation. Economic pressure creates recovery and ceasefire decisions; investments and operations compete for the same budget. This is a compact heuristic AI, not a full logistics or tactical planning engine.

## Combat authority and persistence

A roster holds each soldier's ID, HP and kind. Garrisons retain wounded survivor records; newly recruited replacements receive new IDs. Loaded nearby marching armies/battles materialize as ordinary collision actors with strategic IDs. Their faction AI selects actual hostile actors and fires swept projectiles. Physical results remove records before awarding loot. When physical presentation is active, mathematical casualty resolution stops. Leaving the area copies wounds/positions back before freeing scenes; a return restores the same survivors. Finished operations transfer surviving records into the garrison, then retire their scene nodes. Unloaded abstract movement updates strategic positions. The global live-actor cap remains 64; excess rosters stay pending rather than being deleted.

The original pursuit/abilities system remains separate for local patrols, engineers, Musk and Cybertrucks. Local patrol identities belong to the existing pursuit registry; strategic garrisons/armies belong to operation rosters. They share the live cap and diplomatic hostility rules. Local political guards change allegiance with their home territory. The strategic soldier controller currently uses basic movement and ranged attacks; the richer engineer/Musk special abilities remain in the established patrol system.

Player capture creates a finite physical garrison at a control flag. After eliminating it, remain within 85 units for 75 seconds. Leaving/hostile defenders reset progress. Remote soldiers that have not materialized still block completion. Capture changes ownership, garrison, economy and news. Paid operations offer 3/6/10 soldiers, need friendly command access, adjacent reserves and faction resources; money is lost on failure. Troops can be accompanied while marching and fighting.

## Diplomacy, information and contracts

Reputation spans −100…100; hostility starts below −15. Configurable thresholds are centralized in the model's agreement table. Investment and recorded contributions build trust. Reward IDs suppress repeated claims; donations reward at most once per five world minutes. Aggression breaks player treaties and reduces trust. Non-aggression prevents attacks, trade discounts shop prices, military access provides reports, alliance shares updated allied intelligence, and joint operations provide command intelligence. Agreements expire after 1,800 world seconds; repeated inexpensive actions do not instantly restore betrayed trust. Diplomacy is deliberately compact: fear and a full inter-faction alliance negotiation tree are not implemented.

The static geographic atlas is unchanged and has no GPS/live person markers. The separate political grid shows dated observed/allied reports and lot coordinates. Unvisited hostile garrisons remain unknown. Major news is generated by state changes and bounded to 160 entries. Completed operation history is bounded; territory outcome history remains persistent.

Defense and repair contracts reference actual operations/forts. Offers change with current state; payment requires original ownership/outcome, recorded player contribution, unclaimed reward ID and sufficient faction funds. Other mission archetypes (supply escort, sabotage, missing witnesses) are not implemented as separate contract types.

## Unique character and investigation

Trump has one persistent ID and one scene node, with residence, captured, escort, transit, protected, escaped and transfer states. Territory conquest can transfer custody. Escort requires proximity, a friendly completed fort and no unresolved hostile garrison. Follow at a sensible pace: unloaded escort navigation does not teleport a distant passenger. Delivery grants an achievement and a configurable economic advantage only while a functioning fort holds him. Faction AI can move him over existing friendly road routes to a fort. A nearby convoy boards the same NPC, moves with collision and can be intercepted; interception leaves that same passenger available for recovery. No replacement Trump is spawned. After the preserved comic/Roadster reward, continue the same sandbox; the visitor returns for satirical paperwork after two world minutes.

The investigation keeps its seven principal witnesses and seven redundant physical papers. War changes access/ownership but does not automatically erase residents or destroy evidence. Current target descriptions follow its persistent location; old journal entries remain historical. The update does not implement witness refugee migrations or document relocation.

## Saves and limits

Save version 2 extends the existing atomically renamed Godot Variant payload. It synchronizes actors first, flushes and checks writes, then renames the temporary file. The payload includes RNG, roads, budgets, rosters, construction/fort HP, contracts, treaties, reports, target/convoy, capture selection and prior game state. Structural validation and invariant checks happen before replacing a live session. Version 1 migrates by adding faction state around its existing world/progress; unknown versions remain untouched. This is a trusted local save format, not a general untrusted-file interchange format.

No offline wall-clock progression runs while the game is closed. Menus pause the simulation. Strategic adjacency uses the existing reserved-road graph, so blocked/disconnected lots cannot launch ordinary land attacks. Physical soldiers use bounded local navigation; deep military formations, physical multi-vehicle siege logistics, civilian evacuation and advanced strategic diplomacy remain outside this compact implementation. Linux software-rendering measurements and headless scenario bots do not establish phone performance or human difficulty.
