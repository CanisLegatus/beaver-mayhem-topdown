# Beaver Mayhem kitchen stock
Original meshes authored and baked in Blender 4.3.2; game uses only four compressed native Godot mesh banks. No mesh generation, material baking, or support ray scans during ordinary gameplay. Surface color uses per-vertex pigment with shared PBR finishes; no new texture or sound files.
 
- **New modeled dishes:** mixing bowl, small bowl, large bowl, soup bowl, dinner plate, pot lid.
- **New modeled fresh food:** three eggs, potato, onion, carrot, chicken breast, bay leaves, fresh greens.
- **New modeled packages and supplies:** milk carton, flour and sugar bags, vermicelli pack, water and oil bottles, pepper and salt containers, soap pump, butter packet and two-layer sponge.
- **Retained authored objects:** pan, pot, mug, knife, whisk, ladle, spatula, fork, spoon and teaspoon. Fixed station models still mount onto the same tagged colliders.
- **New ancillary meshes:** a fluted regulator on both burners, seven sliced-food species, pancake with individually tinted faces and a low meniscus. Water jets and vapor remain effects; not physical props. Kitchen structural planes, trims, and invisible colliders are not part of this stock replacement.

Rebuild in an isolated checkout with Blender and Godot 4.7.2:
```sh
blender -b -t 2 -P tools/interior_craft/kitchen_stock.py -- /absolute/staging
godot --headless -s tools/interior_craft/pack_kitchen_stock.gd -- /absolute/staging
godot --headless --fixed-fps 60 -s tests/kitchen_support.gd
```
The support audit traces actual rendered triangles at stock poses. Copy the reported BAKED map into STOCK_REST_Y in stage.gd when changing geometry. Runtime ignores the offline probe. Kitchen contacts, mixture volumes, temperatures, and controls retain the existing gameplay state.

Use `godot --headless --fixed-fps 60 -s tests/kitchen_stock_checks.gd` for model/cooked output checks, `tests/kitchen_direct.gd -- release` (add `pc` for mouse), and `tests/kitchen_stock_proof.gd -- release capture=/path` with a graphics backend for close-ups through the real entrance.
