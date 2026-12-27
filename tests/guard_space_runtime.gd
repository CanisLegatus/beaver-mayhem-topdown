extends "res://tests/guard_free_look.gd"
const Tray=preload("res://scripts/jobs/guard_durak_tray.gd")
const Lab=preload("res://scripts/jobs/guard_shift_lab.gd")
const Cozy=preload("res://scripts/jobs/guard_cozy_set.gd")
const DurakRules=preload("res://scripts/minigames/guard_durak_rules.gd")
var dog:Node3D
var traveled:=0.0
var max_step:=0.0
var last_point:=Vector3.ZERO
var path_bounds:=AABB()
var arrivals:Array[StringName]=[]
var pose_collisions:=0
var probe:=CapsuleShape3D.new()

class LabOwner extends Node:
 var lab_front:=false
 var mode:="jobs"
 var separated:Node
 var low_quality:=false

func _test()->void:
 var direct:=false
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):pictures=a.trim_prefix("capture=")
  elif a=="lab_entry":direct=true
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 if direct:
  var owner:=LabOwner.new()
  root.add_child(owner)
  var host:=Control.new()
  host.size=Vector2(960,540)
  owner.add_child(host)
  var lab:=Lab.new()
  owner.add_child(lab)
  lab.begin(owner,host)
  table=lab.screen.content
 else:
  g=Game.new();root.add_child(g);await process_frame
  await button(g.view.panel.get_node("FrontMenu").actions.Districts)
  await button(g.view.panel.get_node("OpenTestJobs"))
  await button(g.view.panel.get_node("GuardShiftLab"))
  table=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 print("GUARD_SPACE_ACTUAL_SHIFT_READY mode=", "direct lab" if direct else "menu")
 if not pictures.is_empty():table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 head=table.head_look;flow=table.supply
 dog=table.cozy.dog
 var link:Node=table.zhuchka_link
 var walker:Node=head.walk
 check(not table.has_meta("guard_warming") and is_instance_valid(walker) and walker.collider_count>12,"real prewarmed guard entry")
 check(dog.position.is_equal_approx(Cozy.BED_AT) and dog.position.distance_to(table.table_transform.origin)>1.65,"dog rests away from desk")
 check(table.durak_tray.visible and is_instance_valid(table.durak_tray.find_child("WalkCollision",true,false)),"modeled permanent card stand blocks movement")
 dog.mark_reached.connect(func(mark:StringName):arrivals.append(mark))
 last_point=dog.global_position
 path_bounds=AABB(last_point,Vector3.ZERO)
 probe.radius=.115;probe.height=.42
 check(not link.behavior.idle_approach,"no unrequested player-seat visits")
 # Test world-space occlusion with colliders from the actual imported furniture.
 await physics_frame
 await process_frame
 await button(walker.button);await wait(1.12)
 check(walker.active,"stand in actual 3D space")
 var to:Vector3=Cozy.BED_AT+Vector3(.20,.24,-.25)
 var aim:Vector3=(to-table.camera.position).normalized()
 await swipe(Vector2(-wrapf(atan2(-aim.x,-aim.z)-head.yaw,-PI,PI),head.pitch-asin(aim.y))/head.SENSITIVITY,16)
 await wait(.35)
 await frame("01-standing-layout")
 await button(walker.button);await wait(1.32)
 check(not walker.active,"return to work chair")
 await focus("dog")
 await frame("02-waiting-zhuchka")
 await button(head.primary)
 check(table.durak_panel.visible and dog.travel_active() and dog.position.distance_to(Tray.DOG_SEAT)>.6,"play request visibly starts travel, no warp")
 await wait(.54)
 check(not table.view_in_motion and table.camera.position.distance_to(Tray.PLAYER_EYE)<.01,"camera at new clear game angle")
 var whole_world:World3D=table.viewport.find_world_3d()
 for x:float in [-.10,0.,.10]:
  for z:float in [-.14,0.,.14]:
   var dest:=Tray.LOCATION+Vector3(x,.020,z)
   var ray:=PhysicsRayQueryParameters3D.create(table.camera.global_position,dest,walker.MASK)
   check(whole_world.direct_space_state.intersect_ray(ray).is_empty(),"chair/desk do not obscure physical card sector %s"%str(Vector2(x,z)))
 for index in 6:
  var card_on_table:=Tray.LOCATION+Vector3(.04,.023,Tray.slot_offset(index))
  var screen:Vector2=table.camera.unproject_position(card_on_table)
  var visual:Vector2=screen*table.table_hit.size/Vector2(table.viewport.size)
  check(visual.x<499. and visual.x>70. and visual.y<450. and visual.y>70.,"all physical cards clear of the overlay")
 _route_tracker(true)
 await wait(.82)
 await frame("03-zhuchka-approaches")
 await wait(2.42)
 _route_tracker(false)
 check(not dog.travel_active() and dog.position.distance_to(Tray.DOG_SEAT)<.01 and arrivals==[&"table"] and dog.pose_name==&"sitting","arrives and sits once")
 check(traveled>.65 and max_step<.08 and pose_collisions==0,"continuous physical approach; no world-geometry clipping")
 var p:Control=table.durak_panel
 if not p.has_live_deal():
  var stake:=_find(p,"Играть за $10")
  check(is_instance_valid(stake),"real paid stake option")
  if stake:await button(stake)
 check(p.has_live_deal(),"actual paid deal started in the test wallet")
 await wait(.64)
 if p.rules.table.is_empty():
  for child:Node in p._cards.get_children():
   if child is Button and not child.disabled:
    await button(child)
    break
 await wait(1.47)
 check(not p.rules.table.is_empty() and not table.durak_tray.table_cards.is_empty(),"real move places a card on the physical stand")
 await frame("04-durak-no-chair")
 if p.has_live_deal():
  var snapshot:Array=p.rules.hands.duplicate(true)
  var postpone:=_find(p,"Отложить")
  if postpone:await button(postpone)
  check(not p.visible and p.has_live_deal() and p.rules.hands==snapshot,"pause keeps hands before dog returns")
 else:
  p.close_game()
  check(not p.visible,"close the invite without wagering")
 _route_tracker(true)
 await wait(3.55)
 _route_tracker(false)
 check(not dog.travel_active() and dog.position.distance_to(Cozy.BED_AT)<.01 and arrivals==[&"table",&"bed"],"returns to separate bed")
 check(pose_collisions==0 and max_step<.08,"both routes clear of solid modeled fixtures")
 await frame("05-returns-home")
 print("GUARD_SPACE_RUNTIME ",checks-failure,"/",checks," travel=",traveled," maximum_frame_step=",max_step," pose_collisions=",pose_collisions," path=",path_bounds)
 quit(0 if failure==0 else 1)

func frame(name:String)->void:
 if pictures.is_empty() or DisplayServer.get_name()=="headless":return
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 await process_frame
 await super.frame(name)
 table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED

func _find(node:Node,caption:String)->Button:
 if node is Button and node.text==caption and node.is_visible_in_tree():return node
 for item:Node in node.get_children():
  var found:=_find(item,caption)
  if found:return found
 return null

func _route_tracker(on:bool)->void:
 last_point=dog.global_position
 if on:physics_frame.connect(_sample)
 else:physics_frame.disconnect(_sample)

func _sample()->void:
 var at:Vector3=dog.global_position
 var step:=at.distance_to(last_point)
 traveled+=step;max_step=maxf(max_step,step);last_point=at
 path_bounds=path_bounds.expand(at)
 if not dog.travel_active():return
 var query:=PhysicsShapeQueryParameters3D.new()
 query.shape=probe
 query.transform=Transform3D(dog.global_basis,at+Vector3.UP*.30)
 query.collision_mask=table.head_look.walk.MASK
 query.exclude=[dog.get_node("WalkActorCollision").get_rid()]
 # Front torso and rear haunches must clear the furniture while turning.
 for offset in [-.19,0.,.20]:
  query.transform=Transform3D(dog.global_basis,at+Vector3.UP*.30+dog.global_basis.x*offset)
  var hits:Array=table.viewport.find_world_3d().direct_space_state.intersect_shape(query,5)
  if not hits.is_empty():
   pose_collisions+=1
   if pose_collisions<12:
    for hit in hits:print("PROBE ",at," offset=",offset," collider=",hit.collider.get_path())
