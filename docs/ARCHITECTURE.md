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
