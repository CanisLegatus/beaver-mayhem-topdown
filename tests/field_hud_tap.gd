extends RefCounted
## Traverse the same press/release and captured-target path as a player, not
## the stock Button signal that the field HUD deliberately disconnects.
static func tap(button:Button)->void:
 var tree:=button.get_tree()
 var viewport:=button.get_viewport()
 var point:=button.get_global_rect().get_center()
 if not button.is_visible_in_tree() or button.disabled or not viewport.get_visible_rect().has_point(point):
  push_error("Field HUD target was not tappable: "+button.text)
  return
 for down:bool in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.index=3;event.position=point;event.pressed=down
  viewport.push_input(event,true)
  # Releasing a scene exit can remove its Button synchronously.
  await tree.process_frame
