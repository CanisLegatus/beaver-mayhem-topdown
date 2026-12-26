# Night shift supplies: modeled preview

The delivery feature is a stylistic preview, not AAA sign-off or Android performance validation. It doesn't edit Zhuchka. The courier uses a bespoke sculpted beaver head, eyelids, roughened work cap, custom reflective depot workwear and bag handoff. The base guard-yard skeleton/body and walk cycle are reused, respectively recolored, lightly re-tailored and posed for knock and handoff (not new mocap). The worn service car is adapted from the campaign's existing guard-yard car, not a second model pack.

## Physical assets

- Transparent molded 5 L PET, cap, carrying hoop, level ticks and separately controlled liquid surface. No data-based UI label stands in place of its liquid. The animated refill stages one bent transparent stream to the existing kettle.
- Pine cupboard with hinges and divided shelves, individually placed tea packets and sealed coffee drips, folded package lids. Embossed tin cans with pull tabs, moving food lid and real 3D portion. Sliding storage box with unique visible toy game supply tokens.
- Bakelite rotor with modeled handset, number plate, coil and finger-stop; Thrashers Radio with aerial, grilles, control knobs and addressable physical status jewel. Original label artwork.
- Rear leaf opens around real hinge, not an overlay that occludes the hole. Baked original doorway mesh clipped just in the latch leaf bounds; existing booth shell and roof kept. Granite gutter and pavers, seen exterior lamp, reclaimed materials, bollards and fenced service lane. Night light observes the power state.
- Insulated canvas carrier, sewn edge, handle and zip rails, moving flap; literal delivered pieces by SKU, not a dummy filled icon. Distinct tool poses for facing, door swing and looking into the bag.

## Technical

Nineteen GLBs, roughly 10 MB uncompressed; model parts batched by material per articulated member. Atlas photos are original tile/label art, and metallic/roughness are native material values. Hidden cabinet drawer and bag units aren't rendered while closed. Standalone proofs are captured from Godot Compatibility at 1440×810, using the existing booth assets, not Blender renders. Runtime inventory, pricing, and save data are owned by the separate delivery controller. The standalone scene is a camera/asset QA harness, not a substitute for the actual integrated activity and Android playtest.

## Interface

`GuardSupplyProps.setup(table.space, {"booth": booth, "muted": fn})`, `sync(stock)` with water_ml/tea/coffee/food/ammo, `camera_pose`, `camera_fov`, `hit`, `animate_action`, `show_delivery`, `set_power`, `set_radio_active`. Delivery phases idle/approach/knock/open/leave; normalized approach argument. For packed quantities, water is jug count (0/1), not milliliters. All quantities inside the bag are represented by distinct physical nodes while viewed.
