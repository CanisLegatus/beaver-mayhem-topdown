# v0.2 implementation checkpoints

1. Fixed touch/mouse emulation conflict before expansion. Dedicated router separates touch IDs, accepts real desktop mouse only, handles cancellation/focus loss, and excludes HUD/action buttons. Initial eight regression checks passed.
2. Raised enemy HP, damage, projectile speed and attack frequency; actual axe melee is lethal. Compact rocket ignition/guidance retains bounded angular velocity, finite life and real player-only collision while passing ordinary scenery.
3. Replaced the linear yard with deterministic world data and a streamed square runtime. Nine nearby 800-unit chunks are loaded at most; normal movement builds one newly needed outer chunk per frame. Four first-level biomes are implemented; three extension-biome configurations are prepared.
4. Added LOS/FOV and persistent hostility with last-observed memory, bounded new populations after a three-chunk departure, neutral merchants, enterable seeded rooms, furnishings and hysteretic roof fading. Unique Trump lives outside streamed chunk ownership.
5. Added original rocket/vehicle/NPC/furniture/terrain atlases, variable rain, river/bridges, ambience, CanvasModulate, pooled real PointLight2D lights and wall/tree occluders. Trade heals and upgrades actual projectile damage and weapon cooldown.
6. Added four offline comic scripts, portrait comic panels and expressions, exterior boarding paths and a timed Roadster ignition/takeoff before victory. Death restarts the run with a fresh seed, basic weapon and zero money/progress.
7. Integration found and fixed navigation oscillation at chunk exits. A full input-driven bot then completed the entire normal quest on seed 1 without teleports or HP changes. A separate benchmark uses explicit high fixture HP only to keep 48-enemy load running; it is not a survival demonstration.
8. Streaming profiling found repeated texture decoding after unload. A persistent immutable texture bank reduced the measured worst chunk creation in the 96-visit Linux fixture from roughly 70 ms to roughly 1.1 ms. Static memory and instance bounds were checked. Phone performance remains unverified.

Final verification evidence, exact commands, measurements and limitations are recorded in TESTING.md and the v0.2 evidence directory.
