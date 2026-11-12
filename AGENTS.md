# Beaver Mayhem

Work only in this project. Godot 4, GDScript, Compatibility renderer, offline Android ARM64 and Linux.

Current specification: `instruct6.md` (Faction Wars / living world). Preserve working investigation/world/combat behavior from `instruct05.md`, `instruct04.md`, `instruct03.md`, and trading, quests, comics and Roadster from v0.2. Historical specifications remain reference material; the current specification supersedes conflicts.

Keep the existing 16×16 world of 800-unit chunks. Never shrink the gameplay world for simulation or tests. Keep deterministic data, streamed presentation, AI, combat, input, UI, trading and finale modular. Strategic state belongs to `scripts/strategy/world_state.gd`, independent of scene lifetime. One operation has one combat authority: physical battles suspend abstract casualty resolution. Preserve soldier IDs, wounds, losses, unique characters and the investigation's redundant physical evidence.

Keep real input-to-projectile damage working. Preserve the static atlas without player positions, GPS or live NPC/quest markers. Political reports are a separate, dated intelligence view. Death respawns the player without resetting world progress. Save versioned state atomically; validate before changing the session and preserve old saves when migration fails.

Run headless import and `tools/check.sh` before Android export. This includes 100-seed investigation and strategy validation, extended simulation, physical faction scenarios, capture input playthrough and the physical hunt. Record actual checks and limitations. Do not claim phone performance, touch ergonomics or 60 FPS without measurement on the relevant device.

Publish verified Linux and ARM64 artifacts with SHA-256 to a new release; retain all prior releases. APKs, executable builds, caches and signing keys must not be committed. Android debug/test signing must be identified accurately. Do not destroy unrelated uncommitted work or force-push.
