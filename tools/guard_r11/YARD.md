# Guard yard R11 — source manifest (27 files)

- Normal Beaver Mayhem, not Graphics Lab; the supplied yard concept is the sole spatial/art reference. Five authored GLB models replaced atomically. Original source PNGs compared byte-for-byte and unchanged (26 verified).
- Concept-aligned front: solid teal corrugated fence, single 1.22m real staff gate, two green bins west, open rusty skip and cage east, six existing physical sacks centered under curved warm pole, drains, seams, cracks, side storage, two street poles, gate head, planted perimeter and separately modeled branching/double-sided leaf geometry.
- Rear: open rear service gate visual and continuous real concrete approach outside it, marked van lane (actual van still uses original east-side service entry), adjacent teal workshop/garage, open workbench with vise and hose, tools, bikes and greenery grouped outside the walk route. Exterior cabin shell is another agent's responsibility.
- Two physical concealed side accesses, real outside→gap→inside navigation and retreat for normal and wave NPCs. Player remains limited to original front gate via existing checkin/checkout movement clamp. Expanded 3.35m side path, dog/van coordinates preserved.
- Rain: actual material copies dampen albedo and reduce roughness under forecast-driven wetness, no global exposure. Guard-only shaded puddles/splash coordinates extend rear and street; expanded roof intercepts rain. Existing quarry weather shader preserved. Native rendering performance/Android FPS not measured.
- Complexity of 5 GLBs (not whole scene):
- keeper-walk-site.glb: 27→40 surfaces, 19,028→31,898 triangles; 3,161,912→6,244,120 source GLB bytes.
- court.glb: 9→10 surfaces, 2,166→2,326 triangles; 2,359,132→3,164,460 source GLB bytes.
- court_detail.glb: 11→20 surfaces, 7,974→17,014 triangles; 1,403,660→2,034,736 source GLB bytes.
- rear_yard_extensions.glb: 60→60 surfaces, 37,678→38,474 triangles; 4,509,276→4,560,492 source GLB bytes.
- waste-yard.glb: 27→35 surfaces, 26,550→109,150 triangles; 5,818,060→14,383,144 source GLB bytes.
- Total: 134→165 material surfaces, 93,396→198,862 triangles, 17,252,040→30,386,952 source bytes. Additional vegetation leaves are actual geometry and collision is excluded on decorative foliage by walker. No device performance claim.
- Evidence: .r11-work/yard/asset-refined-front.png and asset-refined-rear.png are diagnostic Blender renders using actual earlier R11 assets, old temporary R10 hut, controlled lights; **not gameplay and before final side access/dense leaf change**. Real game screenshot runner is parent-owned. Final actual route test updated tests/guard_yard_layout_r10.gd; final integrated Godot 4.7.2 headless execution **6511/6511**, 299 physical colliders. Includes actual solid-gate/expanded rear apron, thief approach/retreat/exterior escape at both side gaps, six sack support and sightline, Zhuchka + van/courier clearance, and actual PBR wetness material binding/darkening. Log: route-geometry-final.log.
- No main/release changes.
