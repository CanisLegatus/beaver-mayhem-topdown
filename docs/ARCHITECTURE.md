# Architecture

`game.gd` orchestrates scene lifecycle, input routing, HUD/screens, transient effects, loot and navigation queries. `actor.gd` owns CharacterBody2D motion, enemy states, attack cooldowns, damage and sprite presentation. `projectile.gd` owns swept ray collision and flight, including the pure rocket phase function. `level.gd` builds static collision geometry, dressing and floor rendering. `audio.gd` loads the original synthesized bank and exposes music/SFX switches. `balance.gd` centralizes tunable combat parameters.

Collision layers: 1 world, 2 player, 4 enemies. Shots raycast each physics step from previous to next position and are marked spent before applying damage, preventing tunneling and repeated hits. Friendly fire is disabled. Log, axe and blueprint trajectories never consult the player after spawning. Rocket homing consults the player only during its finite guidance phase.

Enemy states: Patrol, Alert, Chase, Attack (windup), Recover and Dead; hit presentation is an independent short flash. Sight uses world-only ray queries. AStarGrid2D provides static-obstacle paths; CharacterBody2D enforces actual collisions and body separation. Runtime state is independent of textures. Weapon variants and economy can be added by extending data/configuration without replacing collision logic.

Restart removes the entire world subtree and creates a new one. UI/audio remain outside the world. Transient loot/effect arrays and touch ownership reset. Tests repeat this lifecycle to detect accumulation.
