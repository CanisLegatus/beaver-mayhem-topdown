extends Node
## One actual standing body in the same guard SubViewport. Colliders are
## built once from modeled geometry and purpose-built static furniture proxies.
## Rendering meshes and interaction targets remain independent of walk collision.
const Stick=preload("res://scripts/jobs/guard_walk_stick.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
const Site=preload("res://scripts/jobs/guard_walk_site.gd")
const MASK:=1<<25
const STAND:=Vector3(1.02,0.,-3.34)
# The authored right leaf sits in the real depot perimeter, not at a
# scene transition trigger hidden in the middle of the yard.
const GATE_PIVOT:=Vector3(5.76,0.,-18.68)
const GATE_TARGET:=Vector3(5.15,1.14,-18.68)
const ARRIVAL:=Vector3(5.04,0.,-19.63)
const CROSS_EXIT_Z:=-19.20
const FRONT_YARD:=Rect2(-7.72,-18.67,15.44,12.85)
const CHAIR:=Vector3(.02,.74,-3.28)
# Same world-space stick convention as Копатель. A comfortable indoor
# walking pace without making the much smaller booth hard to steer in.
const WALK_SPEED:=2.05
# One physical heel strike per step, not a 0.36m shuffled sound loop.
# At full stick the 0.88m stride yields 2.33 steps/s, a brisk walk.
const STEP_DISTANCE:=.88
const EYE_HEIGHT:=1.56
const STICK_RANGE:=52.
const STICK_DEAD_ZONE:=5.
const MOVEMENT_WIDTH:=.42
const FOOT_BANKS={
 "wood":[preload("res://assets/audio/jobs/guard/foley/step_wood_1.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_2.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_3.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_4.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_5.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_6.ogg")],
 "stone":[preload("res://assets/audio/street/step_stone_a.ogg"),preload("res://assets/audio/street/step_stone_b.ogg"),preload("res://assets/audio/street/step_stone_c.ogg"),preload("res://assets/audio/street/step_stone_d.ogg"),preload("res://assets/audio/street/step_stone_e.ogg"),preload("res://assets/audio/street/step_stone_f.ogg")],
 "earth":[preload("res://assets/audio/street/step_grass_a.ogg"),preload("res://assets/audio/street/step_grass_b.ogg"),preload("res://assets/audio/street/step_grass_c.ogg"),preload("res://assets/audio/street/step_grass_d.ogg"),preload("res://assets/audio/street/step_grass_e.ogg"),preload("res://assets/audio/street/step_grass_f.ogg")]}
var t
var head
var body:CharacterBody3D
var pad:Control
var button:Button
var site
var step_audio:AudioStreamPlayer3D
var rng:=RandomNumberGenerator.new()
var active:=false
var suspended:=false
var pointer:=-2
var stick_origin:=Vector2.ZERO
var axis:=Vector2.ZERO
var input_paused:=false
var previous_position:=STAND
var current_position:=STAND
var foot_bob:=0.
var ground_query:=PhysicsRayQueryParameters3D.new()
var support_y:=0.
var step_support_valid:=false
var vehicle_visible:=false
var courier_visible:=false
var pace:=0.
var total_distance:=0.
var collider_count:=0
var outdoor:=false
var foot:=-1
var physical_steps:=0
var saved:=Transform3D.IDENTITY
var saved_pos:=Vector3.ZERO
var ignore_node:Node
var _ready_collision:=false
var support_samples:=0
var min_support:=INF
var max_support:=-INF
var vehicle_collider:CollisionShape3D
var courier_collider:CollisionShape3D
var gate:Node3D
var gate_open:=false
var gate_tween:Tween
var gate_opened_for_exit:=false
var crossed_exit:=false
var crossed_entrance:=false

func setup(table,controller)->void:
 t=table;head=controller
 button=t._button("Встать",Rect2(161,488,90,48),_toggle)
 button.name="GuardWalkToggle"
 pad=Stick.new();pad.size=Vector2(120,120)
 pad.mouse_filter=Control.MOUSE_FILTER_IGNORE;t.add_child(pad)
 pad.hide()
 site=Site.new();t.space.add_child(site);site.setup(t)
 body=CharacterBody3D.new();body.name="PhysicalGuard"
 body.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
 body.collision_layer=0;body.collision_mask=MASK
 t.space.add_child(body);body.position=STAND
 var shape:=CollisionShape3D.new();shape.position.y=.81
 var capsule:=CapsuleShape3D.new();capsule.radius=.16;capsule.height=1.30
 shape.shape=capsule;body.add_child(shape)
 step_audio=AudioStreamPlayer3D.new();step_audio.unit_size=1.;step_audio.max_distance=5.
 step_audio.volume_db=-18.;step_audio.bus=&"SFX";body.add_child(step_audio)
 rng.seed=hash([int(t.night.seed),"walk-foley"])
 # Build bounded static collision immediately, as part of the prewarm.
 # Rebind the authored moving leaves before static shell collision.
 var portals:Node3D=t.cozy.portals
 if is_instance_valid(portals):
  portals.table=t
  for mesh:MeshInstance3D in portals.moving_meshes:_mesh_one(mesh,true)
 _mesh_collision(t.booth)
 for child in t.cozy.get_children():
  if child!=t.cozy.dog and child is Node3D:_mesh_collision(child)
 var props=t.supply.props
 for mesh:MeshInstance3D in props.door.find_children("*","MeshInstance3D",true,false):_mesh_one(mesh,true)
 for n in [props.door,props.cabinet,props.jug,props.drawer,props.court,props.court_detail_model,props.court_backdrop_model,props.rear_extensions]:
  _mesh_collision(n)
 # This supplies the solid fence, garage walls and other layered environment.
 for n in props.get_children():
  if n is Node3D and (String(n.name).to_lower().contains("court")) and n!=props.court:_mesh_collision(n)
 # Roots of the authored front yard and existing set dressing, not moving raiders.
 for n in t.yard.get_children():
  if String(n.name).begins_with("Craft_") or String(n.name).to_lower().contains("waste-yard"):
   _mesh_collision(n)
 # Some glTF roots have importer-generated names. The first mesh-bearing child
 # of GuardYard is always the authored yard, preceding its decorative mounts.
 if t.yard.get_child_count()>0:_mesh_collision(t.yard.get_child(0))
 _mount_perimeter_gate()
 _mesh_collision(site.art)
 var infill:Variant=t.yard.get("perimeter_infill")
 if is_instance_valid(infill):_mesh_collision(infill)
 var gate_leaves:Variant=props.get("vehicle_gate_leaves")
 if gate_leaves is Array:
  for mesh:MeshInstance3D in gate_leaves:_mesh_one(mesh,true)
 var rear_perimeter:Variant=props.get("rear_perimeter")
 if is_instance_valid(rear_perimeter):_mesh_collision(rear_perimeter)
 # Moving game actors retain their real meshes and separate physical bounds.
 vehicle_collider=_dynamic_box(props.car,Vector3(3.35,1.27,1.57),.65)
 courier_collider=_dynamic_capsule(props.courier,.24,1.42,.74)
 _dynamic_capsule(t.cozy.dog,.175,.42,.23)
 vehicle_visible=props.car.visible
 courier_visible=props.courier.visible
 vehicle_collider.set_deferred("disabled",not vehicle_visible)
 courier_collider.set_deferred("disabled",not courier_visible)
 ground_query.collision_mask=MASK
 _ready_collision=true

func _dynamic_box(target:Node3D,size_:Vector3,y:float)->CollisionShape3D:
 var shape:=BoxShape3D.new();shape.size=size_
 return _actor_collision(target,shape,y)

func _dynamic_capsule(target:Node3D,radius:float,height:float,y:float)->CollisionShape3D:
 var shape:=CapsuleShape3D.new();shape.radius=radius;shape.height=height
 return _actor_collision(target,shape,y)

func _actor_collision(target:Node3D,shape:Shape3D,y:float)->CollisionShape3D:
 var solid:=AnimatableBody3D.new();solid.name="WalkActorCollision"
 solid.collision_layer=MASK;solid.collision_mask=0
 var c:=CollisionShape3D.new();c.shape=shape;c.position.y=y
 solid.add_child(c);target.add_child(solid)
 collider_count+=1
 return c

func _mesh_collision(n:Node)->void:
 if not is_instance_valid(n):return
 # The imported furniture batches contain dozens of unrelated objects by
 # material. Their concave AABBs cover the whole room, despite a single
 # player's contact with one piece. Use the authored geometry dimensions,
 # not one AABB per material batch (which would block the whole room).
 if String(n.name)=="keeper-furnishings-r11":
  _furnishing_collision(n)
  return
 if n is MeshInstance3D:_mesh_one(n)
 for child:Node in n.find_children("*","MeshInstance3D",true,false):_mesh_one(child)

func _furniture_box(parent:Node3D,label:String,center:Vector3,size_:Vector3)->void:
 var shape:=BoxShape3D.new()
 shape.size=size_
 _furniture_shape(parent,label,center,shape)

func _furniture_shape(parent:Node3D,label:String,center:Vector3,shape:Shape3D)->void:
 var solid:=StaticBody3D.new()
 solid.name="WalkProxy_"+label
 solid.position=center
 solid.collision_layer=MASK;solid.collision_mask=0
 var c:=CollisionShape3D.new()
 c.shape=shape;solid.add_child(c);parent.add_child(solid)
 collider_count+=1

func _furnishing_collision(n:Node3D)->void:
 if n.has_meta("guard_furniture_proxy"):return
 n.set_meta("guard_furniture_proxy",true)
 # Dimensions in metres from .r11-work/cabin/model_r11.py. The main
 # desk keeps a knee opening; its tabletop and pedestals are independent.
 _furniture_box(n,"DeskTop",Vector3(0,.762,-3.905),Vector3(2.014,.076,.85))
 _furniture_box(n,"DeskLeft",Vector3(-.743,.380,-3.925),Vector3(.474,.710,.744))
 _furniture_box(n,"DeskRight",Vector3(.641,.380,-3.925),Vector3(.650,.710,.744))
 var chair:=CylinderShape3D.new()
 chair.radius=.29;chair.height=.96
 _furniture_shape(n,"WorkChair",Vector3(0,.492,-3.28),chair)
 _furniture_box(n,"DogGameTop",Vector3(1.65,.377,-2.25),Vector3(.64,.058,.62))
 for sx in [-1,1]:
  for sz in [-1,1]:
   _furniture_box(n,"DogTableLeg",Vector3(1.65+sx*.259,.183,-2.25+sz*.246),Vector3(.077,.335,.078))
 _furniture_box(n,"DogPlayerSeat",Vector3(.94,.244,-2.25),Vector3(.37,.055,.40))
 _furniture_box(n,"DogPlayerBack",Vector3(.751,.431,-2.25),Vector3(.067,.37,.378))
 # The outer lips and vertical posts bound the shelf in the passage; a
 # single body for the standing envelope doesn't affect storage actions.
 _furniture_box(n,"UtilityShelf",Vector3(-2.328,.472,-1.935),Vector3(.463,.895,1.43))
 # Preserve underfoot rug height, leave its decorative millimetre fringe
 # and the similarly shallow dog cushion non-obstructive for walking.
 for mesh:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
  if String(mesh.name).ends_with("Floor runner"):_mesh_one(mesh)
  else:mesh.set_meta("guard_walk_collider",true)

func _mount_perimeter_gate()->void:
 gate=Node3D.new();gate.name="GuardPerimeterRightGate";t.space.add_child(gate);gate.position=GATE_PIVOT
 # Reuse the pre-existing authored metal gate, including latch, rails and
 # wire. Its stationary concrete shoes and the rest of the perimeter stay.
 for mesh:MeshInstance3D in site.art.find_children("*","MeshInstance3D",true,false):
  if not (String(mesh.name).begins_with("Walkable service perimeter") or String(mesh.name).begins_with("Guard gate leaf")) or mesh.mesh==null:continue
  var pose:=mesh.transform
  var ancestor:=mesh.get_parent() as Node3D
  while ancestor!=t.space and is_instance_valid(ancestor):
   pose=ancestor.transform*pose
   ancestor=ancestor.get_parent() as Node3D
  assert(ancestor==t.space)
  var bounds:=pose*mesh.get_aabb()
  if bounds.position.x<4.43 or bounds.end.x>5.88 or absf(bounds.get_center().z-GATE_PIVOT.z)>.15 or bounds.end.y<.35:continue
  mesh.owner=null;mesh.reparent(gate,false)
  mesh.transform=gate.transform.affine_inverse()*pose
  _mesh_one(mesh,true)

func _mesh_one(mesh:MeshInstance3D,movable:=false)->void:
 if mesh.has_meta("guard_walk_collider") or mesh.mesh==null:return
 # Stock is inspected/collected through explicit interaction targets.
 # Individual sealed packets and coins in the storage drawer do not block
 # the player. Keep their cabinets, drawers and moving leaves physical.
 if not movable and String(mesh.get_parent().name) in ["TeaPacket","DripPacket","Token"]:
  mesh.set_meta("guard_walk_collider",true)
  return
 var name_lower:=String(mesh.name).to_lower()
 for suffix:String in ["leaf2","leaf3","leaves","flower","yellowflower"]:
  if name_lower.ends_with(suffix):return
 if mesh.is_inside_tree():
  var bounds:=mesh.global_transform*mesh.get_aabb()
  if bounds.end.x< -8.4 or bounds.position.x>8.4 or bounds.end.z< -19.3 or bounds.position.z>6.1:return
 # create_trimesh_shape already returns null for empty and non-triangle
 # meshes. Do not copy every triangle to GDScript just to ask if any exist.
 var shape:=mesh.mesh.create_trimesh_shape()
 if not shape:return
 shape.backface_collision=true
 var solid:PhysicsBody3D=AnimatableBody3D.new() if movable else StaticBody3D.new()
 if movable:solid.set("sync_to_physics",false)
 solid.name="WalkCollision";solid.collision_layer=MASK;solid.collision_mask=0
 var c:=CollisionShape3D.new();c.shape=shape;solid.add_child(c);mesh.add_child(solid)
 mesh.set_meta("guard_walk_collider",true);collider_count+=1

func standing()->bool:return active or suspended

func _set_outdoor(value:bool)->void:
 outdoor=value;t.night.outside=value
 if is_instance_valid(t.sound):t.sound.outside(value)

func _supervise_view()->void:
 var p=t.supply.props
 p.walk_present=active or suspended
 p.walk_outside=p.walk_present and outdoor
 # Visibility follows state; do not rebuild the UI or submit setters while
 # looking at the same unchanged door/walk state.
 if p.walk_present and not t.yard.visible:t.yard.show()

func _can_move()->bool:
 return active and t.tea.phase!="sip" and not input_paused and not t.view_in_motion and not t._guard_asleep() and t.is_visible_in_tree() and not t.supply.open_now() and not t.coffee_view and not t.coffee_discard_view and not t.diagnostic_view and (not t.has_method("guard_overlay_open") or not t.guard_overlay_open())

func _release_stick()->void:
 axis=Vector2.ZERO
 pointer=-2
 if is_instance_valid(pad) and pad.visible:pad.hide()

func refresh(blocked:bool,can_look:bool)->void:
 var usable:bool=not t._guard_asleep() and not t.view_in_motion and not blocked
 button.hide() # the primary action owns standing and seated interaction
 var caption:="Сесть" if active else "Встать"
 if button.text!=caption:button.text=caption
 if not usable or not active:_release_stick()
 if active:
  for b:Button in [t.undo_button,t.stack_button,t.reset_button,t.new_button,t.book_button]:
   if b.visible:b.hide()
  var heading:="ДВОР" if outdoor else "СТОРОЖКА"
  if t.title_label.text!=heading:t.title_label.text=heading
 _supervise_view()

func _reset_motion(at:Vector3)->void:
 body.position=at
 body.velocity=Vector3.ZERO
 previous_position=at
 current_position=at
 support_y=at.y
 step_support_valid=false
 foot_bob=0.
 pace=0.

func arrive_for_shift()->void:
 if not _ready_collision:return
 _reset_motion(ARRIVAL)
 active=true;suspended=false;head.looking=true;head.peeking=false
 var eye:=ARRIVAL+Vector3.UP*EYE_HEIGHT
 var goal:=Transform3D(Basis.looking_at(GATE_TARGET-eye,Vector3.UP),eye)
 head._angles(goal.basis);head.wanted=goal;t.camera.transform=goal;t.camera.fov=65.
 _set_outdoor(true)
 _supervise_view()

func can_sit()->bool:
 return not outdoor and horizontal(body.position,CHAIR)<1.50 and body.position.x>-.15 and body.position.z< -2.53

func _toggle()->void:
 if t.view_in_motion or t._guard_asleep():return
 if active:sit()
 else:stand_up()

func stand_up()->void:
 # Explicitly standing from Zhuchka's chair starts in that chair's aisle,
 # not the main desk or the preinspection position.
 var dog_seat:bool=t.dog_view and not active
 if (standing() and not dog_seat) or not _ready_collision:return
 var start:Transform3D=t.camera.transform
 var stand_at:=Vector3(start.origin.x,0.,start.origin.z) if dog_seat else STAND
 if dog_seat:suspended=false
 t._switch_guard_view("desk",false)
 t.camera.transform=start
 head.looking=true;head.peeking=false;head.wanted=start
 t.view_in_motion=true
 var upright:=Transform3D(Basis(Vector3.UP,head.yaw),Vector3(start.origin.x,EYE_HEIGHT,start.origin.z))
 var goal:=Transform3D(upright.basis,stand_at+Vector3.UP*EYE_HEIGHT)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.camera_tween=t.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 var chair_source:Vector3=Vector3(start.origin.x,CHAIR.y,start.origin.z) if dog_seat else CHAIR
 t.supply.props.play_interaction("cloth",chair_source,-18.)
 t.camera_tween.tween_property(t.camera,"transform",upright,.42)
 t.camera_tween.parallel().tween_callback(t.supply.props.play_interaction.bind("chair_stand",chair_source,-10.)).set_delay(.08)
 t.camera_tween.tween_property(t.camera,"transform",goal,.58)
 t.camera_tween.parallel().tween_property(t.camera,"fov",65.,.58)
 t.camera_tween.tween_callback(func():
  _reset_motion(stand_at)
  active=true;suspended=false;head.looking=true
  head._angles(goal.basis);head.wanted=goal
  t.view_in_motion=false;_set_outdoor(false);t._refresh_watch())

func sit()->void:
 if not active or not can_sit():return
 active=false;_release_stick()
 var goal:Transform3D=t.table_transform
 t.view_in_motion=true
 var mid:=Transform3D(goal.basis,STAND+Vector3.UP*EYE_HEIGHT)
 var over:=Transform3D(goal.basis,Vector3(goal.origin.x,EYE_HEIGHT,goal.origin.z))
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.camera_tween=t.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.camera_tween.tween_property(t.camera,"transform",mid,.42)
 t.camera_tween.tween_property(t.camera,"transform",over,.5)
 t.camera_tween.tween_callback(t.supply.props.play_interaction.bind("cloth",CHAIR,-18.))
 t.camera_tween.tween_property(t.camera,"transform",goal,.36)
 t.camera_tween.parallel().tween_callback(t.supply.props.play_interaction.bind("chair_sit",CHAIR,-9.)).set_delay(.36)
 t.camera_tween.parallel().tween_property(t.camera,"fov",56.,.36)
 t.camera_tween.tween_callback(func():
  t.view_in_motion=false
  t._switch_guard_view("desk",false)
  _set_outdoor(false);t._refresh_watch()
  t._resume_parked_solo_from_chair())

func suspend()->void:
 if not active:return
 saved=t.camera.transform;saved_pos=body.position
 suspended=true;active=false;_release_stick()

func resume()->void:
 if not suspended:return
 var current:Transform3D=t.camera.transform
 t._switch_guard_view("desk",false);t.camera.transform=current
 t.view_in_motion=true
 if t.camera_tween:t.camera_tween.kill()
 t.camera_tween=t.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.camera_tween.tween_property(t.camera,"transform",saved,.56)
 t.camera_tween.parallel().tween_property(t.camera,"fov",65.,.56)
 t.camera_tween.tween_callback(func():
  _reset_motion(saved_pos);head.wanted=saved
  head._angles(saved.basis);head.looking=true;head.peeking=false;head.has_history=false
  suspended=false;active=true;t.view_in_motion=false
  _set_outdoor(not _inside(body.position));t._refresh_watch())

func abandon_focus()->void:
 suspended=false

func _inside(p:Vector3)->bool:return absf(p.x)<2.65 and p.z>-4.40 and p.z<-.90

static func horizontal(a:Vector3,b:Vector3)->float:return Vector2(a.x-b.x,a.z-b.z).length()

func _physically_near_door()->bool:
 return active and absf(body.position.z-Props.DOOR_AT.z)<1.25 and absf(body.position.x)<1.20

func near_door()->bool:return _physically_near_door()

func near_gate()->bool:
 return active and outdoor and is_instance_valid(gate) and gate.get_child_count()>0 and horizontal(body.position,GATE_TARGET)<2.05

func gate_action_visible()->bool:
 return near_gate() and (t.checkin_waiting() or (t.has_method("can_leave_shift") and t.can_leave_shift()))

func has_crossed_exit()->bool:return crossed_exit

func _gate_corridor(pos:Vector3)->bool:return pos.x>4.65 and pos.x<5.65

func toggle_gate()->void:
 if not gate_action_visible() or is_instance_valid(gate_tween) and gate_tween.is_running():return
 if gate_open and absf(body.position.z-GATE_PIVOT.z)<.43:return
 # The narrow reference leaf swings INTO the yard: do not animate its
 # metal panel through the player's physical capsule.
 if not gate_open and body.position.z>GATE_PIVOT.z and horizontal(body.position,GATE_PIVOT)<1.40:
  t._set_notice("Отойдите немного от калитки.",t.GOLD)
  return
 gate_opened_for_exit=not gate_open and not t.checkin_waiting()
 _animate_gate(not gate_open)

func _animate_gate(open:bool)->void:
 if gate_open==open:return
 gate_open=open
 if is_instance_valid(gate_tween):gate_tween.kill()
 gate_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 var props=t.supply.props
 props.hinge_start("gate",open,GATE_TARGET,-9.)
 gate_tween.tween_property(gate,"rotation:y",1.48 if open else 0.,.68)
 if not open:gate_tween.tween_callback(props.hinge_contact.bind("gate",GATE_TARGET,-8.))

func _observe_front_and_gate(point:Vector3)->void:
 t.night.front_guard=active and FRONT_YARD.has_point(Vector2(point.x,point.z))
 if gate_open and not crossed_entrance and t.checkin_waiting() and point.z>-17.28:
  crossed_entrance=true
  _animate_gate(false)
 if gate_open and not t.checkin_waiting() and not gate_opened_for_exit and point.z>-17.28:_animate_gate(false)
 if gate_opened_for_exit and not crossed_exit and gate_open and _gate_corridor(point) and previous_position.z>=CROSS_EXIT_Z and point.z<CROSS_EXIT_Z:
  crossed_exit=true
  if t.has_method("leave_shift"):t.call_deferred("leave_shift")


func toggle_door()->void:
 if not _physically_near_door():return
 var p=t.supply.props
 if p.walk_door_open and absf(body.position.z-Props.DOOR_AT.z)<.43:return
 if p.walk_door_open and body.position.x<-.13 and body.position.z>Props.DOOR_AT.z and body.position.z<Props.DOOR_AT.z+.88:return
 p.set_walk_door(not p.walk_door_open)

func reset_input()->void:
 _release_stick()
 if is_instance_valid(head):head.pointer=-2

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  input_paused=true
  reset_input()
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
  input_paused=false

func input(e:InputEvent)->bool:
 if not _can_move():
  _release_stick()
  return false
 if e is InputEventScreenTouch:
  if not e.pressed or e.canceled:
   if e.index!=pointer:return false
   _release_stick()
   return true
  if e.position.x>=t.table_hit.size.x*MOVEMENT_WIDTH:return false
  # The left finger is never claimed for look, even if a different left
  # touch is already down; the right finger owns rotation independently.
  if pointer!=-2:return true
  pointer=e.index
  stick_origin=e.position
  axis=Vector2.ZERO
  pad.set("axis",axis)
  pad.position=t.table_hit.position+stick_origin-pad.size*.5
  pad.show()
  return true
 if e is InputEventScreenDrag and e.index==pointer:
  var offset:Vector2=e.position-stick_origin
  var scale:=clampf((offset.length()-STICK_DEAD_ZONE)/(STICK_RANGE-STICK_DEAD_ZONE),0.,1.)
  axis=offset.normalized()*scale
  pad.set("axis",axis)
  return true
 return false

func _sync_actor_collision()->void:
 var props=t.supply.props
 if is_instance_valid(vehicle_collider) and props.car.visible!=vehicle_visible:
  vehicle_visible=props.car.visible
  vehicle_collider.set_deferred("disabled",not vehicle_visible)
 if is_instance_valid(courier_collider) and props.courier.visible!=courier_visible:
  courier_visible=props.courier.visible
  courier_collider.set_deferred("disabled",not courier_visible)

func _physics_process(dt:float)->void:
 _sync_actor_collision()
 if not _can_move():
  _release_stick()
  if is_instance_valid(t) and not t.night.is_empty():
   var p:=body.position
   t.night.front_guard=standing() and FRONT_YARD.has_point(Vector2(p.x,p.z))
  previous_position=current_position
  return
 previous_position=body.position
 var control:=axis
 control+=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
 control=control.limit_length()
 # Копатель basis: rotation around vertical only. Looking down or up does
 # not alter the horizontal move vector or its length.
 var basis:=Basis(Vector3.UP,head.yaw)
 var move:=basis.x*control.x+basis.z*control.y
 body.velocity=move*WALK_SPEED
 if not control.is_zero_approx():body.move_and_slide()
 var point:=body.position
 point.x=clampf(point.x,-7.75,7.75)
 # Never clamp a walker standing on the other side into the yard. Only
 # the right gate corridor can cross the perimeter, with the real leaf open.
 var crossed_back:=previous_position.z>GATE_PIVOT.z
 var allowable:bool=gate_open and (t.checkin_waiting() or gate_opened_for_exit) and gate.rotation.y>1.10 and _gate_corridor(point)
 if not allowable:
  point.z=clampf(point.z,-18.47,5.35) if crossed_back else minf(point.z,-18.89)
 point.z=clampf(point.z,-19.94,5.35)
 var dist:=horizontal(previous_position,point)
 # Sample the original physically modeled timber thresholds and slabs.
 # Cache support while idle and do not allocate a new query every tick.
 if dist>.0001 or not step_support_valid:
  ground_query.from=Vector3(point.x,.166,point.z)
  ground_query.to=Vector3(point.x,-.16,point.z)
  var ground:Dictionary=body.get_world_3d().direct_space_state.intersect_ray(ground_query)
  if not ground.is_empty() and (ground.normal as Vector3).y>.58:
   support_y=ground.position.y
   step_support_valid=true
   support_samples+=1;min_support=minf(min_support,support_y);max_support=maxf(max_support,support_y)
 if step_support_valid:
  point.y=lerpf(point.y,support_y,1.-exp(-dt*13.))
  if absf(point.y-support_y)<.0002:point.y=support_y
 if not body.position.is_equal_approx(point):body.position=point
 current_position=body.position
 if dist>.0001:
  pace+=dist;total_distance+=dist
  if pace>=STEP_DISTANCE:
   pace=fposmod(pace,STEP_DISTANCE)
   physical_steps+=1
   # A single voice can never restart an audible step mid-tail.
   if is_instance_valid(t.sound) and t.sound._available() and not step_audio.playing:
    var bank:Array=FOOT_BANKS.wood if _inside(body.position) else FOOT_BANKS.stone if body.position.z> -7.5 else FOOT_BANKS.earth
    var next:=rng.randi_range(0,bank.size()-2) if foot>=0 else rng.randi_range(0,bank.size()-1)
    if foot>=0 and next>=foot:next+=1
    foot=next
    step_audio.stream=bank[foot];step_audio.play()
 var outside_now:=not _inside(body.position)
 if outside_now!=outdoor:_set_outdoor(outside_now)
 _observe_front_and_gate(body.position)

func render(dt:float)->void:
 if not active:return
 # Only interpolate adjacent fixed physics samples; don't chase world
 # position with a second low-pass camera. Orientation is raw finger look.
 var fraction:=clampf(Engine.get_physics_interpolation_fraction(),0.,1.)
 var eye:=previous_position.lerp(current_position,fraction)
 var traveled:=horizontal(previous_position,current_position)
 var motion:=traveled*Engine.physics_ticks_per_second
 var stride_at_eye:=total_distance-traveled*(1.-fraction)
 var bob:=.010*sin(stride_at_eye/STEP_DISTANCE*TAU) if motion>.06 else 0.
 foot_bob=lerpf(foot_bob,bob,1.-exp(-dt*18.))
 var target:=Transform3D(head.wanted.basis,eye+Vector3.UP*(EYE_HEIGHT+foot_bob))
 if not t.camera.transform.is_equal_approx(target):t.camera.transform=target
 if is_instance_valid(t.salt) and t.salt.blend<=0.:t.camera.fov=65.
