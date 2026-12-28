extends RefCounted
## One actual Zhuchka actor switches from booth choreography to yard IK and back.
## No second skin, no global Dog registry and no gameplay/RNG ownership.
const RAINCOAT := preload("res://assets/jobs/guard/yard-raincoat.glb")
const GROUND_SACK := preload("res://assets/jobs/guard/yard-ground-sack.glb")
const PICKUP_S := 1.20
const HAND_GRIP_BIND := Vector3(.069,.826,.478)
const PICKUP_PHASE := .56
const APPROACH_STRIDE := .88
const CARRY_STRIDE := .80
const SACK_BIND_HEIGHT := 0.417559974193573
const DUTY := .40
const PAW_OFFSET := [.00,.105,.48,.59]
const DOOR := Vector3(-.04,.028,-2.70)
const TURN := Vector3(1.05,.028,-2.52)
const OUTSIDE := Vector3(1.23,.028,-5.22)
# The pane and both side walls are solid all the way to the floor. Use the
# operable back door, then go around the building, rather than through it.
const BOOTH_DOG_ROUTE:Array[Vector3]=[
 Vector3(2.20,.028,-1.67), Vector3(1.25,.028,-1.67), Vector3(.03,.028,-1.34), Vector3(.03,.028,-.43), Vector3(2.90,.028,-.43),
 Vector3(3.35,.028,-1.22), Vector3(3.35,.028,-4.88), Vector3(1.95,.028,-6.15)]

var dog:Node3D
var player:AnimationPlayer
var thief_skin:Skeleton3D
var sack_joint:=-1
var right_forearm:=-1
var sack_bone_track:={}
var prior_thief_stage:=""
var phase:=0.
var previous:=Vector3.ZERO
var visible_last:=false
var dog_mode:=0 # 0 home, 1 outbound, 2 tracking, 3 homing, 4 settle, 5 sniff
var on_search:=false
var search_seen:=false
var sniff_time:=0.
var waypoint:=0
var home:=Transform3D.IDENTITY
var original_process:=true
var pose:=&"standing"
var stride:=0.
var motion_dt:=0.
var pursuit_age:=0.
var peak:=0.
var settle:=0.
var leg_calls:=0
var dog_route:Array[Vector3]=[]
var external_payload:=false
var booth_exit:Callable
var chase_foley_distance:=0.

func make_thief(yard:Node3D)->Node3D:
 var body:=Node3D.new();body.name="RaincoatVisitor";yard.add_child(body)
 var skin:=RAINCOAT.instantiate() as Node3D
 body.add_child(skin)
 # BoneDry authoring uses +X, guard yard steering uses -Z.
 skin.rotation.y=PI*.5
 player=skin.find_child("AnimationPlayer",true,false) as AnimationPlayer
 var imported_skeletons:=skin.find_children("*","Skeleton3D",true,false)
 thief_skin=imported_skeletons.front() as Skeleton3D if not imported_skeletons.is_empty() else null
 sack_joint=thief_skin.find_bone("sack_cloth") if thief_skin else -1
 right_forearm=thief_skin.find_bone("forearm_R") if thief_skin else -1
 if player:
  player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
  for clip:StringName in player.get_animation_list():
   var animation:=player.get_animation(clip)
   animation.loop_mode=Animation.LOOP_NONE if clip==&"pickup" else Animation.LOOP_LINEAR
   var sack_tracks:Dictionary={}
   for track in animation.get_track_count():
    if str(animation.track_get_path(track)).ends_with(":sack_cloth"):
     sack_tracks[animation.track_get_type(track)]=track
   if sack_tracks.has(Animation.TYPE_POSITION_3D):sack_bone_track[clip]=sack_tracks
 body.hide()
 return body

func has_bound_sack()->bool:
 return is_instance_valid(thief_skin) and sack_joint>=0 and is_instance_valid(player) and player.has_animation(&"carry_walk")

func make_ground_sack()->Node3D:
 return GROUND_SACK.instantiate() as Node3D

func ground_sack_grip_local()->Vector3:
 return Vector3(0,.520,0)

func pickup_grasp_local()->Vector3:
 # Sculta/BoneDry +X travel, +Z right, rotated by the imported child.
 return Vector3(.255,.520,-.455)

func hand_grip_world()->Vector3:
 if not is_instance_valid(thief_skin) or right_forearm<0:return Vector3.ZERO
 var rest:=thief_skin.get_bone_global_rest(right_forearm)
 return thief_skin.to_global(thief_skin.get_bone_global_pose(right_forearm)*(rest.affine_inverse()*HAND_GRIP_BIND))

func held_sack_world_anchor()->Vector3:
 if not has_bound_sack():return Vector3.ZERO
 var floor_offset:=Vector3(0.,-SACK_BIND_HEIGHT,0.)
 return thief_skin.to_global(thief_skin.get_bone_global_pose(sack_joint)*floor_offset)

func sample_pickup_drop_world(thief:Node3D,elapsed:float)->Vector3:
 return _sample_drop(thief,&"pickup",clampf(elapsed,0.,PICKUP_S))

func sample_carry_drop_world(thief:Node3D,traveled_m:float)->Vector3:
 if not has_bound_sack():return thief.global_position
 var length_s:=player.get_animation(&"carry_walk").length
 return _sample_drop(thief,&"carry_walk",fposmod((PICKUP_PHASE+traveled_m/CARRY_STRIDE)*length_s,length_s))

func _sample_drop(thief:Node3D,clip:StringName,t:float)->Vector3:
 if not has_bound_sack() or not sack_bone_track.has(clip):
  return thief.global_position
 # The Bake stores the marker as a flat child of the source skeleton.
 # Read its imported position track without playing it or mutating state.
 var anim:=player.get_animation(clip)
 var tracks:Dictionary=sack_bone_track[clip]
 var knot:=anim.position_track_interpolate(int(tracks[Animation.TYPE_POSITION_3D]),t)
 var orient:=Quaternion.IDENTITY
 var scl:=Vector3.ONE
 if tracks.has(Animation.TYPE_ROTATION_3D):orient=anim.rotation_track_interpolate(int(tracks[Animation.TYPE_ROTATION_3D]),t)
 if tracks.has(Animation.TYPE_SCALE_3D):scl=anim.scale_track_interpolate(int(tracks[Animation.TYPE_SCALE_3D]),t)
 return thief_skin.to_global(knot+orient*Vector3(0.,-SACK_BIND_HEIGHT*scl.y,0.))

func _bind(yard:Node3D)->bool:
 if is_instance_valid(dog):return true
 if not yard.get_parent():return false
 # GuardCozy and GuardYard are siblings in this SubViewport.
 for holder:Node in yard.get_parent().get_children():
  var member:=holder.get_node_or_null("Zhuchka") as Node3D
  if member and member.has_method("_leg") and member.get("skeleton")!=null:
   dog=member
   return true
 return false

func tick(stage:String,last:String,progress:float,dt:float,thief:Node3D,yard:Node3D,pickup_elapsed:float=-1.0,has_contact:bool=false,approach_remaining_m:float=-1.0,simulate_dog:=true,search:=false,slow_search:=false,pursuit:=false)->void:
 climb_phase=-1.;climb_hand_contact_m=INF
 var moving:=stage in ["approach","jog","pickup","carry","flee","escaped"]
 var tr:=thief.position
 if moving and player:
  var clip:=&"scramble" if stage in ["jog","flee","escaped"] else (&"carry_walk" if stage=="carry" else &"sneak_walk")
  if stage=="pickup":clip=&"pickup"
  var distance:=Vector2(tr.x-previous.x,tr.z-previous.z).length() if visible_last else 0.
  if stage=="escaped" and player.has_animation(&"escape_carry"):clip=&"escape_carry"
  var change:=player.current_animation!=clip
  var transition_in:=change and (clip==&"pickup" or (clip==&"carry_walk" and prior_thief_stage=="pickup"))
  if change:player.play(clip,0.0 if transition_in else .09)
  var length_s:=player.get_animation(clip).length
  var stride_m:=1.00 if clip in [&"scramble",&"escape_carry"] else (CARRY_STRIDE if clip==&"carry_walk" else APPROACH_STRIDE)
  if clip==&"pickup":
   # Sample the original watched timeline, never progress by traveled metres.
   player.seek(clampf(pickup_elapsed,0.,length_s),true,true)
  elif clip==&"sneak_walk" and approach_remaining_m>=0.0:
   player.seek(fposmod((PICKUP_PHASE-approach_remaining_m/stride_m)*length_s,length_s),true,true)
  else:
   if change and clip==&"carry_walk":
    player.seek(PICKUP_PHASE*length_s,true,true)
   player.advance(minf(distance,4.0*maxf(dt,0.0))*length_s/stride_m)
 elif player and visible_last:player.stop()
 if has_bound_sack():
  if external_payload:thief_skin.set_bone_pose_scale(sack_joint,Vector3.ONE*.001)
  elif stage=="pickup":
   # The native clip animates the full source sack scale; the yard and its
   # matched static copy use the same contact bit to invert one visibility.
   if not has_contact:
    thief_skin.set_bone_pose_scale(sack_joint,Vector3.ONE*.001)
  else:
   thief_skin.set_bone_pose_scale(sack_joint,Vector3.ONE if stage in ["carry","escaped"] else Vector3.ONE*.001)
 previous=tr
 visible_last=moving
 prior_thief_stage=stage
 if not simulate_dog:return
 var fleeing:=pursuit or stage in ["flee","escaped"] and last in ["dogs","dogs_miss","dogs_slow"]
 var begin_search:=search and not search_seen
 search_seen=search
 if not fleeing and not begin_search and dog_mode==0:return
 if not _bind(yard):return
 if (fleeing or begin_search) and dog_mode==0:
  if dog.has_meta("yard_driver") and int(dog.get_meta("yard_driver"))!=get_instance_id():return
  dog.set_meta("yard_driver",get_instance_id())
  if booth_exit.is_valid():booth_exit.call(true)
  on_search=not fleeing and begin_search
  sniff_time=0.
  home=dog.global_transform
  pose=StringName(dog.get("pose_name"))
  original_process=dog.is_processing()
  dog.set_process(false)
  dog_mode=1;waypoint=0;stride=0.;peak=0.;pursuit_age=0.;motion_dt=0.;chase_foley_distance=0.
 var points:Array[Vector3]=dog_route
 if points.is_empty():points=[yard.to_global(DOOR),yard.to_global(TURN),yard.to_global(OUTSIDE)]
 if fleeing and on_search:
  on_search=false
  if dog_mode==5:dog_mode=2
 if on_search and not search and dog_mode==1:
  waypoint-=1;dog_mode=3
 if not fleeing and not (on_search and search) and dog_mode in [2,5]:
  waypoint=points.size()-1
  dog_mode=3
 var step:=clampf(dt,0.,.20)
 var old:=dog.global_position
 var seek:=old
 var pace:=0.
 if dog_mode==1:
  pace=2.8 if (on_search and slow_search) or last in ["dogs_miss","dogs_slow"] else 4.8;seek=points[waypoint]
 elif dog_mode==2:
  var direction:Vector3=-thief.global_basis.z.normalized()
  seek=thief.global_position-direction*.82
  seek.y=yard.to_global(Vector3(0,.028,0)).y
  if not external_payload and is_instance_valid(yard.get("perimeter_infill")):
   # Dog chases to the wall and returns; it cannot follow a thief through
   # the sheet metal, whether they escaped with loot or were intercepted.
   var local_seek:=yard.to_local(seek)
   local_seek.x=clampf(local_seek.x,-7.35,7.35)
   local_seek.z=maxf(local_seek.z,-18.22)
   seek=yard.to_global(local_seek)
  pace=3.35 if last in ["dogs_miss","dogs_slow"] else 6.2
 elif dog_mode==5:
  sniff_time+=step
  if sniff_time>=1.55:dog_mode=3;waypoint=points.size()-1
 elif dog_mode==3:
  seek=points[waypoint] if waypoint>=0 else home.origin
  pace=2.65 if booth_exit.is_valid() else 4.65
 elif dog_mode==4:
  settle+=step
  # Restore unchanged card/bed behavior and saved transform. Let normal
  # animation own transition from a standing dog to the requested booth pose.
  var w:=1.-exp(-10.*step)
  var start:=dog.global_basis
  var turn:=start.get_rotation_quaternion().slerp(home.basis.get_rotation_quaternion(),w)
  dog.global_basis=Basis(turn)*Basis.from_scale(start.get_scale().lerp(home.basis.get_scale(),w))
  if settle>.26:
   dog.global_transform=home
   if dog.has_method("set_pose"):
    var target:=StringName(dog.get("pose_name"))
    dog.set_pose(&"standing")
    dog.set_pose(target if target!=&"standing" else pose)
   dog.set_process(original_process);dog_mode=0
   dog.remove_meta("yard_driver")
   if booth_exit.is_valid():booth_exit.call(false)
  return
 dog.global_position=old.move_toward(seek,step*pace)
 var delta:=dog.global_position-old
 var distance:=Vector2(delta.x,delta.z).length()
 if distance>.00005:
  chase_foley_distance+=distance
  if chase_foley_distance>=.48 and dog.has_method("steps_on"):
   chase_foley_distance=fmod(chase_foley_distance,.48)
   dog.steps_on(external_payload or booth_exit.is_valid() and dog.global_position.z>-.95 or dog.global_position.z< -4.8)
  var yaw:=atan2(-delta.z,delta.x)
  dog.global_rotation.y=lerp_angle(dog.global_rotation.y,yaw,1.-exp(-17.*step))
 if dog.global_position.distance_squared_to(seek)<.0016:
  if dog_mode==1:
   waypoint+=1
   if waypoint>=points.size():
    if on_search and search:dog_mode=5
    elif fleeing:dog_mode=2
    else:dog_mode=3;waypoint=points.size()-2
  elif dog_mode==3:
   waypoint-=1
   if waypoint < -1:dog_mode=4;settle=0.
 if dog_mode==2:
  pursuit_age+=step
 var launch:=sin(PI*smoothstep(.72,.93,progress)) if dog_mode==2 and progress>.72 and progress<.93 else 0.
 peak=maxf(peak,launch)
 var gait_length:=.98
 stride=fposmod(stride+distance/gait_length,1.)
 motion_dt+=step
 if motion_dt<.031:return
 var sample_time:=motion_dt;motion_dt=0.
 var active:=clampf(distance/maxf(.001,step)/1.4,0.,1.)
 _gallop(stride,active,launch,sample_time,gait_length)
 if dog_mode==5:
  var scent:=smoothstep(0.,.26,sniff_time)*(1.-smoothstep(1.20,1.55,sniff_time))
  dog._rotate(&"neck",Vector3.BACK,-scent*(.30+.055*sin(sniff_time*TAU*3.1)))
  dog._rotate(&"head",Vector3.UP,scent*.16*sin(sniff_time*TAU*.9))
  var face:Node3D=dog.get("visual_face")
  if is_instance_valid(face):
   face.drive(dog.skeleton.to_global(dog._w(&"head").origin+Vector3(.4,-.23,0.)),0.,sample_time)

func _gallop(p:float,amp:float,reach:float,elapsed:float,stride_m:float)->void:
 var s:Skeleton3D=dog.get("skeleton")
 if not is_instance_valid(s):return
 s.reset_bone_poses()
 var hips:Transform3D=dog._r(&"pelvis")
 var chest:Transform3D=dog._r(&"thorax")
 hips.origin.y+=amp*(.018+.032*cos(TAU*(p-.34)))+.043*reach
 chest.origin.y+=amp*(.021+.037*cos(TAU*(p-.01)))+.082*reach
 chest.origin.x+=.027*reach
 dog._put_bone(&"pelvis",hips.origin,Basis(Vector3.BACK,-.065*amp*sin(TAU*p))*hips.basis)
 dog._point(&"lumbar",&"thorax",hips.origin.lerp(chest.origin,.43),chest.origin)
 dog._put_bone(&"thorax",chest.origin,Basis(Vector3.BACK,.065*amp*cos(TAU*p)+.09*reach)*chest.basis)
 dog._rotate(&"neck",Vector3.BACK,.08*amp-.08*reach)
 dog._rotate(&"tail_01",Vector3.BACK,-.16*amp+.14*sin(TAU*p)*amp)
 dog._rotate(&"tail_02",Vector3.UP,.085*sin(TAU*(p-.10))*amp)
 var ends:Array[StringName]=[&"paw_fore_L",&"paw_fore_R",&"paw_hind_L",&"paw_hind_R"]
 for i in 4:
  var at:Vector3=dog._r(ends[i]).origin
  var cycle:=fposmod(p+float(PAW_OFFSET[i]),1.)
  var contact_travel:=stride_m*DUTY
  if cycle<DUTY:
   at.x+=(.5-cycle/DUTY)*contact_travel*amp
  else:
   var swing:float=(cycle-DUTY)/(1.-DUTY)
   at.x+=(smoothstep(0.,1.,swing)-.5)*contact_travel*amp
   at.y+=sin(swing*PI)*(.135 if i<2 else .155)*amp
  at.x+=(.09 if i<2 else -.05)*reach
  at.y+=.045*reach
  dog._leg(i,at,0.0)
 leg_calls+=4
 var face:Node3D=dog.get("visual_face")
 if face and face.has_method("drive"):
  var head:Transform3D=dog._w(&"head")
  face.call("drive",s.to_global(head.origin+Vector3(1.,-.08,0.)),0.,elapsed)

# Four key accents: flinch / arms out / one palm plants / push off with bent knees.
# Sample one pose first so repeated observe() calls do not accumulate rotations.
func pose_salt_recovery(sec:float)->void:
 if not is_instance_valid(player) or not is_instance_valid(thief_skin):return
 var k:=smoothstep(0.,.09,sec)*(1.-smoothstep(.84,1.17,sec))
 if k<=0.:return
 player.seek(.10,true,true)
 var brace:=smoothstep(.34,.66,sec)
 var getup:=smoothstep(.53,.81,sec)*(1.-smoothstep(.86,1.14,sec))
 var names:=["chest","head","upper_arm_L","forearm_L","upper_arm_R","forearm_R","thigh_L","thigh_R","shin_L","shin_R"]
 var bends:=[Vector3(0.,.16,-.21+.53*getup),Vector3(-.10,-.27,.20),Vector3(-.87+.28*brace,0.,-.48),Vector3(-.15,0.,-.46-.40*getup),Vector3(1.07-.7*brace,0.,.31),Vector3(.32,0.,.71),Vector3(-.22,0.,.54+.34*getup),Vector3(.31,0.,-.32+.65*getup),Vector3(0.,0.,-.83),Vector3(.14,0.,-.45-.55*getup)]
 for i in names.size():
  var bone:int=thief_skin.find_bone(names[i])
  if bone>=0:
   var base_q:=thief_skin.get_bone_pose_rotation(bone)
   thief_skin.set_bone_pose_rotation(bone,base_q*Quaternion.IDENTITY.slerp(Quaternion.from_euler(bends[i]),k))

# Fence traversal uses the actual flat BoneDry raincoat skeleton. The torso
# follows the root arc while two-joint limbs reach/plant/tuck/land; this
# is the same skinned visitor and sack, not a floating whole-model tween.
var climb_phase:=-1.
var climb_hand_contact_m:=INF

func _climb_bone(name:String,at:Vector3,q:Quaternion,w:float)->void:
 var bone:=thief_skin.find_bone(name)
 if bone<0:return
 var pos:=thief_skin.get_bone_pose_position(bone).lerp(at,w)
 var rot:=thief_skin.get_bone_pose_rotation(bone).slerp(q,w)
 thief_skin.set_bone_pose_position(bone,pos)
 thief_skin.set_bone_pose_rotation(bone,rot)

func _climb_link(name:String,a:Vector3,b:Vector3,rest_a:Vector3,rest_b:Vector3,w:float)->void:
 var i:=thief_skin.find_bone(name)
 if i<0:return
 var rest:=thief_skin.get_bone_global_rest(i).basis.get_rotation_quaternion()
 var from:Vector3=(rest_b-rest_a).normalized()
 var to:Vector3=(b-a).normalized()
 _climb_bone(name,a,Quaternion(from,to)*rest,w)

# Return the joint and reachable endpoint for a two-bone contact solve.
func _climb_joint(start:Vector3,end:Vector3,l1:float,l2:float,bend:Vector3)->Array[Vector3]:
 var axis:Vector3=end-start
 var d:=clampf(axis.length(),absf(l1-l2)+.002,l1+l2-.003)
 if axis.length_squared()<.000001:axis=Vector3.DOWN
 var unit:=axis.normalized()
 var flat:=bend-unit*bend.dot(unit)
 if flat.length_squared()<.000001:flat=Vector3.RIGHT-unit*unit.x
 var across:=flat.normalized()
 var along:=(l1*l1-l2*l2+d*d)/(2.*d)
 var offset:=sqrt(maxf(0.,l1*l1-along*along))
 return [start+unit*along+across*offset,start+unit*d]

func pose_fence_climb(p:float,rail_x:float,rail_y:float,carrying:bool)->void:
 if not is_instance_valid(player) or not is_instance_valid(thief_skin):return
 climb_phase=clampf(p,0.,1.);climb_hand_contact_m=INF
 var w:=smoothstep(0.,.11,p)*(1.-smoothstep(.88,1.,p))
 if w<=.00001:return
 # Resample the unchanged active clip, so pose updates remain absolute even
 # when root travel is only vertical and while the shift has low frame rate.
 var payload_scale:=thief_skin.get_bone_pose_scale(sack_joint) if sack_joint>=0 else Vector3.ONE
 player.seek(player.current_animation_position,true,true)
 var crest:=sin(PI*p)
 var tuck:=smoothstep(.16,.42,p)*(1.-smoothstep(.70,.94,p))
 var lean:=Quaternion(Vector3.FORWARD,.42*crest)
 var rest_pelvis:=Vector3(0,.88,0)
 var pelvis:=Vector3(-.04*crest,.88-.11*tuck,0.)
 for part:String in ["pelvis","spine","chest","head","tail_1","tail_2","bag_cloth"]:
  var i:=thief_skin.find_bone(part)
  if i<0:continue
  var base:=thief_skin.get_bone_global_rest(i)
  var q:=lean*base.basis.get_rotation_quaternion()
  _climb_bone(part,pelvis+lean*(base.origin-rest_pelvis),q,w)
 for side:String in ["L","R"]:
  var sign_:= -1. if side=="L" else 1.
  var thigh_name:="thigh_"+side;var shin_name:="shin_"+side;var foot_name:="foot_"+side
  var rt:=thief_skin.get_bone_global_rest(thief_skin.find_bone(thigh_name))
  var rs:=thief_skin.get_bone_global_rest(thief_skin.find_bone(shin_name))
  var rf:=thief_skin.get_bone_global_rest(thief_skin.find_bone(foot_name))
  var hip:=pelvis+Vector3(0.,0.,sign_*.11)
  # One foot leads over the rail, then the second. Real limbs fold at both
  # knees; a hanging leg is released late and both absorb the landing.
  var split:=sin(PI*clampf(p+.10*sign_,0.,1.))
  var foot_goal:=Vector3((.19+.23*sign_)*crest,.05+.61*tuck+.115*split,sign_*(.11+.045*tuck))
  var pair:=_climb_joint(hip,foot_goal,rt.origin.distance_to(rs.origin),rs.origin.distance_to(rf.origin),Vector3(.93,0.,sign_*.09))
  var foot:Vector3=pair[1]
  _climb_link(thigh_name,hip,pair[0],rt.origin,rs.origin,w)
  _climb_link(shin_name,pair[0],foot,rs.origin,rf.origin,w)
  _climb_bone(foot_name,foot,Quaternion(Vector3.FORWARD,-.33*crest)*rf.basis.get_rotation_quaternion(),w)
  var upper:="upper_arm_"+side;var fore:="forearm_"+side
  var ru:=thief_skin.get_bone_global_rest(thief_skin.find_bone(upper))
  var re:=thief_skin.get_bone_global_rest(thief_skin.find_bone(fore))
  var rest_hand:=Vector3(HAND_GRIP_BIND.x,HAND_GRIP_BIND.y,sign_*HAND_GRIP_BIND.z)
  var shoulder:=pelvis+lean*(ru.origin-rest_pelvis)
  # Reach for the actual fence rail in local metres before and after the
  # hip clears it. During the high tuck the palm releases to allow a
  # comfortable arm length; the carrying hand secures the visible sack.
  var rail:=Vector3(rail_x,rail_y+.025,sign_*.24)
  var freehand:=Vector3(.30*crest,1.11+.12*crest,sign_*.34)
  var contact:float=1.-smoothstep(.34,.47,p)*(1.-smoothstep(.58,.71,p))
  var hand_goal:=freehand.lerp(rail,contact)
  if carrying and side=="R":
   hand_goal=Vector3(.34,1.16+.10*tuck,.43)
  var arms:=_climb_joint(shoulder,hand_goal,ru.origin.distance_to(re.origin),re.origin.distance_to(rest_hand),Vector3(-.55,-.58,sign_*.23))
  _climb_link(upper,shoulder,arms[0],ru.origin,re.origin,w)
  _climb_link(fore,arms[0],arms[1],re.origin,rest_hand,w)
  if contact>.98 and (not carrying or side=="L"):
   climb_hand_contact_m=minf(climb_hand_contact_m,arms[1].distance_to(rail))
 if sack_joint>=0:
  if carrying:
   var bind:=thief_skin.get_bone_global_rest(right_forearm)
   var pose:=thief_skin.get_bone_global_pose(right_forearm)
   var hand:=pose*(bind.affine_inverse()*HAND_GRIP_BIND)
   thief_skin.set_bone_pose_position(sack_joint,thief_skin.get_bone_pose_position(sack_joint).lerp(hand,w))
   thief_skin.set_bone_pose_rotation(sack_joint,thief_skin.get_bone_pose_rotation(sack_joint).slerp(Quaternion(Vector3.FORWARD,.20*crest),w))
   thief_skin.set_bone_pose_scale(sack_joint,Vector3.ONE)
  else:thief_skin.set_bone_pose_scale(sack_joint,payload_scale)
