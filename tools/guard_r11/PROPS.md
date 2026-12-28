# R11 interactive props and lighting
- New original model and refinement source: tools/art/guard_props_r11/build.py (Blender 4.3.2).
- New material source: build_oak.py, recasts existing sourced oak texture into worn honey and recessed panel versions. Runtime reuses existing normal and roughness textures; triplanar avoids obvious stretched stripes.
- Original caged pendant with 10 ribs, 3 hoops, frosted glass, dark brass, clips and cable. New original anglepoise desk lamp with articulated-form arms, tension hinges, weighted base, shade and separate bulb. Shared room electric state controls both emissive bulbs and indoor lighting; night yard is excluded using existing layer.
- New original wood countertop (1.43×0.56m, height .79m) and cast iron radiator (curved sectional tubes, valves/pipework), plus accessory GLB with small non-stock flask, biscuit tin, utensils, jar and crock.
- Refined cabinet, drawer, telephone and radio based on shipped 3D meshes, reworked materials and geometry. Original cabinet door, dial, handset and radio jewel pivots unchanged, guard-only variant mount; quarry still uses old shared phone.
- Real cabinet/counter/pour/inspection positions adapted to the coordinated R11 contract; water cap coaster and bowl placement aligned. All inventory counts and separate movable stock units unchanged.
- Blender studio asset previews in .r11-work/props/{tea-corner,desk-props,pendant}.png (not game screenshots).
- Root handles exact Godot import and native screenshots. Existing R10 guard light/dog test expanded to R11 room stations and both lamps, counter and articulation pivots, preserving outage and sound regression assertions.
