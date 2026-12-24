extends RefCounted
## A 3D world fills the real viewport. UI may use the safe physical rectangle,
## or a centered 960×540 legacy design inside it, without shrinking the world.
const DESIGN:=Vector2(960,540)
static func global_safe(room:Control)->Rect2:
 var whole:=room.get_viewport_rect()
 if OS.has_feature("android"):
  var device:=Rect2(DisplayServer.get_display_safe_area())
  var safe:=whole.intersection(room.get_viewport().get_screen_transform().affine_inverse()*device)
  if safe.has_area():return safe
 return whole
static func local_safe(room:Control)->Rect2:
 return Rect2(Vector2.ZERO,room.size).intersection(room.get_global_transform_with_canvas().affine_inverse()*global_safe(room))
static func fit_ui(room:Control,layer:Control,legacy:bool)->void:
 if not is_instance_valid(layer) or not room.is_inside_tree() or room.size.x<2. or room.size.y<2.:return
 var safe:=local_safe(room)
 if not safe.has_area():safe=Rect2(Vector2.ZERO,room.size)
 var factor:=minf(safe.size.x/DESIGN.x,safe.size.y/DESIGN.y) if legacy else 1.
 var extent:=DESIGN if legacy else safe.size
 var origin:=safe.get_center()-extent*factor*.5 if legacy else safe.position
 if not layer.position.is_equal_approx(origin):layer.position=origin
 if not layer.size.is_equal_approx(extent):layer.size=extent
 if not layer.scale.is_equal_approx(Vector2.ONE*factor):layer.scale=Vector2.ONE*factor
static func mount_ui(room:Control,items:Array,legacy:=true)->Control:
 var layer:=Control.new();layer.name="SafeFrameUI";layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);layer.size=DESIGN if legacy else room.size
 room.add_child(layer)
 for item in items:
  if is_instance_valid(item) and item is CanvasItem and item.get_parent()==room:item.reparent(layer,false)
 room.resized.connect(func():fit_ui(room,layer,legacy))
 fit_ui(room,layer,legacy)
 return layer
