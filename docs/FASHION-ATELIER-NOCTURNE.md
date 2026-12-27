# Atelier Nocturne: stage set and seating
Preview only. Preserves existing job entry, deck collision, five rounds, walk/pose QTE timing, scoring and tomatos. The playable catwalk walk extends from z −0.76 to −8.55 without altering its eight-second window. Gallery opening transitions into a tighter full-body follow before the pose.

## Design references
- [Rakuten Fashion Week Tokyo technical floor plans (p. 14)](https://rakutenfashionweektokyo.com/en/wp-content/uploads/2019/11/RakutenFWT2020AW_Participation_Guide_en.pdf#page=14): axial floor plan, facing rows/riser, unblocked stage-to-camera line.
- [Spring Studios, NYFW production venue](https://www.springny.com/blog/fashion-show-venues-nyc-why-top-designers-choose-spring-studios-for-nyfw): blackout and ceiling-mounted rig, split front/back house, makeup and quick change stations. Source Studio 3/4 30ft height, 24ft truss. This project is an intimate smaller club, not a reconstruction.
- [Entec, London Fashion Week](https://www.enteclive.com/portfolio-item/london-fashion-week-2012/): lit runway zones from fixtures on truss, new neutral key mixed with pink/turquoise scenic practicals rather than dropping colored light alone on clothing.
- [PPS Audio Visual, runway production](https://www.ppsaudiovisual.com/post/fashion-show-runway-production-orange-county): performer lit by even front/side light; material edges and backstage entrance clearly navigable.

## Model / native measurements
- Apparent hall footprint 13.0 × 12.8 m. Ceiling underside about 5.09m. Sculpted lighting rigs at 4.74m; Godot focus lights 4.52–4.68m, three overlapping spots and side fill, separately lit dressing practicals.
- Stage 10.48 × 2.43m; top y=0.211m. Player's interactive walk 7.79m / 8s = 0.974m/s, with pose inlaid at z −8.55. Physical collision has 10.50 × 2.40m plate plus sloping threshold. Physics still owns player and path.
- Chair centers ±2.68m and ±4.10m from runway axis, two rows, 1.28m pitch; 0.235m second tier. Closest front spectator foot is about 0.92m from stage edge. Judge stations x −.76/0/.76; jury desk has actual knee space behind a thin modesty panel, a raised footwell top y≈.23m.
- Dressing footprint 8.05 × 8.14m with actual collision for room perimeter, joinery, vanity, stool, clothes rail and cases. Three hinge leaves and one drawer are separate crafted assets; the drawer opens 0.29m. Wardrobe visual rotation returns exactly to starting transforms. Mirror inspect still presents the actual modular model in existing optical orbit mode, not a claim of real-time reflections.
- Runtime GLB 9 mesh nodes, eight original embedded textures. See revision statistics below. Godot mesh LODs enabled. In R3 wide 1280×720 Compatibility/Linux llvmpipe gallery frame with 24 seated spectators, 3 judges + rival: 166 visible draw calls and 229,495 rendered triangles; dressing spawn: 15 calls / 31,880 triangles. These are counts, not measured FPS or Android approval.

## Authorship and captures
Sculta 0.5.1 strict validated 42 positive-volume watertight desk parts. Retained exact Sculta topology in Blender, mapped original ash/brass/stone materials there. All other venue meshes authored and assembled in Blender 4.3; see separately delivered editable source. All reference links inform layout/planning, not copied art or sound. No music, audio or tuning altered by the venue patch. The audience files belong to the separate character pass and are included for combined runtime.
 
Captures named live originate from the actual game test menu and production cameras. Others are labeled in-engine QA viewpoints on identical real geometry. The playtest rig drives round state to repeat the phase; it is not alleged to be a full uninterrupted player recording. For a manually input-driven dress/runway test see fashion_walkthrough.gd; there is no real phone test.

R5: the three hanging coats use the three existing separately authored beaver-runway GLB top meshes. During extraction their rig/body were discarded, sleeves and coat structure were kept, and a display-only lower triangle LOD was baked. In the closet each garment has a hanger, separate material and offset, with no mannequin/body mesh.

R5 GLB statistics (triangles):
01_Runway_room 10 18188
02_Catwalk_and_jury 11 10196
03_Catwalk_seats 4 17088
04_Proscenium 12 12672
05_Dressing_room 16 40764
Cabinet_leaf_0 3 600
Cabinet_leaf_1 5 980
Cabinet_leaf_2 3 600
Cabinet_leaf_3 3 600
TOTAL 67 triangles 101688 images 8
