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
