extends RefCounted
# GUI keeps Godot's emulated mouse events; gameplay accepts real mouse events only.
var touch_area=Rect2(0,0,960,540)
var stick_radius=55.0
var left_id=-1
var right_id=-1
var left_origin=Vector2(84,462)
var right_origin=Vector2(876,462)
var movement=Vector2.ZERO
var aiming=Vector2.ZERO
var mouse_active=false
var mouse_down=false
var mouse_press_pending:=false
var mouse_position=Vector2.ZERO
func reset():
 left_id=-1;right_id=-1;movement=Vector2.ZERO;aiming=Vector2.ZERO;mouse_down=false;mouse_active=false;mouse_press_pending=false
func release(event):
 if event is InputEventScreenTouch and (not event.pressed or event.canceled):
  if event.index==left_id:left_id=-1;movement=Vector2.ZERO
  if event.index==right_id:right_id=-1;aiming=Vector2.ZERO
 if event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:mouse_down=false
func feed(event):
 release(event)
 if event is InputEventScreenTouch:
  mouse_active=false;mouse_down=false;mouse_press_pending=false
  if event.pressed and not event.canceled and touch_area.has_point(event.position) and event.position.y>touch_area.position.y+touch_area.size.y*.45:
   if event.position.x<touch_area.get_center().x and left_id<0:left_id=event.index;left_origin=event.position;movement=Vector2.ZERO
   elif event.position.x>=touch_area.get_center().x and right_id<0:right_id=event.index;right_origin=event.position;aiming=Vector2.ZERO
 if event is InputEventScreenDrag:
  mouse_active=false
  if event.index==left_id:movement=((event.position-left_origin)/stick_radius).limit_length()
  if event.index==right_id:aiming=((event.position-right_origin)/stick_radius).limit_length()
 if (event is InputEventMouseMotion or event is InputEventMouseButton) and (left_id>=0 or right_id>=0):return
 if event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION:mouse_active=true;mouse_position=event.position
 if event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT:
  mouse_down=event.pressed;mouse_active=true;mouse_position=event.position
  if event.pressed:mouse_press_pending=true
func firing(consume:=false)->bool:
 var active:bool=(right_id>=0 and aiming.length()>0.2) or mouse_down or mouse_press_pending
 if consume:mouse_press_pending=false
 return active
