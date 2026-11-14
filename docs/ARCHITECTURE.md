# v0.9 current architecture

The existing world/fleet/operation authorities remain. `civilian_life.gd` assigns stable building references and schedules to investigation person records before any chunks stream. `living_world.gd` distributes distant updates; physical NPC presentations own only nearby motion and resynchronize after command/map simulation. Service availability checks both schedule and actual seller position. Static parked vehicle footprints participate in navigation; moving traffic uses a local spatial index and stable yielding decisions.

`security.gd` retains province permits and stores faction-level suspicion, hostility, active enforcement deadline and a guard-ID lease. Only physical line-of-sight observation claims a warning. `battle_ai.gd` implements approach/escort, separates target selection from movement admission, and retains a finite last-position search.

`leaders.gd` owns the original unique Musk plus two new leaders, separately from garrison/operation/vehicle records. A leader can contribute to the defense of its present chunk, shares physical battle caps/tickets, and never becomes an offensive passenger. `boss_abilities.gd` sequences attacks; the existing field-object manager owns bounded persistent hazards. Damage/status effects never permanently change faction membership.

`territory_style.gd` persists 24×24 appearance cells per province and converts two cells per strategic tick from perimeter inward. Rendering batches faction materials; buildings/props use the appearance at their position. Collision/navigation infrastructure remains unchanged by style conversion. `inventory.gd` owns carried counts, permanent armor, timed boost and one active Resurrection state. Format 4 stores optional new fields and preserves prior migration/atomic-write rules.

Historical architecture follows.

# v0.8.0 current architecture

`strategy/world_state.gd` owns persistent province/army/custody records. `fleet.gd` owns real vehicles and references passenger IDs; the roster is the sole soldier owner. `battle_tickets.gd` tracks enrolled/dead IDs and bounded physical waves. `security.gd` owns territorial guard memory/permits and pursuit admission. `war_balance.gd` centralizes budgets, model dimensions, costs, capacities and LOD distances.

`strategy/runtime.gd` streams physical `vehicle.gd` and actor scenes, synchronizes cached physical soldier records, and suppresses abstract authority for loaded movement/battles. `pursuit_vehicle.gd` leases an existing fleet asset for the older pursuit lifecycle; its passengers remain in the pursuit registry. Save format 4 persists both registries without duplicating ownership. Legacy wrappers for troop/supply vehicle scripts extend the shared vehicle presentation. `street_life.gd` holds a weak state reference and cached nine-chunk tours. `agent_route.gd` combines cached routes, local spatial avoidance and timed stuck recovery for soldiers/civilians.

HQ geometry includes three bays, 160-unit driveway and road access; roads are 160 wide with right-hand offsets of 36. Near actors use full motion/physics, medium AI updates at 0.25 seconds, distant records at strategic ticks of 0.5 seconds. Maximum physical battle soldiers are 12/side, 24/battle, 40/global; fleet vehicles 12. The existing global actor population cap also applies. Live map/command panels virtualize presentation while strategic time continues. See [REPORT-v080](REPORT-v080.md) for verification and limitations.

The following sections are retained architecture history.

# v0.7 current user override

See [REPORT-v07.md](REPORT-v07.md) for the current 3x3-province/live-map implementation. This version was built without tests at the explicit user request. The v0.6 descriptions and test results below are historical and do not validate v0.7.

# Current architecture

v0.6 strategic state, persistence, death and sandbox continuation supersede the historical lifecycle descriptions below. See [STRATEGY.md](STRATEGY.md) for the current implementation. Earlier sections are retained as architecture history, including the pre-v0.6 world-reset behavior.

# v0.2 architecture

`game.gd` owns run state and orchestration, not world generation or interface layout. New runs replace the world subtree and reset cash, weapon levels, exploration, loot, effects and controls. Explicit `--seed=N` reproduces the first world; death retry chooses a new seed.

## Modules

- `input_router.gd`: independently owned touch IDs; cancellation/release, real versus emulated mouse, viewport-relative touch regions. `_input` always receives releases; GUI consumes controls before `_unhandled_input`. An additional GUI geometry guard rejects HUD/TALK presses. Focus/application pause resets all input. Touch-to-mouse emulation remains available to GUI controls.
- `world/world_data.gd`: deterministic pure seed data, 16×16 chunks at 800 units, four primary biomes, seven extensible configurations, river, mandatory NPC locations and guaranteed crossroads.
- `world/world_runtime.gd`: nearby chunk lifetime, explored cells, population epochs, camera-aware spawn rejection, bounded actor counts and fixed river/boundary collision. Normal streaming creates at most one new outer chunk per frame; forced synchronous streaming exists for setup/debug fixtures.
- `world/chunk.gd`: local presentation, collision, merchants, rasterized 40-unit AStar navigation and cross-chunk exit steering.
- `world/building.gd`: seeded room partitions/furniture mirroring, open doorway/corridor, walls and occluders, roof visibility hysteresis/fade.
- `actor.gd`: motion, damage, actual animation frames, attack windup, FOV/LOS observations, persistent hostility and last-seen search. Configurable perception/path update intervals bound AI cost.
- `projectile.gd`: swept segment collisions; fixed log/axe/blueprint courses; compact lateral rocket launch, ignition, bounded guidance, course lock and finite lifetime. Rocket mask is player-only; ordinary projectiles also test world geometry. A spent flag prevents duplicate damage.
- `systems/asset_bank.gd`: immutable textures retained across unloads to prevent repeated texture decoding during traversal.
- `systems/atmosphere.gd`: CanvasModulate, variable rain/fog, rain audio, 14 pooled PointLight2D sources (10 building/window candidates, four short dynamic lights), three closest shadowed building lights.
- `systems/npc.gd`, `trade.gd`, `interface.gd`, `finale.gd`: neutral animation, transactional upgrades, viewport-aware HUD/map/shop/comic, and the actual timed boarding/takeoff state.

## Bounds and persistence

At most nine chunks, 48 population enemies, 100 projectiles, 400 transient particles and 160 coin positions. Population/visit metadata is bounded by 256 chunks. Three-chunk distance makes an unloaded territory eligible for a fresh epoch; rapid short revisits do not instantly refill a fight. Local merchants unload with their chunk. Trump and the main keeper belong to the persistent run subtree and are never replaced by ordinary population streaming. Trump has no damage endpoint. A later death destroys the whole old run intentionally.

Texture caching retains immutable assets, not old actor/world instances. Original source atlases and documentation are excluded from APK resources. No runtime network services or LLM calls.

# v0.3 migration

The v0.2 module descriptions above describe the foundation. v0.3 adds:

- `combat/tactics.gd`: seeded flank slots, cached separation, FOV/LOS memory updates, per-attack trajectory checks (all three fan rays), cover-adjacent firing positions, finite dodge and counter windows. It never refreshes hidden target coordinates. `actor.gd` orchestrates character animation and the lumberjack charge phases.
- `combat/impacts.gd`: physical knockback independent of steering, relative-velocity collision damage and per-pair suppression. Dying enemies retain a short physical impulse rather than losing it on the killing log.
- `combat/abilities.gd`: independent per-owner timers and channel arbitration for engineer deployables and Musk abilities.
- `combat/fields.gd`: run-owned bounded object registry, shield interception, validated convoy routes, finite orbital patterns, reinforcement accounting and distance cleanup.
- `combat/field_object.gd`: temporary object presentation/lifecycle and turret/drone/car/hazard behavior. Physics bodies on destructible deployables forward ray hits to their HP endpoint. Cars use cardinal collision-free road routes, with retries if routes are unavailable; they do not drive through obstacles or teleport to the landing site.
- `world/layouts.gd`: connected tiled footprints and doorway placement. Quest interiors retain v0.2's proven exact boarding/doorway offsets.
- `world/terrain.gd`: world-coordinate mesh colors and repeating UVs, shared at all boundaries; terrain meshes remain owned by chunks for the lifetime of render commands. No independently stretched edge blends.
- `world/navigation.gd`: shared collision raster, connected-component flood and automatic removal of local furniture/divider chokes. Presentation and physical collision are repaired together. Streamed residents are assigned only reachable floor positions with clearance and separation.

World data still precedes streamed presentation and uses deterministic seed-local RNGs. Four warped regional centers replace high-frequency biome sampling. Over 20 seeds the interior connected-region area increased 12.98×, characteristic linear size 3.60× versus the actual v0.2 noise rule. Roads stay within guaranteed free corridors but their rendered edges bend smoothly in world space. Decorative crops do not block navigation.

Caps: nine loaded chunks, 64 streamed population actors, 100 projectiles, 400 particles (140 low quality), 28 deployables, 32 hazards, 160 coins. Reinforcements have a separate 16-actor wave budget within the live population cap and unload by distance. Persistent Trump/keeper and run reset semantics are preserved. Headless tests skip starting looping audio streams, avoiding Dummy backend playback retention; graphical game audio remains enabled normally.

LOW quality reduces optional drawing distance, cereal/flower decoration, rain, particles and shadow/light budgets. It preserves physics, tactical behaviors and warnings. Immutable art remains cached across chunk unloads. Merged collinear walls reduce physical broadphase overhead; cached separation/threat planning avoids full tactical recomputation every tick.


## v0.4 pursuit and civilian systems

`combat/pursuit.gd` owns persistent per-run group/member records independently of chunk presentation. Actor nodes carry stable IDs; unload stores HP, ability budgets and cooldowns before freeing presentation. Death marks the record dead before awarding loot. Static populations have a single generation epoch per run. Virtual records follow a small reserved-road graph, then materialize outside both the actual and smoothed camera view when capacity/clearance permit. No offscreen physical hits or rewards are simulated.

Local sightings/damage and swept near-miss segments share a single non-recursive alarm within 550 world units. Physical LOS still determines vision and attack release. Unseen damage/near-misses raise a local alarm without revealing the hidden current player position or unlocking trail tracking; only a confirmed sighting permits recorded-trail pursuit. After losing sight, groups can sequentially follow a bounded 4096-point movement trail; this deliberate tracking abstraction is distinct from visual perception. Active sprint ends at the player's screen edge, with ranged abilities suspended while running.

`world/route_planner.gd` caches a shared 20-unit clearance grid over loaded chunks, including river/static geometry. It recovers off-center actors to a reachable raster point before turning and supports partial routes. `agent_route.gd` retains paths and advances individual waypoints each physics tick, preventing sprint overshoot; ordinary actors, civilians and electric drones use it. Generation/interior repair retains its separate 40-unit validation raster. Actor progress checks refresh steering/cover and request transport for stranded squads. `world/road_network.gd` supplies an obstacle-aware world graph for abstract pursuit and road vehicles; occupied building rectangles and non-bridge river crossings are excluded.

`combat/pursuit_vehicle.gd` carries up to four existing records, restores their identities/HP on visible disembarkation, delays their attacks, then departs. Reservations prevent ordinary population materialization from consuming passenger slots. Route admission excludes conflicting pursuit/Musk convoy routes. Static blockers stop cars and trigger safe unloading; passengers that cannot unload remain reserved and retry. The global active actor cap stays 64 and pursuit cars stay capped at two. Each group has two successful transport rides per run, consumed on boarding and retained independently of actor presentation. Musk's original finite reinforcement ability remains separate.

Civilian appearance/routine/conversation remains in `systems/npc.gd`, merchant transactions remain in `systems/trade.gd`, and the original finale remains in `systems/finale.gd`. Routine movement uses shared navigation and interior clearance. Painted roads retain per-chunk mesh resources and use world-coordinate UVs; art preparation remains independent from navigation and gameplay.


## v0.5 investigation and persistence

`world/world_data.gd` owns `investigation/case_data.gd`. The case keeps a weak model reference to avoid RefCounted cycles. Generation assigns all district names from seed-dependent permutations, reserves seven accessible legacy-layout buildings and creates permanent witness/evidence IDs before play. Existing target/tavern cells are preserved. District, NPC, document and address facts remain separate from streamed nodes.

The information graph is represented by witness links and each document's `to`/`target` fields. Witnesses and papers have seed-dependent links to real people (the first introductory lead remains stable in role); physical papers offer alternative links; several papers independently reveal the target address. Thus removal of every NPC leaves pre-existing target information. `validate()` checks real buildings, address references, road-component reachability and redundant target sources. Session startup rejects validation failures. This is a bounded seven-witness investigation, not unlimited narrative generation.

`investigation/presentation.gd` creates only the loaded cell's principal witness nodes, roadside paper visuals and sign. Generic residents register deterministic IDs after actual-room navigation repair. Death and dialogue memory live in the case registry; reloading a cell never resurrects a recorded dead resident. Civilian hit bodies forward log damage to NPC state. Original unique keeper/Trump remain protected quest/trading actors.

`systems/interface.gd` presents atlas sheets, scrollable journal and five dialogue topics; it does not own world facts. Input resets at modal boundaries. Gameplay pointer input is captured by `game._input` with explicit HUD hit regions before Control propagation can consume it. Mouse aim uses the event position converted through the canvas inverse. Projectile physics still owns swept hits and camera-boundary clipping.

`investigation/events.gd` manages delayed betrayal, reserves population capacity and uses the existing road planner/pursuit vehicle with persistent passenger IDs. It waits if capacity, roads or vehicle slots are unavailable. Escape/defeat are recorded independently of the underlying chase. No global squad alarm is introduced.

`investigation/save_store.gd` writes a version-1 Godot Variant payload with objects disabled during reading. It flushes a temporary file and atomically renames it. Seed regenerates stable geography/districts; deltas restore people, documents, journal, events, player, coins, explored cells, group/member state, ability timers, vehicles, projectiles and fields. Object references are replaced by IDs. Unknown versions and invalid required/link structure are rejected before changing the session. The prior release had no equivalent disk-save format; no undocumented migration is claimed. This remains a local trusted-file format, not an interchange format or exhaustive corruption recovery system.
