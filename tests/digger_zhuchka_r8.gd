extends "res://tests/digger_quarry_service.gd"

func _test()->void:
 root.size=Vector2i(960,540);Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("JobTest_digger"))
 lab=g.view.guard_lab
 while not lab.ready_play:await process_frame
 var o=lab.ops
 var dog=o.dog
 var face=dog.visual_face
 var bed:Vector3=dog.global_position
 check(is_instance_valid(face) and face.head.is_visible_in_tree() and face.eyes.size()==2,"full rigged quarry AnatomicalFace with actual eyes")
 var seen_walk:=false;var sniffed:=false;var moved_head:=false
 var face_start:Vector3=face.global_position
 for i in 930:
  await process_frame
  seen_walk=seen_walk or dog.global_position.distance_to(bed)>.45
  sniffed=sniffed or dog._cue(&"sniff").y>.1
  moved_head=moved_head or face.global_position.distance_to(face_start)>.4
 check(seen_walk and sniffed and moved_head,"quarry rover actually walks, sniffs, and face follows without floating")
 check(o.operations.watch.seconds==0. and not o.operations.active(),"living dog does not start clock or spend resources")
 await aim(o.check_target)
 await button(lab.action)
 await button(o.confirm)
 o.operations.watch.raids.clear()
 check(await walk_to(Vector3(0.,0.,.62),6.),"actual walk to door")
 check(await walk_to(Vector3(0.,0.,-1.6),6.),"actual walk through hut threshold")
 check(await walk_to(Vector3(4.21,0.,.16),10.),"actual walk to feed area")
 # Keep this deterministic: send the same live rig to the outer authored
 # patrol mark and wait for its physical arrival (not teleporting it).
 var behavior=o.dog_link.behavior
 behavior._destination(&"watch")
 var mark:Vector3=o.dog_link.route_marks[&"watch"]
 for i in 145:
  if dog.global_position.distance_to(mark)<.02:break
  await process_frame
 check(dog.global_position.distance_to(bed)>.80,"dog actually away from feeding spot")
 await aim(o.feed_portion.global_position)
 check(lab.action_kind=="feed" and lab.action.is_visible_in_tree(),"physical bowl context independent of dog location")
 var food:int=o.operations.stock.food
 await button(lab.action)
 check(o.operations.stock.food==food-1 and o.feed_portion.visible,"real paid resource consumed, visible food waits for dog")
 var fed:=false
 for i in 270:
  await process_frame
  fed=fed or (dog.global_position.distance_to(bed)<.025 and dog.pose_name==&"sitting")
 print("FEED QA ",[fed,o.feed_portion.visible,behavior.feeding_pending,dog.global_position,dog.pose_name,behavior._route,o.dog_link._route_in_progress,behavior.clock])
 check(fed and not o.feed_portion.visible and not behavior.feeding_pending,"dog returns physically to bowl, eats and clears visible portion")
 print("DIGGER ZHUCHKA R8 ",checks-failures,"/",checks)
 g.queue_free();await process_frame;await process_frame
 quit(0 if failures==0 else 1)
