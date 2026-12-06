# Streets and entrances (generation 8)

Open **Test Options → Procedural World · New Seed** or run `godot --path . -- --district-world --seed=42`. The branch leaves the production campaign and APK untouched. Generation 8 uses its own save slot. Generation 7 retains its original layout and save slot.

1. The backbone stays connected and is supplemented by collision-checked neighborhood loops, driveable courts, and less common rural shortcuts. All new segments belong to the same graph as the highway.
2. Road width is independent of its surface. The same shared network can be muddy cedar-clay in Beaver country, current asphalt in Lumberjack country, blue composite and cyan guidance marks in SpaceX, slime in a successfully raided Outcast province, or worn rutted dirt in the neutral villages. Material opacity fades across faction borders instead of cutting the ground off at a chunk edge. Surface variation is visual; it does not change traction or vehicle rules.
3. SpaceX structures that are not full hangars or labs use clean metal module/cargo roofs with industrial floors and furnishings. Quest and service coordinates remain fixed. The catch-all visuals no longer go back to slate houses just because a particular building is not large enough for an authored hangar.
4. Every building in generation 8 gets an exterior porch or ramp drawn from the actual door geometry. The roof fades after crossing it, not just for approaching.
5. Plots can use four orientations. The rotated footprint, room geometry, furniture, art and physical entrance all share one transform. The door faces a walkable connection to the street.

ImageGen assets: four road materials, four approach sprites, two support roofs, and two pieces of campus furniture. The previous lumberjack asphalt and Outcast organic pieces are reused. The workflow draws eight scenes from the actual game, including both sides of a threshold and a ground-level SpaceX module.
