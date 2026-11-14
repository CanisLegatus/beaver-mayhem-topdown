# Beaver Mayhem v0.4 — The Pursuit

Approved user scope (2026-11-12), extending instruct03.md:

1. Once alerted, enemies sprint to close distance beyond the player screen. Long-distance or obstructed pursuit can use Cybertruck transport. Persistent squads retain identity, HP, hostility and finite ability budgets across chunk unloads. Unloading gives no rewards; killed members cannot regenerate on revisits.
2. Use shared routes across loaded chunks, inflated obstacle clearance, stuck detection, repositioning and transport fallback. Check actual firing trajectories before windup/release.
3. Damage and a nearby swept player projectile trigger awareness. A sighting shares last known information only within the detecting squad, including its unloaded members. Other squads require their own sighting, damage or nearby projectile; combat does not broadcast awareness between squads. Pursuers can follow a bounded recorded movement trail after losing sight; this is an abstract tracking mechanic, not visual perception through geometry.
Player projectiles disappear at the edge of the current camera view and cannot hit or alert enemies beyond it.

4. Expand civilian appearance and routines: villagers, carpenters, cooks and farmers, with walking/reading/work/rest and danger shelter. Preserve trading only for merchants and preserve the original quest/finale.
5. Small squads patrol common waypoint routes with separate formation slots.
6. Replace geometric roads with original illustrated wheel-rut/gravel/verge materials and crossroads, using continuous world coordinates.

Finite transport carries existing squad identities (two successful rides per squad per run, at most two active pursuit vehicles); Musk reinforcement calls remain a separate bounded ability. Warn before lethal vehicle movement and reserve active population capacity for all passengers. Preserve offline Compatibility renderer, Android ARM64 and Linux, prior releases, original art source prompts and measured QA evidence. Run tools/check.sh before Android export. No claims about phone FPS without a measured device.
