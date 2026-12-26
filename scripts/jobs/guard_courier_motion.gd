extends RefCounted
## Anatomical flat-bind BoneDry courier. All positions are in the imported
## skeleton's +X-forward metre space; the yard turns the whole actor, not the skin.
const STRIDE:=.72
const STANCE:=.64
const KNOCK_BEATS: Array[float]=[.24,.49,.75]
const CONTACT_SHIFT:=.040
var rig:Skeleton3D
var bones:Dictionary={}
var rest:Dictionary={}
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
 for i in rig.get_bone_count():
  var id:String=String(rig.get_bone_name(i))
  bones[id]=i
  rest[id]=rig.get_bone_global_rest(i)
  assert(rig.get_bone_parent(i)<0,"courier bind must keep separate physical joint pivots")

func reset_stance()->void:
 old_foot.clear()
 old_phase.clear()

func _at(which:String)->Vector3:
 return (rest[which] as Transform3D).origin

func _pose_joint(which:String,p:Vector3,q:=Quaternion.IDENTITY)->void:
 var i:int=bones[which]
 rig.set_bone_pose_position(i,p)
 rig.set_bone_pose_rotation(i,q*(rest[which] as Transform3D).basis.get_rotation_quaternion())

func _hinge(start:Vector3,target:Vector3,upper:float,lower:float,direction:Vector3)->Array[Vector3]:
 var axis:Vector3=(target-start).normalized()
 if axis.length_squared()<.9:axis=Vector3.DOWN
 var span:=clampf(start.distance_to(target),absf(upper-lower)+.003,upper+lower-.002)
 var along:=(upper*upper-lower*lower+span*span)/(2.0*span)
 var guide:=(direction-axis*axis.dot(direction)).normalized()
 var mid:=start+axis*along+guide*sqrt(maxf(.0001,upper*upper-along*along))
 return [mid,start+axis*span]

func _body(d:Vector3,lean:float,turn:float,tail_motion:float)->void:
 shoulder_delta=d
 _pose_joint("pelvis",_at("pelvis")+d,Quaternion(Vector3.RIGHT,tail_motion*.30))
 _pose_joint("spine",_at("spine")+d,Quaternion(Vector3.BACK,lean*.66))
 _pose_joint("chest",_at("chest")+d,Quaternion(Vector3.BACK,lean)*Quaternion(Vector3.UP,turn*.32))
 _pose_joint("head",_at("head")+d+Vector3(-lean*.16,0,0),Quaternion(Vector3.UP,turn)*Quaternion(Vector3.BACK,-lean*.27))
 _pose_joint("tail_1",_at("tail_1")+d,Quaternion(Vector3.UP,tail_motion*.42))
 _pose_joint("tail_2",_at("tail_2")+d,Quaternion(Vector3.UP,tail_motion*.65))

func _leg(side:String,hip:Vector3,ankle:Vector3,pitch:float)->void:
 var h:Vector3=_at("thigh_"+side)
 var k:Vector3=_at("shin_"+side)
 var f:Vector3=_at("foot_"+side)
 var points:=_hinge(hip,ankle,h.distance_to(k),k.distance_to(f),Vector3.RIGHT)
 _pose_joint("thigh_"+side,hip,Quaternion((k-h).normalized(),(points[0]-hip).normalized()))
 _pose_joint("shin_"+side,points[0],Quaternion((f-k).normalized(),(ankle-points[0]).normalized()))
 # Sole has a rigid full-weight boot; ground-locked horizontal throughout stance.
 _pose_joint("foot_"+side,ankle,Quaternion(Vector3.BACK,pitch))

func _arm(side:String,goal:Vector3)->Vector3:
 var shoulder:=_at("upper_arm_"+side)
 var elbow:=_at("forearm_"+side)
 var side_sign:float=-1. if side=="L" else 1.
 # Inside paw grip, measured from finished geometry and unchanged in posed space.
 var grip:=Vector3(.035,.705,side_sign*.322)
 var from:=shoulder+shoulder_delta
 var fold:=Vector3(-.25,-.53,side_sign*.66)
 var reach:=_hinge(from,goal,shoulder.distance_to(elbow),elbow.distance_to(grip),fold)
 _pose_joint("upper_arm_"+side,from,Quaternion((elbow-shoulder).normalized(),(reach[0]-from).normalized()))
 _pose_joint("forearm_"+side,reach[0],Quaternion((grip-elbow).normalized(),(reach[1]-reach[0]).normalized()))
 max_wrist_goal_error=maxf(max_wrist_goal_error,reach[1].distance_to(goal))
 return reach[1]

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
