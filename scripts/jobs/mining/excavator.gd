extends Node3D
## Grounded K008-class machine with independently transformed manufactured
## joints. Four projected track contact points determine ride slope; the
## calibrated bucket lip has to meet the actual density collision before work.
const SPEED:=.55556
const REACH:=3.02
const HEIGHT_LIMIT:=2.87
const DIG_L:=.17
const PARK:=Vector3(-3.30,.025,-2.05)
const STOW_YAW:=-.22
var model:Node3D
var slew:Node3D
var boom:Node3D
var stick:Node3D
var bucket:Node3D
var tip:Node3D
var seat:Node3D
var inlet:Node3D
var lamp:SpotLight3D
var cab_lamp:OmniLight3D
var model_base:=Basis.IDENTITY
var host
var actor:CharacterBody3D
var engaged:=false
var running:=false
var moving:=false
var arm_busy:=false
var nav_speed:=0.
var course:=0.
var arm:Tween
var idle:AudioStreamPlayer3D
var load_voice:AudioStreamPlayer3D
var cut_contact_error:=0.
var last_input:=Vector2.ZERO

func configure(owner,asset:PackedScene)->bool:
 host=owner
 if asset==null:return false
 actor=CharacterBody3D.new();actor.name="TrackedChassis";add_child(actor)
 actor.collision_layer=4;actor.collision_mask=1;actor.floor_max_angle=deg_to_rad(46.);actor.floor_snap_length=.38
 var shape:=CollisionShape3D.new();var clearance:=BoxShape3D.new()
 clearance.size=Vector3(.78,.32,1.12);shape.shape=clearance;shape.position.y=.185;actor.add_child(shape)
 actor.position=PARK
 model=asset.instantiate() as Node3D;actor.add_child(model)
 slew=model.find_child("ExcavatorSlew",true,false) as Node3D
 boom=model.find_child("ExcavatorBoom",true,false) as Node3D
 stick=model.find_child("ExcavatorStick",true,false) as Node3D
 bucket=model.find_child("ExcavatorBucket",true,false) as Node3D
 tip=model.find_child("BucketTip",true,false) as Node3D
 seat=model.find_child("ExcavatorSeat",true,false) as Node3D
 inlet=model.find_child("ExcavatorFuelInlet",true,false) as Node3D
 if not (slew and boom and stick and bucket and tip and seat and inlet):
  actor.queue_free();actor=null;return false
 model_base=model.basis
 boom.rotation.y=STOW_YAW
 var mount:=model.find_child("HeadLamp",true,false) as Node3D
 lamp=SpotLight3D.new();lamp.name="WorkHeadlamp";(mount if mount else slew).add_child(lamp)
 lamp.rotation.x=-.26;lamp.light_color=Color("#ffe3a3")
 lamp.spot_range=14.;lamp.spot_angle=43.;lamp.light_energy=3.0;lamp.shadow_enabled=false
 lamp.hide()
 cab_lamp=OmniLight3D.new();cab_lamp.name="InstrumentBounce"
 cab_lamp.position=Vector3(-.29,1.04,-.26);cab_lamp.omni_range=1.92
 cab_lamp.light_color=Color("#ffe5b8");cab_lamp.light_energy=.62;cab_lamp.shadow_enabled=false
 slew.add_child(cab_lamp);cab_lamp.hide()
 idle=_audio("res://assets/audio/jobs/mining/excavator_idle.ogg")
 load_voice=_audio("res://assets/audio/jobs/mining/excavator_load.ogg")
 return true

func _audio(path:String)->AudioStreamPlayer3D:
 var player:=AudioStreamPlayer3D.new()
 player.bus=&"SFX";player.volume_db=-65.;player.max_distance=18.;player.unit_size=2.
 if not ResourceLoader.exists(path):path="res://assets/audio/jobs/maritime/engine_"+("idle.ogg" if path.ends_with("idle.ogg") else "load.ogg")
 if ResourceLoader.exists(path):
  var source:=load(path) as AudioStreamOggVorbis
  if source:
   var copy:=source.duplicate() as AudioStreamOggVorbis;copy.loop=true;player.stream=copy
 model.add_child(player)
 return player

func _audio_step(dt:float)->void:
 if running:
  if idle.stream and not idle.playing:idle.play()
  if load_voice.stream and not load_voice.playing:load_voice.play(.19)
 var labor:=.95 if arm_busy else clampf(absf(nav_speed)/SPEED,0.,.78)
 idle.volume_db=move_toward(idle.volume_db,lerpf(-11.,-22.,labor) if running else -65.,dt*42.)
 load_voice.volume_db=move_toward(load_voice.volume_db,lerpf(-44.,-10.,labor) if running else -65.,dt*38.)
 if not running and idle.volume_db<=-62.:idle.stop();load_voice.stop()
 lamp.visible=running;cab_lamp.visible=engaged

func update_motion(dt:float,axis:Vector2)->void:
 if not actor:return
 last_input=axis
 moving=engaged and running and not arm_busy and axis.length_squared()>.025
 if running:
  var burn:=dt*(.008+.017*axis.length() if moving else .005)
  if not host.operations.burn(burn):
   running=false;host._set_notice("Дизель закончился. Закажите канистру по телефону.")
 if not running:moving=false
 nav_speed=move_toward(nav_speed,-axis.y*SPEED if moving else 0.,dt*1.35)
 if moving:course=wrapf(course-axis.x*dt*1.05,-PI,PI)
 actor.rotation.y=course
 var facing:Vector3=-actor.basis.z
 var velocity:=facing*nav_speed
 var proposed:=actor.global_position+velocity*dt
 var safe:=true if absf(nav_speed)<.001 else _safe_tracks(proposed,actor.global_basis)
 actor.velocity.x=velocity.x if safe else 0.;actor.velocity.z=velocity.z if safe else 0.
 actor.velocity.y=-.45 if actor.is_on_floor() else actor.velocity.y-9.81*dt
 actor.move_and_slide()
 if not safe:nav_speed=0.
 if actor.is_on_floor() and get_physics_process_delta_time()>0.:
  var n:=actor.get_floor_normal()
  var local_normal:=actor.global_basis.inverse()*n
  var target:=Basis(Quaternion(Vector3.UP,local_normal.normalized()))*model_base
  model.basis=model.basis.slerp(target,minf(1.,dt*8.))
 _audio_step(dt)

func _safe_tracks(proposed:Vector3,b:Basis)->bool:
 var ws:=actor.get_world_3d().direct_space_state
 for xy:Vector2 in [Vector2(-.34,-.53),Vector2(.34,-.53),Vector2(-.34,.53),Vector2(.34,.53)]:
  var edge:=proposed+b*Vector3(xy.x,0.,xy.y)
  var q:=PhysicsRayQueryParameters3D.create(edge+Vector3.UP*.43,edge+Vector3.DOWN*.43,1)
  var hit:=ws.intersect_ray(q)
  if hit.is_empty() or Vector3(hit.normal).y<.66:return false
 return true

func target_valid(point:Vector3)->bool:
 if not actor:return false
 var delta:=actor.to_local(point)
 return Vector2(delta.x,delta.z).length()<=REACH and absf(delta.y)<HEIGHT_LIMIT and delta.y> -1.72 and delta.z<-.45

func _set_pose(angles:Vector3)->void:
 boom.rotation.x=angles.x;stick.rotation.x=angles.y;bucket.rotation.x=angles.z

func _pose()->Vector3:return Vector3(boom.rotation.x,stick.rotation.x,bucket.rotation.x)

func _limited(a:Vector3)->Vector3:
 return Vector3(clampf(a.x,-1.34,1.02),clampf(a.y,-1.78,1.68),clampf(a.z,-1.38,1.38))

func _solve(point:Vector3,initial:Vector3)->Vector3:
 # Bounded deterministic CCD on the imported physical pivots. A failed
 # solve is blocked rather than casting a fake excavation at the reticle.
 var best:=initial;var error:=INF
 var seeds:Array[Vector3]=[initial,Vector3(-.44,.36,.41),Vector3(-.70,.93,-.62),Vector3(.52,-.72,.42)]
 for seed_:Vector3 in seeds:
  _set_pose(seed_)
  for i in 22:
   for j in [1,0,2]:
    var node:Node3D=[boom,stick,bucket][j]
    var axis:=node.global_basis.x.normalized()
    var to_tip:=tip.global_position-node.global_position
    var to_goal:=point-node.global_position
    to_tip=(to_tip-axis*to_tip.dot(axis)).normalized()
    to_goal=(to_goal-axis*to_goal.dot(axis)).normalized()
    if to_tip.length_squared()<.01 or to_goal.length_squared()<.01:continue
    var rotation:=clampf(atan2(axis.dot(to_tip.cross(to_goal)),to_tip.dot(to_goal)),-.36,.36)
    var a:=_pose();a[j]+=rotation;_set_pose(_limited(a))
   var dist:=tip.global_position.distance_squared_to(point)
   if dist<error:error=dist;best=_pose()
   if dist<.00040:break
  if error<.00040:break
 _set_pose(initial)
 return best

func scoop(hit:Dictionary,commit:Callable)->bool:
 if arm_busy or not running or not engaged or nav_speed>.075 or nav_speed<-.075 or not target_valid(hit.position):return false
 var start:=_pose();var home:=slew.rotation.y
 var point:Vector3=hit.position
 var local:=actor.to_local(point)-slew.position
 var turn:=clampf(atan2(-local.x,-local.z),-.96,.96)
 slew.rotation.y=turn;boom.rotation.y=0.
 var touch:=_solve(point,start)
 _set_pose(touch);cut_contact_error=tip.global_position.distance_to(point)
 _set_pose(start);slew.rotation.y=home;boom.rotation.y=STOW_YAW
 if cut_contact_error>.21 or host.operations.tank<DIG_L:return false
 arm_busy=true
 arm=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 arm.tween_property(slew,"rotation:y",turn,.25)
 arm.parallel().tween_method(_set_pose,start,touch,.60)
 arm.parallel().tween_property(boom,"rotation:y",0.,.39)
 arm.tween_callback(func():
  cut_contact_error=tip.global_position.distance_to(point)
  if cut_contact_error<.23 and host.operations.burn(DIG_L):commit.call(hit))
 var curl:=_limited(touch+Vector3(-.21,.13,-.37))
 arm.tween_method(_set_pose,touch,curl,.29)
 arm.tween_method(_set_pose,curl,start,.57)
 arm.parallel().tween_property(slew,"rotation:y",home,.57)
 arm.parallel().tween_property(boom,"rotation:y",STOW_YAW,.57)
 arm.tween_callback(func():arm_busy=false)
 return true

func stop()->void:
 running=false;engaged=false;nav_speed=0.
 if is_instance_valid(arm):arm.kill()
 arm_busy=false
