extends SceneTree
const Team=preload("res://scripts/jobs/guard_raccoon_service_team.gd")
const Helmet=preload("res://scripts/jobs/guard_raccoon_trophy_helmet.gd")
const Raccoon=preload("res://assets/jobs/guard/raccoon/raccoon.glb")
const Low=preload("res://assets/jobs/guard/raccoon/raccoon-low.glb")
class Fixture extends Node:
 var low_quality:=true
 var sound=null
 var night={"finished":false,"seed":23}
 var head_look=null
var bad:=0
var checks:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL ",label)
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var fixture:=Fixture.new();root.add_child(fixture)
 var team:=Team.new();root.add_child(team);team.setup(fixture,null)
 var snapshots:Dictionary={}
 for j in Team.CREW_COUNT:
  team._visual_pose(j,18.-1./60.,63.,1./60.)
  snapshots[j]=team.cast[j].ground_pos
  team._visual_pose(j,18.,34.,1./60.,18.)
  check(snapshots[j].distance_to(team.cast[j].ground_pos)<.12,"no position snap on defeat actor %d"%j)
 var max_delta:=0.;var ran:=0;var boarded:=0
 for tick in range(1,961):
  var elapsed:=18.+tick/60.
  for j in Team.CREW_COUNT:
   var before:Vector3=team.cast[j].ground_pos
   var visible:bool=team.cast[j].body.visible
   team._visual_pose(j,elapsed,34.,1./60.,18.)
   var row:Dictionary=team.cast[j]
   if visible and row.body.visible:max_delta=maxf(max_delta,before.distance_to(row.ground_pos))
   if row.body.visible and row.pose=="panic" and row.speed>3.:ran+=1
   if visible and not row.body.visible and row.ground_pos.distance_to(Team.ENTRY[0])<.15:boarded+=1
 check(max_delta<.10,"bounded movement per 60Hz frame")
 check(ran>300,"all crew visible while sprinting")
 check(boarded==5,"all five leave at van boarding point, got %d"%boarded)
 for scene in [Raccoon,Low]:
  var animal:=scene.instantiate() as Node3D
  root.add_child(animal);await process_frame
  var helmet:=Helmet.attach(animal)
  check(is_instance_valid(helmet) and helmet is BoneAttachment3D,"authored helmet attached")
  check(Helmet.attach(animal)==helmet,"attachment idempotent")
  check(not helmet.visible,"hidden until trophy state")
  helmet.show()
  var rig:=helmet.get_parent() as Skeleton3D
  var head:=rig.find_bone("head")
  var a:Vector3=helmet.global_position
  rig.set_bone_pose_rotation(head,Quaternion(Vector3.RIGHT,.32))
  rig.force_update_all_bone_transforms();await process_frame
  check(helmet.get_child_count()==1 and helmet.global_transform.basis.is_finite(),"valid visible attachment during head animation")
  animal.queue_free()
 print("DEFEAT VISUAL ",checks-bad,"/",checks," max delta=",max_delta," run samples=",ran," entered van=",boarded)
 quit(int(bad>0))
