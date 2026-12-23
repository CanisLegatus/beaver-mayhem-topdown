# The window keeper’s salt relic

The editable, original decorative prop is `yard_salt.sculta` (Sculta 0.4.7). 111 closed sculpted pieces including the keeper's stitched coat cuffs and paws. No Godot primitive meshes. The native skinned scene has 18,684 triangles in 14 material batches, hidden with the animation player disabled outside the yard. Shared wood and cloth textures are already shipped with the booth.

Rebuild the GLB with `sculta eval --strict --scene --pivot origin --out /tmp/yard_salt.glb yard_salt.sculta`. With the project's Godot 4.7.2, run `godot --headless --path . -s "$PWD/tools/guard_salt/bake.gd" -- /tmp/yard_salt.glb res://assets/jobs/guard/salt_keeper.scn`. Shipping game needs neither tool nor GLB. Sound credits are located in assets/jobs/guard/SALT-CREDITS.md.

Playtest: ordinary main menu → Test options → Тестовые смены → Охранник помойки → Во двор. «К прицелу» raises the item from the lower right to a center-fixed first-person view. Swipe to turn the camera. The seated position is retained; FOV eases from 56 to 44. While a visitor holds the sack the single-attempt button becomes available. A miss costs the sack when the visitor clears the yard; a hit recovers it. A visitor who hasn't reached the sack can still be stopped using existing guard actions. Weather, FreeCell, Zhuchka's cooldown and garden traffic are separate from this timing challenge.

Godot Skeleton3D: Prop plus three independently posed joints on each side (sleeve, wrist and pads), weighted shoulders/wrists/fingers. Five native AnimationPlayer clips: rest, raise, settle, response and lower. Screenshots must come from the public menu and not a studio render.
