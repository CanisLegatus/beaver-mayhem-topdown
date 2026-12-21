extends SceneTree
# Runs against the real shipped dog skin and original imported Sculta raincoat.
const Cast=preload("res://scripts/jobs/guard_chase_cast.gd")
const Driver=preload("res://scripts/jobs/zhuchka_motion.gd")
func _initialize()->void:
 call_deferred("_test")
func _test()->void:
 var space:=Node3D.new();root.add_child(space)
 var room:=Node3D.new();space.add_child(room)
 var d:=Driver.new();d.name="Zhuchka";room.add_child(d);d.position=Vector3(-.52,.028,-3.13)
 var raw:PackedScene=load("res://assets/jobs/guard/zhuchka-rigged-low.glb")
 if not raw:push_error("No shipped dog GLB");quit(2);return
 var model:=raw.instantiate();d.add_child(model)
 var sk:Skeleton3D=model.find_children("*","Skeleton3D",true,false).front()
 if not d.configure(sk,true):push_error("Shipped rig rejected");quit(2);return
 var yard:=Node3D.new();space.add_child(yard)
 var c:=Cast.new();var thief:=c.make_thief(yard)
 var p:=c.player
 if not p or not p.has_animation(&"scramble") or not p.has_animation(&"sneak_walk"):
  push_error("Missing runtime clips");quit(2);return
 var id:=d.get_instance_id();var home:=d.transform
 var prev_pose:=sk.get_bone_global_pose(sk.find_bone("paw_fore_L"))
 var max_stretch:=0.;var max_anchor_error:=0.
 var base_neck:=sk.get_bone_global_rest(sk.find_bone("head")).origin.distance_to(sk.get_bone_global_rest(sk.find_bone("neck")).origin)
 var max_paw:=0.;var min_y:=999.;var dummy_skeletons:=0;var foot_samples:=0
 for i in 180:
  var t:=float(i)/179.
  thief.position=Vector3(1.+2.*t,0.,-7.-7.*t);thief.visible=true
  c.tick("flee","dogs",t,1./60.,thief,yard)
  var paw:=sk.get_bone_global_pose(sk.find_bone("paw_fore_L"))
  var actual_neck:=sk.get_bone_global_pose(sk.find_bone("head")).origin.distance_to(sk.get_bone_global_pose(sk.find_bone("neck")).origin)
  max_stretch=maxf(max_stretch,absf(actual_neck-base_neck))
  max_paw=maxf(max_paw,prev_pose.origin.distance_to(paw.origin));min_y=minf(min_y,paw.origin.y);foot_samples+=1
 for i in 420:c.tick("quiet","dogs",0.,1./60.,thief,yard)
 for ch in yard.get_children():
  if ch.name=="Zhuchka" or ch.name=="Hound":dummy_skeletons+=1
 print("dog_id=",id," same=",id==d.get_instance_id()," returned=",d.transform.is_equal_approx(home)," leg_calls=",c.leg_calls," peak=",c.peak," min_paw=",min_y," paw_displacement=",max_paw," neck_length_error_m=",max_stretch," standins=",dummy_skeletons," clips=",p.get_animation_list()," pose=",d.pose_name)
 var ok:bool=c.dog_mode==0 and c.leg_calls>80 and c.peak>.8 and max_paw>.10 and max_stretch<.001 and min_y>=-.001 and d.transform.is_equal_approx(home) and dummy_skeletons==0 and d.is_processing()
 space.queue_free();quit(0 if ok else 1)
