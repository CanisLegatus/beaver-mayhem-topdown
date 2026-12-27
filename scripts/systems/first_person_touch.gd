extends RefCounted
## Floating split-touch input for first-person spaces. Angles and body
## collision are owned by the scene; only thumb capture is shared.
const Radius:=52.
const Deadzone:=5.
const MoveSplit:=.42
const StickArt=preload("res://scripts/jobs/guard_walk_stick.gd")
var move_id:=-1
var look_id:=-1
var mouse_look:=false
var axis:=Vector2.ZERO
var origin:=Vector2.ZERO
var pad:Control

func install(host:Control)->void:
 pad=StickArt.new()
 pad.size=Vector2.ONE*104.
 pad.mouse_filter=Control.MOUSE_FILTER_IGNORE
 pad.z_index=1
 host.add_child(pad)
 pad.hide()

func reset()->void:
 move_id=-1;look_id=-1;mouse_look=false;axis=Vector2.ZERO
 if is_instance_valid(pad):
  pad.axis=axis
  pad.hide()

func release(index:int)->void:
 if index==move_id:
  move_id=-1;axis=Vector2.ZERO
  if is_instance_valid(pad):
   pad.axis=axis
   pad.hide()
 if index==look_id:look_id=-1

func event(e:InputEvent,size:Vector2,offset:Vector2,can_walk:bool,look:Callable)->bool:
 if e is InputEventScreenTouch:
  if not e.pressed or e.canceled:
   var ours:bool=e.index in [move_id,look_id]
   release(e.index);return ours
  # The left finger is reserved for locomotion when available; the right
  # finger can keep looking even while the left one drags across the split.
  var left:bool=e.position.x<size.x*MoveSplit
  if can_walk and left and move_id<0 and e.index!=look_id:
   move_id=e.index;origin=e.position;axis=Vector2.ZERO
   if is_instance_valid(pad):
    pad.position=offset+origin-pad.size*.5;pad.axis=axis;pad.show()
   return true
  if (not left or not can_walk) and look_id<0 and e.index!=move_id:
   look_id=e.index;return true
 if e is InputEventScreenDrag:
  if e.index==move_id:
   var reach:Vector2=e.position-origin
   var dist:=reach.length()
   axis=reach.normalized()*clampf((dist-Deadzone)/(Radius-Deadzone),0.,1.) if can_walk and dist>Deadzone else Vector2.ZERO
   if is_instance_valid(pad):pad.axis=axis
   return true
  if e.index==look_id:
   look.call(e.relative);return true
 if e is InputEventMouseButton and e.device!=InputEvent.DEVICE_ID_EMULATION and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
  mouse_look=e.pressed;return true
 if e is InputEventMouseMotion and e.device!=InputEvent.DEVICE_ID_EMULATION and mouse_look:
  look.call(e.relative);return true
 return false

static func direction(thumb:Vector2)->Vector2:
 return (thumb+Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))).limit_length()

static func eye_between(previous:Vector3,current:Vector3)->Vector3:
 return previous.lerp(current,clampf(Engine.get_physics_interpolation_fraction(),0.,1.))
