extends Node3D
## Rebind one genuine imported BoneDry skin; no generated runtime vertices.
## Local +X is the dog's gaze, floor at Y=0, left limbs at -Z.
signal cue_contact(name: StringName)
signal paw_contact(world_point: Vector3)
signal cue_finished(name: StringName)
signal mark_reached(name: StringName)
const BoneCurves=preload("res://scripts/jobs/zhuchka_bone_curves.gd")

const TIME = {
 &"blink":0.254, &"ear_left":0.44, &"ear_right":0.53, &"curious":1.85,
 &"yawn":2.55, &"lick":0.66, &"scratch":1.68, &"dream":1.25, &"stretch":2.45,
 &"sniff":2.15, &"wag":2.45, &"card_study":1.70, &"card_paw":1.38, &"card_sigh":1.24,
 &"card_bark":0.67, &"card_away":2.10, &"card_rest":4.60, &"pet":2.90
}
const BASE = {
 # Hip and chest height changes, chest pitch, forehead inclination.
 &"standing":Vector4(0.,0.,0.,0.),
 &"sitting":Vector4(-0.201,-0.036,0.095,-0.02),
 &"lying":Vector4(-0.235,-0.205,0.065,-0.10),
 &"sleeping":Vector4(-0.246,-0.219,-0.08,-0.28),
}
const CHAINS = [
 [&"upper_fore_L",&"lower_fore_L",&"wrist_fore_L",&"paw_fore_L"],
 [&"upper_fore_R",&"lower_fore_R",&"wrist_fore_R",&"paw_fore_R"],
 [&"upper_hind_L",&"lower_hind_L",&"hock_hind_L",&"paw_hind_L"],
 [&"upper_hind_R",&"lower_hind_R",&"hock_hind_R",&"paw_hind_R"],
]
const SETTLED = [Vector3(.281,.028,-.081),Vector3(.270,.028,.073),
 Vector3(-.275,.027,-.123),Vector3(-.289,.027,.129)]
const SIT_PAWS = [Vector3(.137,.028,-.081),Vector3(.119,.028,.073),
 Vector3(-.266,.027,-.119),Vector3(-.286,.027,.126)]
const PAW_CONTACT_AT := .61

var skeleton:Skeleton3D
var visual_face:Node3D
const FaceBlink=preload("res://scripts/jobs/zhuchka_blink.gd")
var bones:Dictionary={}
var rest:Array[Transform3D]=[]
var pose_name:StringName=&"standing"
var _target_base:=Vector4.ZERO
var _old_base:=Vector4.ZERO
var _current_base:=Vector4.ZERO
var _pose_time:=1.0
var _pose_length:=1.0
var _eyes_asleep:=0.0
var _lid_rest:=0.0
var _look_attention:=0.0
var _old_feet:Array[Vector3]=[]
var _target_feet:Array[Vector3]=[]
var _feet:Array[Vector3]=[]
var _gaze:=Vector3(1,.52,0)
var _paw_target:=Vector3(.355,.39,0.)
var _has_gaze:=false
var _has_paw:=false
var _cue_slots:Dictionary={}
var _age:=0.0
var _eye_yaw:=0.0
var _eye_pitch:=0.0
var _head_yaw:=0.0
var _head_pitch:=0.0
var _accum:=0.0
var low_quality:=false
var trace_paws:=false
var last_paws:Array[Vector3]=[]
var _walk_to:=Vector3.ZERO
var _walk_from:=Vector3.ZERO
var _walk_time:=-1.
var _walk_goal:StringName=&""
var _walk_origin:Transform3D
var _walk_wait:=0.
var _walk_duration:=WALK_SECONDS
var _room_marks:Dictionary={}
var _neutral_yaw:=0.
var _walk_start_yaw:=0.
var _walk_end_yaw:=0.
var card_facing:=0.
var footstep:AudioStreamPlayer3D
var last_foot_phase:=-1
var foot_clip:=0
var grass:=false
const WOOD_STEPS=[preload("res://assets/audio/street/step_wood_a.ogg"),preload("res://assets/audio/street/step_wood_b.ogg"),preload("res://assets/audio/street/step_wood_c.ogg")]
const EARTH_STEPS=[preload("res://assets/audio/street/step_grass_a.ogg"),preload("res://assets/audio/street/step_grass_b.ogg"),preload("res://assets/audio/street/step_grass_c.ogg")]

var _room_walk:=false
const ROOM_FOOT_FIRST:=[.17,.57,.02,.40]
var _arrived:StringName=&""
var _settle_pose:StringName=&""
var _queued_mark:Array=[]
const WALK_SECONDS:=1.52
const FOOT_FIRST:=[.07,.42,.29,.02]
const FOOT_SWING:=.43

func configure(s:Skeleton3D, reduced:=false)->bool:
 skeleton=s
 set_quality(reduced)
 bones.clear()
 rest.clear()
 for i in skeleton.get_bone_count():
  bones[skeleton.get_bone_name(i)]=i
  rest.append(skeleton.get_bone_global_rest(i))
 for chain:Array in CHAINS:
  for bone:StringName in chain:
   if not bones.has(bone):
    set_process(false);return false
 for bone:StringName in [&"origin",&"pelvis",&"lumbar",&"thorax",&"neck",&"head",&"jaw",&"tail_01"]:
  if not bones.has(bone):
   set_process(false);return false
 _feet.clear()
 for chain:Array in CHAINS:
  _feet.append(_r(chain[3]).origin)
 _target_feet.assign(_feet)
 _old_feet.assign(_feet)
 last_paws.assign(_feet)
 set_process(true)
 _evaluate(0.)
 return true

func set_quality(reduced:bool)->void:
 low_quality=reduced
 if is_instance_valid(skeleton):
  var coat:=skeleton.find_child("hounds_coat",true,false) as GeometryInstance3D
  if coat:coat.lod_bias=.30 if low_quality else 1.0
  var hair:=skeleton.find_child("FurDetail",true,false) as GeometryInstance3D
  if hair:
   hair.visible=not low_quality
   hair.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_pose(name:StringName)->void:
 if not BASE.has(name) or name==pose_name:return
 if _walk_time>=0. and name!=&"standing":
  _settle_pose=name
  return
 _old_base=_current_base
 _old_feet.assign(_feet)
 _target_base=BASE[name]
 _target_feet.clear()
 for i in CHAINS.size():
  if name==&"standing" and rest.size()>0:_target_feet.append(_r(CHAINS[i][3]).origin)
  elif name==&"sitting":_target_feet.append(SIT_PAWS[i])
  else:_target_feet.append(SETTLED[i])
 _pose_length=1.04 if name in [&"lying",&"sleeping"] else .91
 _pose_time=0.
 pose_name=name

func look_at_target(world_point:Vector3)->void:
 if not world_point.is_finite():return
 # A genuine focus change opens the eyes briefly, not every frame on a
 # stationary player, then they settle again while retaining that target.
 if not _has_gaze or _gaze.distance_squared_to(world_point)>.007:
  _look_attention=.76
 _gaze=world_point;_has_gaze=true

func set_paw_target(world_point:Vector3)->void:
 if not world_point.is_finite():return
 _paw_target=world_point;_has_paw=true

func play_cue(name:StringName,strength:=1.0)->void:
 if not TIME.has(name) or not is_finite(strength):return
 var channel:=_channel(name)
 var live:Array=_cue_slots.get(channel,[])
 # Event loops must not restart the same breath, study, tail or ear beat.
 if not live.is_empty() and live[0]==name and float(live[1])<.66*float(TIME[name]):return
 _cue_slots[channel]=[name,0.,clampf(strength,0.,1.),false]

func configure_room_route(bed:Vector3,table:Vector3)->void:
 configure_routes({&"bed":bed,&"table":table})

func configure_routes(marks:Dictionary, outdoor:=false)->void:
 _room_marks=marks.duplicate()
 _neutral_yaw=global_rotation.y if is_inside_tree() else rotation.y
 grass=outdoor
 if is_instance_valid(footstep):return
 footstep=AudioStreamPlayer3D.new();footstep.name="ZhuchkaPaws"
 footstep.bus=&"SFX";footstep.volume_db=-27.;footstep.unit_size=.85;footstep.max_distance=5.
 add_child(footstep)

func steps_on(surface_is_earth:bool)->void:
 if not is_instance_valid(footstep):return
 var clips:=EARTH_STEPS if surface_is_earth else WOOD_STEPS
 footstep.stream=clips[foot_clip%clips.size()];foot_clip+=1
 footstep.play()

func go_to_mark(destination:StringName, world_target:Vector3)->bool:
 if not is_instance_valid(skeleton) or not world_target.is_finite():return false
 var offset:=to_local(world_target)
 var authored:bool=_room_marks.has(destination) and world_target.is_equal_approx(_room_marks[destination])
 if authored:
  if absf(offset.y)>.045 or offset.length()>3.8:return false
 elif destination not in [&"bed",&"player",&"table"] or absf(offset.y)>.025 or absf(offset.z)>.10 or absf(offset.x)>.28:return false
 if _walk_time>=0. and (destination!=&"table" or destination==_walk_goal):
  if destination!=_walk_goal:_queued_mark=[destination,world_target]
  return true
 if destination==&"table":_queued_mark.clear()
 if offset.length()<.015:
  if destination==&"table":set_pose(&"sitting")
  mark_reached.emit(destination)
  return true
 _walk_origin=global_transform
 _walk_from=global_position
 _walk_to=world_target
 _walk_to.y=_walk_from.y
 _walk_goal=destination
 _walk_time=0.
 _room_walk=authored
 _walk_duration=clampf(offset.length()/1.05,.72,2.1) if authored else WALK_SECONDS
 _walk_start_yaw=global_rotation.y
 var move_yaw:=atan2(-(_walk_to.z-_walk_from.z),_walk_to.x-_walk_from.x)
 _walk_end_yaw=card_facing if destination==&"table" else _neutral_yaw if destination==&"bed" else move_yaw
 last_foot_phase=-1
 _walk_wait=0. if pose_name==&"standing" and _pose_time>=_pose_length else .93
 _settle_pose=&"lying" if destination==&"bed" else &"sitting" if destination in [&"table",&"player",&"watch"] else &"standing"
 set_pose(&"standing")
 return true

func travel_active()->bool:
 return _walk_time>=0. or not _queued_mark.is_empty()

func _room_walk_frame(progress:float)->Transform3D:
 var q:=smoothstep(0.,1.,progress)
 var delta:=_walk_to-_walk_from
 var toward:=atan2(-delta.z,delta.x)
 var yaw:=lerp_angle(_walk_start_yaw,toward,smoothstep(0.,.29,progress))
 yaw=lerp_angle(yaw,_walk_end_yaw,smoothstep(.72,1.,progress))
 return Transform3D(Basis(Vector3.UP,yaw),_walk_from.lerp(_walk_to,q))

func _walk_step(dt:float)->void:
 if _walk_time<0.:return
 if _walk_wait>0.:
  _walk_wait=maxf(0.,_walk_wait-dt)
  return
 _walk_time=minf(_walk_duration,_walk_time+dt)
 if _room_walk:
  global_transform=_room_walk_frame(_walk_time/_walk_duration)
  var step_index:=floori(_walk_time*5.0)
  if step_index!=last_foot_phase and _walk_time<_walk_duration-.11:
   last_foot_phase=step_index;steps_on(grass)

 else:global_position=_walk_from.lerp(_walk_to,smoothstep(0.,1.,_walk_time/_walk_duration))
 if _walk_time>=_walk_duration:
  _walk_time=-1.
  _arrived=_walk_goal
  _walk_goal=&""

func _walk_foot(i:int)->Vector3:
 var home:=_r(CHAINS[i][3]).origin
 if _walk_time<0. or _walk_wait>0.:return home
 var elapsed:=_walk_time/_walk_duration
 if _room_walk:
  # Three staggered steps per paw. World-space contact stays stationary
  # throughout stance, even while the root is turning through the aisle.
  var phase:float=ROOM_FOOT_FIRST[i]
  var cycle:=floorf(elapsed*3.-phase)
  var start:float=cycle+phase
  var q:=clampf((elapsed*3.-start)/.35,0.,1.)
  var a:=clampf((start-.36)/3.,0.,1.)
  var b:=0. if cycle<0. else clampf((start+.64)/3.,0.,1.) if cycle<1.5 else 1.
  var at:=(_room_walk_frame(a)*home).lerp(_room_walk_frame(b)*home,smoothstep(0.,1.,q))
  at.y+=sin(q*PI)*.052
  return to_local(at)
 var q:=clampf((elapsed-float(FOOT_FIRST[i]))/FOOT_SWING,0.,1.)
 var eased:=smoothstep(0.,1.,q)
 var at:=(_walk_origin*home)+(_walk_to-_walk_from)*eased
 at.y+=sin(q*PI)*.035
 return to_local(at)

func cue_duration(name:StringName)->float:
 return float(TIME.get(name,0.))

func cancel_cue(name:StringName)->bool:
 var channel:=_channel(name)
 var live:Array=_cue_slots.get(channel,[])
 if live.is_empty() or live[0]!=name:return false
 _cue_slots.erase(channel)
 return true

func _channel(name:StringName)->StringName:
 match name:
  &"blink":return &"lids"
  &"ear_left":return &"left"
  &"ear_right":return &"right"
  &"wag":return &"tail"
  &"card_paw",&"scratch",&"dream",&"stretch":return &"feet"
  &"yawn",&"lick",&"card_sigh",&"card_bark":return &"jaw"
  _:return &"expression"

func _process(dt:float)->void:
 if not is_instance_valid(skeleton) or not is_visible_in_tree():return
 _accum+=minf(dt,.10)
 if low_quality and _accum<.029:return
 var step:=_accum
 _accum=0.
 _evaluate(step)

func _r(n:StringName)->Transform3D:
 return rest[int(bones[n])]

func _w(n:StringName)->Transform3D:
 return skeleton.get_bone_global_pose(int(bones[n]))

func _put_bone(n:StringName,p:Vector3,rotation:Basis)->void:
 skeleton.set_bone_global_pose(int(bones[n]),Transform3D(rotation,p))

func _rotate(n:StringName, axis:Vector3, angle:float)->void:
 if not bones.has(n) or absf(angle)<.00001:return
 var current:=_w(n)
 _put_bone(n,current.origin,Basis(axis,angle)*current.basis)

func _point(n:StringName,child:StringName,at:Vector3,where:Vector3)->void:
 var home:=_r(child).origin-_r(n).origin
 var moved:=where-at
 var q:=Quaternion(home.normalized(),moved.normalized()) if moved.length_squared()>.000001 else Quaternion.IDENTITY
 _put_bone(n,at,Basis(q)*_r(n).basis)

func _cue(name:StringName)->Vector2:
 var v:Array=_cue_slots.get(_channel(name),[])
 if v.is_empty() or v[0]!=name:return Vector2.ZERO
 return Vector2(clampf(float(v[1])/float(TIME[name]),0.,1.),float(v[2]))

func _pulse(v:Vector2, start:=.12, end:=.86)->float:
 return smoothstep(0.,start,v.x)*(1.-smoothstep(end,1.,v.x))*v.y

func _evaluate(dt:float)->void:
 _age+=dt
 _pose_time=minf(_pose_length,_pose_time+dt)
 var contact_now:=false
 for key in _cue_slots.keys():
  var event:Array=_cue_slots[key]
  var last:=float(event[1])
  if event[0]==&"card_paw" and (travel_active() or _pose_time<minf(.50,_pose_length)):continue
  event[1]=last+dt
  if event[0]==&"card_paw" and not bool(event[3]) and float(event[1])>=PAW_CONTACT_AT:
   event[3]=true
   contact_now=true
  if float(event[1])>=float(TIME[event[0]]):
   _cue_slots.erase(key)
   cue_finished.emit(event[0])
 var progress:=_pose_time/_pose_length
 var eased:=smoothstep(0.,1.,progress)
 _current_base=_old_base.lerp(_target_base,eased)
 _walk_step(dt)
 var curl:=clampf(-_current_base.y/.30,0.,1.)
 _eyes_asleep=move_toward(_eyes_asleep,1. if pose_name==&"sleeping" else 0.,dt*1.65)
 var slow_breath:=BoneCurves.breath(_age*(.3183-curl*.1353)+sin(_age*.71)*.0191)
 var breathe:=slow_breath*(.004+curl*.002)
 skeleton.reset_bone_poses()
 var hips:=_r(&"pelvis").origin+Vector3(-.018*eased*maxf(0.,-_current_base.x)*3.,_current_base.x,0)
 var chest:=_r(&"thorax").origin+Vector3(.008*curl,_current_base.y+breathe,0)
 var stretch:=_pulse(_cue(&"stretch"),.24,.73)
 hips.y+=stretch*.025
 chest.y-=stretch*.022
 if _room_walk and _walk_time>=0. and _walk_wait<=0.:
  var progress_walk:=_walk_time/_walk_duration
  var weight:=sin(PI*progress_walk)
  var step:=TAU*progress_walk*3.
  hips.y+=.012*weight*cos(step*2.)
  chest.y+=.009*weight*sin(step*2.)
  hips.z+=.013*weight*sin(step)
  chest.z-=.007*weight*sin(step)
 var home:=_r(&"pelvis")
 _put_bone(&"pelvis",hips,Basis(Vector3.BACK,-.08*curl)*home.basis)
 var spine_anchor:=_r(&"lumbar").origin.lerp(hips.lerp(chest,.43),curl)
 _point(&"lumbar",&"thorax",spine_anchor,chest)
 _put_bone(&"thorax",chest,Basis(Vector3.BACK,_current_base.z)*_r(&"thorax").basis)
 var scent:=_pulse(_cue(&"sniff"),.22,.81)
 _rotate(&"neck",Vector3.BACK,_current_base.w+.5*breathe-scent*(.28+.07*sin(_age*15.)))
 _rotate(&"head",Vector3.UP,scent*.16*sin(_age*5.))

 _facial(dt,_eyes_asleep)
 for i in CHAINS.size():
  var local_t:=smoothstep(.10,.99,progress) if i>=2 else smoothstep(.29,.98,progress)
  var foot:=_old_feet[i].lerp(_target_feet[i],local_t)
  # Lift only the foot that is actually relocating; standing and breathing
  # hold the sole position exactly, not a sine applied to the root.
  if _old_feet[i].distance_to(_target_feet[i])>.015:
   foot.y+=sin(local_t*PI)*(.040 if i<2 else .033)
  if _walk_time>=0. and _walk_wait<=0.:foot=_walk_foot(i)
  _feet[i]=foot
  var wrist_mix:=curl*smoothstep(.15,.83,progress)
  _leg(i,_gesture_foot(i,foot),wrist_mix)
 _tail(curl)
 if contact_now:
  paw_contact.emit(skeleton.to_global(_w(&"paw_fore_L").origin))
  cue_contact.emit(&"card_paw")
 if _arrived!=&"":
  var mark:=_arrived;_arrived=&""
  if not _queued_mark.is_empty():
   var request:=_queued_mark
   _queued_mark=[]
   go_to_mark(request[0],request[1])
  elif _settle_pose!=&"":set_pose(_settle_pose)
  mark_reached.emit(mark)

func _gesture_foot(i:int,base:Vector3)->Vector3:
 var foot:=base
 var card:=_cue(&"card_paw")
 if i==0 and card.y>0.:
  var target:=to_local(_paw_target) if _has_paw else _paw_target
  target.z=clampf(target.z,-.23,.22)
  target.y=clampf(target.y,.26,.45)
  var reach:=_pulse(card,.34,.72)
  foot=foot.lerp(target+Vector3(.045*smoothstep(.46,.72,card.x),0.,0.),reach)
  foot.y+=.036*sin(reach*PI)
 if _walk_time>=0. and _walk_wait<=0.:return foot
 var dream:=_cue(&"dream")
 if i in [0,2] and dream.y>0.:
  var flutter:=sin(dream.x*PI*8.)*_pulse(dream)
  foot+=Vector3(.014*flutter,.018*absf(flutter),0.)
 var scratch:=_cue(&"scratch")
 if i==2 and scratch.y>0.:
  var a:=_pulse(scratch,.26,.72)
  var fur:=Vector3(.063,.282+.023*sin(scratch.x*PI*10.),-.153)
  foot=foot.lerp(fur,a)
 if i<2:
  var push:=_pulse(_cue(&"stretch"),.27,.68)
  foot.x+=.048*push
 return foot

func _leg(index:int,paw:Vector3,folded:float)->void:
 var names:Array=CHAINS[index]
 var upper:StringName=names[0]
 var lower:StringName=names[1]
 var wrist:StringName=names[2]
 var toes:StringName=names[3]
 var fore:=index<2
 var reach:=_pulse(_cue(&"card_paw"),.32,.72) if index==0 and not travel_active() else 0.
 if reach>0.:
  # Canine reach starts from a forward glide of the floating scapula.
  # Keep the elbow below the shoulder and a low wrist over the cloth.
  var shoulder_blade:=_w(&"scapula_L")
  _put_bone(&"scapula_L",shoulder_blade.origin+Vector3(.034,.009,-.005)*reach,shoulder_blade.basis)
 var shoulder:=_w(upper).origin
 var l1:=_r(upper).origin.distance_to(_r(lower).origin)
 var l2:=_r(lower).origin.distance_to(_r(wrist).origin)
 var third:=_r(wrist).origin-_r(toes).origin
 var cuff_dir:=third.lerp(Vector3(-third.length()*.92,third.length()*.391,0),folded) if fore else third.lerp(Vector3(-third.length()*.68,third.length()*.73,0),folded)
 if reach>0.:
  cuff_dir=cuff_dir.lerp(Vector3(-third.length()*.97,third.length()*.24,0),reach)
 var cuff:=paw+cuff_dir
 var arm:=cuff-shoulder
 var d:=clampf(arm.length(),absf(l1-l2)+.0001,l1+l2-.0001)
 var direction:=arm.normalized() if arm.length_squared()>1e-8 else Vector3.DOWN
 var rest_aim:=_r(wrist).origin-_r(upper).origin
 var rest_dir:=rest_aim.normalized()
 var rest_elbow:=_r(lower).origin-_r(upper).origin
 var rest_pole:=(rest_elbow-rest_dir*rest_elbow.dot(rest_dir)).normalized()
 var old_pole:=Vector3(-1.,0.,-.18 if index%2==0 else .18) if fore else Vector3(1.,0.,-.2 if index%2==0 else .2)
 var pole:=rest_pole.lerp(old_pole,folded)
 if reach>0.:
  pole=pole.lerp(Vector3(-.25,-1.,-.12),reach)
 pole=(pole-direction*pole.dot(direction)).normalized()
 var x:=(l1*l1-l2*l2+d*d)/(2.*d)
 var elbow:=shoulder+direction*x+pole*sqrt(maxf(0.,l1*l1-x*x))
 var actual:=shoulder+direction*d
 _point(upper,lower,shoulder,elbow)
 _point(lower,wrist,elbow,actual)
 _point(wrist,toes,actual,paw)
 # BoneDry's rest IK keeps a flat paw planted. The wrist absorbs small
 # cuff correction rather than translating or spinning a grounded paw.
 _put_bone(toes,paw,_r(toes).basis)
 if trace_paws:last_paws[index]=paw

func _facial(dt:float,sleep:float)->void:
 var head:=_w(&"head").origin
 var local:=skeleton.to_local(_gaze)-head if _has_gaze else Vector3(1.,-.08,0.)
 var yaw:=clampf(atan2(-local.z,maxf(.16,local.x)),-.62,.62)
 var pitch:=clampf(atan2(local.y,maxf(.25,Vector2(local.x,local.z).length())),-.34,.31)
 var study:=_pulse(_cue(&"card_study"))
 var rest_cue:=_pulse(_cue(&"card_rest"),.23,.84)
 var curious:=_pulse(_cue(&"curious"),.29,.74)
 var pet:=_pulse(_cue(&"pet"))
 var away:=_pulse(_cue(&"card_away"),.28,.72)
 _look_attention=maxf(0.,_look_attention-dt)
 var attentive:=1.-.86*sleep
 # Eyes settle quickly toward a real mark; the slower head follows.
 # Two tiny out-of-phase motions avoid a fixed diagnostic-like stare.
 var focus_drift:=.008*sin(_age*1.52+.65)+.004*sin(_age*4.74)
 _eye_yaw=lerpf(_eye_yaw,(yaw+focus_drift)*attentive,1.-exp(-dt*12.))
 _eye_pitch=lerpf(_eye_pitch,(pitch+.005*sin(_age*2.7+.3))*attentive,1.-exp(-dt*13.))
 _head_yaw=lerpf(_head_yaw,yaw*.65*attentive,1.-exp(-dt*3.1))
 _head_pitch=lerpf(_head_pitch,pitch*.68*attentive,1.-exp(-dt*3.4))
 _rotate(&"neck",Vector3.UP,_head_yaw*.29+away*.32)
 _rotate(&"neck",Vector3.BACK,-.63*rest_cue)
 _rotate(&"head",Vector3.UP,_head_yaw*.71+away*.66)
 _rotate(&"head",Vector3.BACK,_head_pitch-.16*study-.24*rest_cue+.15*curious)
 _rotate(&"head",Vector3.RIGHT,.16*curious-.07*pet+.19*sleep)
 if rest_cue>0.:
  # Neck arcs forward first; the last cm of support aligns the muzzle
  # with the actual low tray instead of freezing it in mid-air.
  var face:=_w(&"head")
  var snout_local:=_r(&"head").affine_inverse()*Vector3(.413,.548,-.026)
  var snout:=face*snout_local
  var table_at:=skeleton.to_local(_paw_target) if _has_paw else _paw_target
  var error:=clampf(snout.y-table_at.y-.031,-.055,.052)
  _put_bone(&"head",face.origin+Vector3(.012,-error,0)*rest_cue,face.basis)
 if sleep>0.:
  var face:=_w(&"head")
  _put_bone(&"head",face.origin+Vector3(.026,-.036,-.018)*sleep,face.basis)
 for eye:StringName in [&"eye_L",&"eye_R"]:
  _rotate(eye,Vector3.UP,_eye_yaw-_head_yaw)
  _rotate(eye,Vector3.BACK,_eye_pitch-_head_pitch)
 var curiosity:=maxf(curious,maxf(_pulse(_cue(&"ear_left")),_pulse(_cue(&"ear_right"))))
 var focused:=maxf(study*.7,maxf(curiosity,_pulse(_cue(&"card_paw"))))
 var fresh:=smoothstep(.0,.46,_look_attention)
 var relaxed:=.25 if pose_name==&"lying" else .19 if pose_name==&"sitting" else .095
 _lid_rest=lerpf(_lid_rest,relaxed*(1.-clampf(maxf(fresh,focused),0.,1.)),1.-exp(-dt*6.))
 var blink:=maxf(_lid_rest,maxf(sleep,maxf(_pulse(_cue(&"blink"),.43,.57),pet*.92)))
 if blink>.001:
  # Lower lids advance to the tear line; eye volume retracts into the
  # socket during full closure, exposing no shiny pupil through the lid.
  for pair:Array in [[&"lid_L",&"eye_L",-1.],[&"lid_R",&"eye_R",1.]]:
   var lid:StringName=pair[0]
   var eye:StringName=pair[1]
   if bones.has(lid):
    _rotate(lid,Vector3.BACK,-blink*.55)
    var lid_now:=_w(lid)
    _put_bone(lid,lid_now.origin+Vector3(.002,-.010,-float(pair[2])*.001)*blink,lid_now.basis)
   if bones.has(eye):
    var globe:=_w(eye)
    var shrink:=Vector3(1.,lerpf(1.,.10,blink),1.)
    _put_bone(eye,globe.origin+Vector3(-.011,-.003,-float(pair[2])*.012)*blink,globe.basis.scaled(shrink))

 var le:=_cue(&"ear_left")
 var re:=_cue(&"ear_right")
 _rotate(&"ear_L",Vector3.UP,_pulse(le,.27,.54)*.36-.20*sleep)
 _rotate(&"ear_R",Vector3.UP,-_pulse(re,.26,.58)*.34+.17*sleep)
 _rotate(&"ear_tip_L",Vector3.BACK,sin(le.x*PI*2.)*_pulse(le)*.15)
 _rotate(&"ear_tip_R",Vector3.BACK,-sin(re.x*PI*2.)*_pulse(re)*.11)
 var yawn:=_pulse(_cue(&"yawn"),.41,.63)
 var lick:=_cue(&"lick")
 var bark:=_cue(&"card_bark")
 var sigh:=_pulse(_cue(&"card_sigh"),.30,.55)
 var jaw:=yawn*.43+_pulse(lick,.18,.44)*.12+_pulse(bark,.09,.38)*.28+sigh*.085
 _rotate(&"jaw",Vector3.BACK,-jaw)
 _rotate(&"tongue",Vector3.BACK,_pulse(lick,.36,.71)*.48)
 _rotate(&"head",Vector3.BACK,.13*yawn+.07*_pulse(bark))
 if is_instance_valid(visual_face):
  var e:=_cue(&"blink")
  var s:=FaceBlink.envelope(e.x*float(TIME[&"blink"]))*e.y
  var amount:=maxf(_lid_rest*.38,maxf(sleep,maxf(s,pet*.90)))
  var aim:=_gaze if _has_gaze else skeleton.to_global(_w(&"head").origin+Vector3(1.,-.08,0.))
  visual_face.drive(aim,amount,dt)

func _tail(sleep:float)->void:
 var wag:=_cue(&"wag")
 var strength:=_pulse(wag,.12,.65)
 var live:=sin(wag.x*PI*(8.0+wag.y*1.7))
 _rotate(&"tail_01",Vector3.UP,live*.36*strength)
 _rotate(&"tail_02",Vector3.UP,sin(wag.x*29.-.40)*.34*strength)
 _rotate(&"tail_03",Vector3.UP,sin(wag.x*29.-.76)*.39*strength)
 _rotate(&"tail_01",Vector3.BACK,sleep*.11-strength*.21)
 _rotate(&"tag",Vector3.RIGHT,sin(_age*3.4)*.073*absf(_head_yaw))
