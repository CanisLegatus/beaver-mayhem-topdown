extends RefCounted
## Anatomical flat-bind BoneDry courier. All positions are in the imported
## skeleton's +X-forward metre space; the yard turns the whole actor, not the skin.
const STRIDE:=.72
const STANCE:=.64
const KNOCK_BEATS: Array[float]=[.24,.49,.75]
const CONTACT_SHIFT:=.040
var rig:Skeleton3D
var bones:Dictionary={}
var rest_at:Dictionary[String,Vector3]={}
var rest_spin:Array[Quaternion]=[]
var leg_geometry:Dictionary[String,Array]={}
var arm_geometry:Dictionary[String,Array]={}
var hinge_end:=Vector3.ZERO
var left_below:=Vector3.ZERO
var right_below:=Vector3.ZERO
var shoulder_delta:=Vector3.ZERO
var old_foot:Dictionary={}
var old_phase:Dictionary={}
var stance_samples:=0
var max_slide:=0.0
var max_wrist_goal_error:=0.0
var knock_point:=Vector3.ZERO

func setup(r:Skeleton3D)->void:
 rig=r
 bones.clear();rest_at.clear();rest_spin.clear();leg_geometry.clear();arm_geometry.clear()
 for i in rig.get_bone_count():
  var id:String=String(rig.get_bone_name(i))
  bones[id]=i
  var bind:=rig.get_bone_global_rest(i)
  rest_at[id]=bind.origin
  rest_spin.append(bind.basis.get_rotation_quaternion())
  assert(rig.get_bone_parent(i)<0,"courier bind must keep separate physical joint pivots")
 for side in ["L","R"]:
  var h:=_at("thigh_"+side)
  var k:=_at("shin_"+side)
  var f:=_at("foot_"+side)
  leg_geometry[side]=[h.distance_to(k),k.distance_to(f),(k-h).normalized(),(f-k).normalized(),
   int(bones["thigh_"+side]),int(bones["shin_"+side]),int(bones["foot_"+side])]
  var shoulder:=_at("upper_arm_"+side)
  var elbow:=_at("forearm_"+side)
  var side_sign:float=-1. if side=="L" else 1.
  # Inside paw grip, measured from finished geometry and unchanged in posed space.
  var grip:=Vector3(.035,.705,side_sign*.322)
  arm_geometry[side]=[shoulder,shoulder.distance_to(elbow),elbow.distance_to(grip),
   (elbow-shoulder).normalized(),(grip-elbow).normalized(),Vector3(-.25,-.53,side_sign*.66),
   int(bones["upper_arm_"+side]),int(bones["forearm_"+side])]

func reset_stance()->void:
 old_foot.clear()
 old_phase.clear()

func _at(which:String)->Vector3:
 return rest_at[which]

func _pose_joint(which:String,p:Vector3,q:=Quaternion.IDENTITY)->void:
 _pose_bone(bones[which],p,q)

func _pose_bone(i:int,p:Vector3,q:Quaternion)->void:
 rig.set_bone_pose_position(i,p)
 rig.set_bone_pose_rotation(i,q*rest_spin[i])

# The flat rig is solved serially. Avoid allocating an Array per IK solve;
# the arm captures the endpoint before writing any transforms.
func _hinge(start:Vector3,target:Vector3,upper:float,lower:float,direction:Vector3)->Vector3:
 var axis:Vector3=(target-start).normalized()
 if axis.length_squared()<.9:axis=Vector3.DOWN
 var span:=clampf(start.distance_to(target),absf(upper-lower)+.003,upper+lower-.002)
 var along:=(upper*upper-lower*lower+span*span)/(2.0*span)
 var guide:=(direction-axis*axis.dot(direction)).normalized()
 var mid:=start+axis*along+guide*sqrt(maxf(.0001,upper*upper-along*along))
 hinge_end=start+axis*span
 return mid

func _body(d:Vector3,lean:float,turn:float,tail_motion:float)->void:
 shoulder_delta=d
 _pose_joint("pelvis",_at("pelvis")+d,Quaternion(Vector3.RIGHT,tail_motion*.30))
 _pose_joint("spine",_at("spine")+d,Quaternion(Vector3.BACK,lean*.66))
 _pose_joint("chest",_at("chest")+d,Quaternion(Vector3.BACK,lean)*Quaternion(Vector3.UP,turn*.32))
 _pose_joint("head",_at("head")+d+Vector3(-lean*.16,0,0),Quaternion(Vector3.UP,turn)*Quaternion(Vector3.BACK,-lean*.27))
 _pose_joint("tail_1",_at("tail_1")+d,Quaternion(Vector3.UP,tail_motion*.42))
 _pose_joint("tail_2",_at("tail_2")+d,Quaternion(Vector3.UP,tail_motion*.65))

func _leg(side:String,hip:Vector3,ankle:Vector3,pitch:float)->void:
 var bind:Array=leg_geometry[side]
 var knee:=_hinge(hip,ankle,bind[0],bind[1],Vector3.RIGHT)
 _pose_bone(bind[4],hip,Quaternion(bind[2],(knee-hip).normalized()))
 _pose_bone(bind[5],knee,Quaternion(bind[3],(ankle-knee).normalized()))
 # Sole has a rigid full-weight boot; ground-locked horizontal throughout stance.
 _pose_bone(bind[6],ankle,Quaternion(Vector3.BACK,pitch))

func _arm(side:String,goal:Vector3)->Vector3:
 var bind:Array=arm_geometry[side]
 var from:Vector3=bind[0]+shoulder_delta
 var elbow:=_hinge(from,goal,bind[1],bind[2],bind[5])
 var endpoint:=hinge_end
 _pose_bone(bind[6],from,Quaternion(bind[3],(elbow-from).normalized()))
 _pose_bone(bind[7],elbow,Quaternion(bind[4],(endpoint-elbow).normalized()))
 max_wrist_goal_error=maxf(max_wrist_goal_error,endpoint.distance_to(goal))
 return endpoint

func carry(bag:Node3D,from_tray:=0.0,side_share:=0.0)->void:
 # Grip points on the untouched production bag. Side carry leaves the
 # knocking arm free; two hands present the opened bag from behind.
 var p:=Vector3(.400,.116,.00).lerp(Vector3(.367,.085,-.261),from_tray)
 var grip_l:=p.lerp(Vector3(0,.143,.274),side_share)
 left_below=_arm("L",rig.to_local(bag.to_global(grip_l)))
 p.x=-p.x
 right_below=_arm("R",rig.to_local(bag.to_global(p)).lerp(Vector3(.082,.83,.283),side_share))

func stand(t:float,turn:=0.,reach:=0.)->void:
 var adjust:=Vector3(.046*reach,-.013-.043*reach+.003*sin(t*2.35),.014*sin(t*1.41))
 _body(adjust,-.15*reach,turn,sin(t*1.4)*.06)
 for side in ["L","R"]:
  _leg(side,_at("thigh_"+side)+adjust,_at("foot_"+side),0.)

func walk(distance:float,weight:float=1.0,direction:float=1.0,reach:=0.)->bool:
 var phase:=fposmod(distance/STRIDE,1.)
 var wave:=sin(phase*TAU)
 var d:=Vector3(.041*reach,lerpf(-.014,-.041+.015*cos((phase-.15)*TAU*2.),weight)-.030*reach,-.020*wave*weight)
 _body(d,-.13*weight,.095*wave*weight,.14*wave*weight)
 var stepped:=false
 for side in ["L","R"]:
  var local_phase:=fposmod(phase+(.5 if side=="R" else 0.),1.)
  var planted:=local_phase<STANCE
  var x:=STRIDE*(STANCE*.5-local_phase)
  var lift:=0.
  var pitch:=0.
  if not planted:
   var u:=(local_phase-STANCE)/(1.-STANCE)
   # Equal slopes at lift-off / contact, after a fast middle transfer.
   var curve:=smoothstep(0.,1.,u)
   x=lerpf(-STRIDE*STANCE*.5,STRIDE*STANCE*.5,curve)
   lift=.084*pow(sin(PI*u),1.25)
   pitch=-.119*sin(TAU*u)
  var ankle:=_at("foot_"+side)+Vector3(x*weight*direction,lift*weight,0)
  _leg(side,_at("thigh_"+side)+d,ankle,pitch*weight*direction)
  var anchor:=rig.to_global(ankle)
  if planted and old_phase.get(side,false) and weight>.999:
   stance_samples+=1
   max_slide=maxf(max_slide,anchor.distance_to(old_foot[side]))
  if planted and old_phase.has(side) and not old_phase[side] and weight>.55:stepped=true
  old_foot[side]=anchor;old_phase[side]=planted
 return stepped

func dismount(p:float)->void:
 var q:=smoothstep(0.,1.,p)
 var d:=Vector3(.025*sin(PI*q),lerpf(-.30,-.037,q),.032*sin(PI*q))
 _body(d,-.48*(1.-q),.21*(1.-q),.13*sin(PI*q))
 for side in ["L","R"]:
  var u:=smoothstep(0.,1.,clampf((p-(.23 if side=="R" else 0.))/.77,0.,1.))
  var ankle:=_at("foot_"+side)+Vector3(.20*(1.-u),.23*(1.-u)+.046*sin(PI*u),0)
  _leg(side,_at("thigh_"+side)+d,ankle,-.14*sin(PI*u))

func greet(t:float,bag:Node3D)->void:
 # From the stand-off mark a short open-paw hello replaces striking air.
 var hello:=sin(PI*clampf((t-.05)/.90,0.,1.))
 stand(t,-.074*sin(t*1.6))
 carry(bag,0.,1.)
 _arm("R",Vector3(.082,.83,.283).lerp(Vector3(.12,1.234,.412),hello))

func knock(t:float,bag:Node3D,plate_world:Vector3)->void:
 var stage:=fposmod(t,4.35)
 stand(t,.17*sin(t*1.28)*(1.-smoothstep(.0,.70,1.-stage)))
 carry(bag,0.,1.)
 var tap:=0.
 for beat:float in KNOCK_BEATS:
  tap=maxf(tap,1.-smoothstep(0.,.122,absf(stage-beat)))
 var goal:=right_below.lerp(rig.to_local(plate_world)-Vector3(CONTACT_SHIFT,0,0),tap)
 knock_point=rig.to_global(_arm("R",goal)+Vector3(CONTACT_SHIFT,0,0))

func metrics()->Dictionary:
 return {"samples":stance_samples,"max_stance_frame_slide_m":max_slide,"furthest_unreachable_grip_m":max_wrist_goal_error}
