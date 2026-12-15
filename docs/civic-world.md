# Civic world: districts, population and services

## Area and persistence

A civic sector is a populated strategic territory, not an 800-unit render chunk. Empty wilderness does not silently acquire a hospital or an unlimited police force. Chunks only control rendering, collision streaming and nearby simulation. The player’s home and its activities suspend live outdoor actors, but aggregate faction decisions, battles and supply still advance. The generator should tag each civic site with its role, territory, stable ID, exterior footprint, street entrance and (where needed) road access. Reuse an existing suitable administrative building instead of adding a duplicate. Safe placement is part of generation, not a visual override at runtime.

Population is split into **persistent counts** and **temporary street bodies**:

- Each sector exposes a population-density value. It is data, not a hard-coded balance decision.
- Generic street bodies are created and retired on different distance rings outside the active viewport. They are never added to saves, never appear inside a wall or visibly pop while watched. Night reduces the street count.
- Visible civilians can walk to a valid dwelling and enter through its door. For nonvisible areas the same evening change becomes household occupancy, without walking simulation. Indoor people can be represented from that occupancy when the room is visited.
- Named story characters, witnesses, shopkeepers and actors involved in a current encounter are not interchangeable street decoration. The player's house stays separate.
- Shop opening hours govern admission and transactions. Near the storefront, the last merchant transition is visible: exit the shop, then walk home. Away from the camera only the schedule and occupancy advance. Do not lose a merchant or a quest if the player leaves or saves during closing.
- Normal street patrols are sparse and temporary. An active patrol assigned to an incident is pinned until it is resolved or the response explicitly ends.

## Site roles

| Role | Exterior constraint | Interior and gameplay |
|---|---|---|
| Police | Clear entrance and a usable road-side departure; parking off the running lane | Desk, duty room, holding cells and a reserve consumed by local incident/invasion responses. |
| Hospital | Safe, accessible entrance; not granted to contested sectors by policy | Reception and ward, hand-off to a safe respawn anchor. |
| Civil administration | Clearly identifiable public entrance, safe district-center or reused HQ shell | Terminal for capture orders, logistics and missions. Maps, faction summaries and news may remain read-only outside. |
| Existing shops | Frontage on a usable pedestrian route, no duplicate vendor for the same shop ID | Service desk, timetable; visits and closing use the real shopkeeper. |
| Dwellings | Reachable from a walkable street, door remains usable | Distinct seeded floor plan; occupants derived from evening household presence. |

Police deployment is limited by the actual reserve. Invasion response uses the smaller of the remaining garrison and the incoming wave count; reinforcements originate from the same department and never exceed that wave's available slots. Keep invasion defenders and player warrants separate so a battle does not create unlimited police.

## Diplomacy vs enforcement

Faction standing and current wanted level are independent. Neutral initial standing does not imply a faction stops participating in its wars. Detected crime can lower standing and open a per-faction incident. Ordinary neutral entry is not itself a crime; violating an existing access ban can become an offense when detected. No automatic charge for the player merely crossing a border that is open to them.

| Wanted | Response |
|---|---|
| 1 | Nearest available local officer responds; if none, a three-person squad deploys from the actual police site by car. |
| 2 | Additional full vehicle squads; do not produce more bodies than the available reserve. |
| 3 | Garrison response. |

Approach by a non-aggressive player opens a choice: pay a fine, get away/attempt to break contact, or surrender to custody. When the player is already attacking, skip the dialogue. Payment or arrest resolves the incident as designed without reversing its standing penalty. Immediate escalation, dialogue timing and exact fines are tuning values rather than infrastructure constants.

Death ends that faction's active hunt but does not restore standing. Choose the physically nearest valid hospital using the death position and prospective access: the player can enter the sector, can use services, the building has an accessible site, and no active combat affects the sector. Never place the player at a forbidden or contested hospital; if none qualify, retain a safe recovery option instead of silently waiving the rule.

## Interior presentation

The house (in play mode) and generated 2D interiors share the street camera's effective zoom, world-unit character dimensions and walking speed/acceleration. Floor-plan coordinate conversion must be explicit; never zoom out to fit a whole interior. Keep the same character apparent size when crossing a door. The house layout editor may still use an overview.

The same field HUD exposes the current contextual action near a door, service point or furnishing. Specialized 3D spaces still open on an explicit action. Procedural internal doors reuse the house-style hinged leaf, swept collision, direction away from the approaching character and automatic closure only when the doorway is clear.

A doorway pursuit snapshots only live hostile actors in the viewport with a clear line of sight and a walkable route toward the actual entrance. Selected actors approach while unrelated outdoor AI remains suspended. Only actors that reach the entrance move into the interior representation, with the same identity and HP; closed doors and scenery still block pursuit and hits. Returning outside retires the representation, not the actual actor. The doorway hand-off is separate from the future civic police dispatch and arrest system.

## Integration and acceptance

1. Generate without changing accessible validated addresses into blocked lots: count civic sites by inhabited sector, validate doors/approaches/pavement/footprints, and actually open each distinct room. Keep deterministic IDs for the same seed.
2. Test in camera, at a zoom boundary, and during a scripted evening change. No exposed spawn/despawn, duplicate resident or ghost vendor. Check sparse/ordinary/dense district parameters and roof/terrain variants.
3. Exercise both police branches, surrender/payment, immediate aggression, wanted escalation, cross-faction isolation, and death with denied and contested nearer hospitals. Validate save/load between steps.
4. An outside player may inspect the world, not issue military/logistics or mission orders. Inside administration, leaving the terminal returns to the room, and leaving the building returns to its entrance.
5. Keep older stored campaign data readable; new site records and relationship/wanted defaults need migration or a versioned opt-in. Confirm generation and exact runtime integration in Godot before packaging; real Android performance is a separate check.
