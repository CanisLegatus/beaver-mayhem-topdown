extends Node
## One actual standing body in the same guard SubViewport. Colliders are
## built once from the extant modeled geometry (no visual collision boxes).
const Stick=preload("res://scripts/jobs/guard_walk_stick.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
const Site=preload("res://scripts/jobs/guard_walk_site.gd")
const MASK:=1<<25
const STAND:=Vector3(1.02,0.,-3.34)
const WALK_SPEED:=1.52
const FOOT_BANKS={
 "wood":[preload("res://assets/audio/street/step_wood_a.ogg"),preload("res://assets/audio/street/step_wood_b.ogg"),preload("res://assets/audio/street/step_wood_c.ogg")],
 "stone":[preload("res://assets/audio/street/step_stone_a.ogg"),preload("res://assets/audio/street/step_stone_b.ogg"),preload("res://assets/audio/street/step_stone_c.ogg")],
 "earth":[preload("res://assets/audio/street/step_grass_a.ogg"),preload("res://assets/audio/street/step_grass_b.ogg"),preload("res://assets/audio/street/step_grass_c.ogg")]}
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
var axis:=Vector2.ZERO
var pace:=0.
var total_distance:=0.
var collider_count:=0
var outdoor:=false
var foot:=0
var saved:=Transform3D.IDENTITY
var saved_pos:=Vector3.ZERO
var ignore_node:Node
var _ready_collision:=false
var support_samples:=0
var min_support:=INF
var max_support:=-INF
var vehicle_collider:CollisionShape3D
var courier_collider:CollisionShape3D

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
 _mesh_collision(t.booth)
 for child in t.cozy.get_children():
  if child!=t.cozy.dog and child is Node3D:_mesh_collision(child)
 var props=t.supply.props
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
 _mesh_collision(site.art)
 # Moving game actors retain their real meshes and separate physical bounds.
 vehicle_collider=_dynamic_box(props.car,Vector3(3.35,1.27,1.57),.65)
 courier_collider=_dynamic_capsule(props.courier,.24,1.42,.74)
 _dynamic_capsule(t.cozy.dog,.175,.42,.23)
 vehicle_collider.set_deferred("disabled",not props.car.visible)
 courier_collider.set_deferred("disabled",not props.courier.visible)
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
 if n is MeshInstance3D:_mesh_one(n)
 for child:Node in n.find_children("*","MeshInstance3D",true,false):_mesh_one(child)

func _mesh_one(mesh:MeshInstance3D)->void:
 if mesh.has_meta("guard_walk_collider") or mesh.mesh==null:return
 if mesh.is_inside_tree():
  var bounds:=mesh.global_transform*mesh.get_aabb()
  if bounds.end.x< -8.4 or bounds.position.x>8.4 or bounds.end.z< -19.3 or bounds.position.z>6.1:return
 if mesh.mesh.get_faces().is_empty():return
 var shape:=mesh.mesh.create_trimesh_shape()
 if not shape:return
 shape.backface_collision=true
 var solid:=StaticBody3D.new();solid.name="WalkCollision"
 solid.collision_layer=MASK;solid.collision_mask=0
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
 p._sync_rear_environment()
 if p.walk_present:
  t.yard.show()
 site.art.visible=true

func refresh(blocked:bool,can_look:bool)->void:
 var usable:bool=not t._guard_asleep() and not t.night.finished and not t.view_in_motion and not blocked
 var chair_ok:=active and can_sit()
 button.visible=usable and (chair_ok or (not standing() and (head.looking or t.is_at_table()) and can_look))
 button.text="Сесть" if active else "Встать"
 pad.position=t.table_hit.position+Vector2(24,t.table_hit.size.y-145.)
 pad.visible=active and usable
 if not pad.visible:axis=Vector2.ZERO;pointer=-2
 pad.set("axis",axis);pad.queue_redraw()
 if active:
  for b:Button in [t.undo_button,t.stack_button,t.reset_button,t.new_button,t.book_button]:b.hide()
  t.salt.toggle.disabled=true
  t.title_label.text="ДВОР" if outdoor else "СТОРОЖКА"
 _supervise_view()

func can_sit()->bool:
 return not outdoor and horizontal(body.position,STAND)<.80 and body.position.x>.56 and body.position.z< -2.72

func _toggle()->void:
 if t.view_in_motion or t._guard_asleep() or t.night.finished:return
 if active:sit()
 else:stand_up()

func stand_up()->void:
 if standing() or not _ready_collision:return
 var start:Transform3D=t.camera.transform
 t._switch_guard_view("desk",false)
 t.camera.transform=start
 head.looking=true;head.peeking=false;head.wanted=start
 t.view_in_motion=true
 var upright:=Transform3D(Basis(Vector3.UP,head.yaw),Vector3(start.origin.x,1.56,start.origin.z))
 var goal:=Transform3D(upright.basis,STAND+Vector3.UP*1.56)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.camera_tween=t.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.camera_tween.tween_property(t.camera,"transform",upright,.42)
 t.camera_tween.tween_property(t.camera,"transform",goal,.58)
 t.camera_tween.tween_callback(func():
  body.position=STAND
  active=true;suspended=false;head.looking=true
  head._angles(goal.basis);head.wanted=goal
  t.view_in_motion=false;_set_outdoor(false);t._refresh_watch())

func sit()->void:
 if not active or not can_sit():return
 active=false;axis=Vector2.ZERO;pointer=-2
 var goal:Transform3D=t.table_transform
 t.view_in_motion=true
 var mid:=Transform3D(goal.basis,STAND+Vector3.UP*1.56)
 var over:=Transform3D(goal.basis,Vector3(goal.origin.x,1.56,goal.origin.z))
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.camera_tween=t.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.camera_tween.tween_property(t.camera,"transform",mid,.42)
 t.camera_tween.tween_property(t.camera,"transform",over,.5)
 t.camera_tween.tween_property(t.camera,"transform",goal,.36)
 t.camera_tween.tween_callback(func():
  t.view_in_motion=false
  t._switch_guard_view("desk",false)
  _set_outdoor(false);t._refresh_watch())

func suspend()->void:
 if not active:return
 saved=t.camera.transform;saved_pos=body.position
 suspended=true;active=false;axis=Vector2.ZERO;pointer=-2

func resume()->void:
 if not suspended:return
 var current:Transform3D=t.camera.transform
 t._switch_guard_view("desk",false);t.camera.transform=current
 t.view_in_motion=true
 if t.camera_tween:t.camera_tween.kill()
 t.camera_tween=t.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.camera_tween.tween_property(t.camera,"transform",saved,.56)
 t.camera_tween.tween_callback(func():
  body.position=saved_pos;head.wanted=saved
  head._angles(saved.basis);head.looking=true;head.peeking=false;head.has_history=false
  suspended=false;active=true;t.view_in_motion=false
  _set_outdoor(not _inside(body.position));t._refresh_watch())

func abandon_focus()->void:
 suspended=false

func _inside(p:Vector3)->bool:return absf(p.x)<1.50 and p.z>-4.40 and p.z<-.90

static func horizontal(a:Vector3,b:Vector3)->float:return Vector2(a.x-b.x,a.z-b.z).length()

func _physically_near_door()->bool:
 return active and absf(body.position.z-Props.DOOR_AT.z)<1.25 and absf(body.position.x)<1.20

func near_door()->bool:return _physically_near_door()

func toggle_door()->void:
 if not _physically_near_door():return
 var p=t.supply.props
 if p.walk_door_open and absf(body.position.z-Props.DOOR_AT.z)<.43:return
 if p.walk_door_open and body.position.x<-.13 and body.position.z>Props.DOOR_AT.z and body.position.z<Props.DOOR_AT.z+.88:return
 p.set_walk_door(not p.walk_door_open)

func input(e:InputEvent)->bool:
 if not active:return false
 var id:=-2
 var at:=Vector2.ZERO
 var press:=false
 var drag:=false
 if e is InputEventScreenTouch:
  id=e.index;at=e.position;press=e.pressed and not e.canceled
 elif e is InputEventScreenDrag:id=e.index;at=e.position;drag=true
 elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=InputEvent.DEVICE_ID_EMULATION:
  id=-1;at=e.position;press=e.pressed
 elif e is InputEventMouseMotion and pointer==-1:id=-1;at=e.position;drag=true
 else:return false
 if id==pointer and not drag and not press:pointer=-2;axis=Vector2.ZERO;return true
 if press and pointer==-2 and at.x<210. and at.y>t.table_hit.size.y-180.:
  pointer=id
 if pointer!=id:return false
 axis=((at-Vector2(84.,t.table_hit.size.y-85.))/52.).limit_length()
 return true

func _physics_process(dt:float)->void:
 if is_instance_valid(vehicle_collider):vehicle_collider.set_deferred("disabled",not t.supply.props.car.visible)
 if is_instance_valid(courier_collider):courier_collider.set_deferred("disabled",not t.supply.props.courier.visible)
 if not active or t.view_in_motion or t._guard_asleep() or t.night.finished or not t.is_visible_in_tree():return
 var control:=axis
 control+=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
 control=control.limit_length()
 var move:Vector3=head.wanted.basis.x*control.x+Basis(Vector3.UP,head.yaw).z*control.y
 move.y=0.;move=move.limit_length()
 var old:=body.position
 body.velocity=move*WALK_SPEED
 body.move_and_slide()
 # Physical world edge is bounded by the existing authored perimeter and
 # access lane. Bounds are additional safety, never a traversable void.
 body.position.x=clampf(body.position.x,-7.75,7.75)
 body.position.z=clampf(body.position.z,-18.48,5.35)
 # Sample actual modeled ground, including the low timber threshold and
 # concrete slabs. The capsule rides at ankle clearance above that support
 # so small curbs are stepped over, never ghosted through furniture.
 var point:=body.position
 var query:=PhysicsRayQueryParameters3D.create(Vector3(point.x,.166,point.z),Vector3(point.x,-.16,point.z),MASK)
 var ground:Dictionary=body.get_world_3d().direct_space_state.intersect_ray(query)
 if not ground.is_empty() and (ground.normal as Vector3).y>.58:
  var y:float=ground.position.y
  body.position.y=lerpf(body.position.y,y,1.-exp(-dt*13.))
  support_samples+=1;min_support=minf(min_support,y);max_support=maxf(max_support,y)
 var dist:=horizontal(old,body.position)
 if dist>.0001:
  pace+=dist;total_distance+=dist
  if pace>.36:
   pace-=.36
   if is_instance_valid(t.sound) and t.sound._available():
    var bank:Array=FOOT_BANKS.wood if _inside(body.position) else FOOT_BANKS.stone if body.position.z> -7.5 else FOOT_BANKS.earth
    foot=rng.randi_range(0,bank.size()-1)
    step_audio.stream=bank[foot];step_audio.play()
 var outside_now:=not _inside(body.position)
 if outside_now!=outdoor:_set_outdoor(outside_now)

func render(dt:float)->void:
 if not active:return
 var bob:=.018*sin(total_distance/.72*TAU*2.) if body.velocity.length()>.08 else 0.
 var target:=Transform3D(head.wanted.basis,body.position+Vector3.UP*(1.56+bob))
 t.camera.transform=t.camera.transform.interpolate_with(target,1.-exp(-dt*26.))
 t.camera.fov=lerpf(t.camera.fov,56.,1.-exp(-dt*21.))
