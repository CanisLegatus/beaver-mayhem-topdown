extends SceneTree
const Game=preload("res://scripts/game.gd")
const Terrain=preload("res://scripts/jobs/mining/voxel_quarry.gd")
var g
var lab
var failures:=0
var checks:=0
var capture:=""
var early:=false
var sparse:=false
var keep_rendering:=false
var tail_started:=false
var joy_id:=11
var frame_stats:Array=[]
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL DIGGER: ",msg)
func wait(s:float)->void:await create_timer(s).timeout
func touch(p:Vector2,pressed:bool,id:=7)->void:
 var ev:=InputEventScreenTouch.new();ev.position=p;ev.pressed=pressed;ev.index=id
 root.push_input(ev,true);await process_frame
func drag(p:Vector2,relative:Vector2,id:int)->void:
 var ev:=InputEventScreenDrag.new();ev.position=p;ev.relative=relative;ev.index=id
 root.push_input(ev,true);await process_frame
func button(b:Button)->void:
 if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:check(false,"button not usable "+str(b));return
 var p:=b.get_global_rect().get_center()
 await touch(p,true);await touch(p,false);await process_frame
func aim(at:Vector3)->void:
 var ray:Vector3=(at-lab.cam.global_position).normalized()
 var y:=atan2(-ray.x,-ray.z);var p:=asin(ray.y)
 var diff:=Vector2(-wrapf(y-lab.yaw,-PI,PI)/.005,(lab.pitch-p)/.0048)
 var start:=Vector2(620,228)
 await touch(start,true,8)
 var steps:=12 if DisplayServer.get_name()=="headless" else 8
 for i in steps:await drag(start+diff*(i+1)/float(steps),diff/float(steps),8)
 await touch(start+diff,false,8);await wait(.12)
func walk_to(at:Vector3,secs:=8.)->bool:
 var deadline:=Time.get_ticks_msec()+int(secs*1000.) # wall fallback only
 var fps:=30. if DisplayServer.get_name()=="headless" else 12.
 var frames:=int(secs*fps*.65)
 var point:=Vector2(75,414)
 await touch(point,true,joy_id)
 var i:=0
 while Vector2(at.x-lab.body.position.x,at.z-lab.body.position.z).length()>.12 and i<frames and Time.get_ticks_msec()<deadline+60000:
  var offset:Vector3=at-lab.body.position;offset.y=0.
  var d:=offset.length()
  var basis:=Basis(Vector3.UP,lab.yaw)
  var axis:=Vector2(offset.dot(basis.x),offset.dot(basis.z)).normalized()*clampf(d*2.7,.34,1.)
  await drag(point+axis*52.,Vector2.ZERO,joy_id)
  await process_frame;i+=1
 await touch(point,false,joy_id);await wait(.16)
 var ok:=Vector2(at.x-lab.body.position.x,at.z-lab.body.position.z).length()<.24
 print("DIGGER_WALK ",at," actual=",lab.body.position," ok=",ok)
 return ok
func shot(name:String)->void:
 if DisplayServer.get_name()=="headless" or capture.is_empty():return
 if sparse:lab.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK,"native "+name)
 var info=[name,lab.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),lab.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)]
 frame_stats.append(info);print("DIGGER_FRAME ",info)
 if sparse and not keep_rendering:lab.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture=a.trim_prefix("capture=")
  elif a=="early":early=true
  elif a=="sparse":sparse=true
 root.size=Vector2i(960,540);Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 print("DIGGER_CAPTURE_BEGIN ",Engine.get_process_frames())
 await button(g.view.panel.get_node("JobTest_digger"))
 lab=g.view.guard_lab
 var started:=Time.get_ticks_msec()
 while is_instance_valid(lab) and not lab.ready_play and Time.get_ticks_msec()-started<120000:await process_frame
 if not is_instance_valid(lab) or not lab.ready_play:check(false,"site ready");quit(2);return
 var ops=lab.ops
 var run=lab.operations
 print("QUARRY_STATE ",[lab.body.position,ops.check_target,ops.machine.actor,run.watch.seed,run.watch.seconds,run.practice,run.balance.call()])
 check(run.watch.seconds==0. and not run.active(),"physical entry does not begin a shift")
 check(not lab.terrain.legacy_fixture and lab.terrain._height(0.,-23.)>=13.8 and lab.terrain.removed_total==0,"default lease is unexcavated positive terrain")
 var sun_direction:Vector3=ops.sky.solar_vector
 await wait(1.0)
 check(run.watch.seconds==0. and ops.sky.solar_vector==sun_direction and run.stock.satiety==70. and not run.watch.finished,"sky and shift paused before check-in")
 lab.request_dig()
 check(lab.terrain.removed_total==0,"cannot dig before paying")
 print("QUARRY_ASSET ", [ops.clock_press,ops.desk_radar,ops.ore_bin,ops.machine.actor,ops.cast.dog_route,ops.delivery.phone.global_position])
 check(await walk_to(Vector3(.99,0.,2.93),5.),"physically approach the time clock before check-in")
 await aim(ops.check_target)
 await shot("00-terminal-before")
 print("QUARRY_CHECKIN_AIM ",[lab.action_kind,lab.cam.global_position,ops.check_target,lab._ray(3.),lab.body.position])
 check(lab.action_kind=="checkin" and lab.action.is_visible_in_tree(),"physical clock on sightline")
 if lab.action_kind!="checkin":
  quit(4);return
 await button(lab.action)
 check(ops.mode=="lease" and not run.active() and run.balance.call()==88,"physical check-in requests confirmation before rent")
 var panel_rect:Rect2=ops.panel.get_global_rect()
 check(panel_rect.end.y<=539.5,"lease card safe in 960x540")
 await shot("01-check-in")
 await button(ops.confirm)
 check(run.active() and run.balance.call()==52 and run.expenses==36,"button pays the $36 lease exactly once")
 check(not run.begin() and run.balance.call()==52,"no repeated debit")
 await wait(.35)
 await shot("01b-terminal-paid")
 if early:
  print("QUARRY_CHECKIN %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1);return
 check(run.watch.seconds>0. and ops.sky.solar_vector!=sun_direction,"scientific sky and active clock advance only after lease")
 check(await walk_to(Vector3(.10,0.,2.0),5.),"return to valid shovel approach")
 await aim(lab.RACK+Vector3.UP*.15)
 await wait(.15)
 print("QUARRY_SHOVEL ",lab.action_kind,lab.cam.global_position)
 check(lab.action_kind=="shovel","real pick-up reticle")
 if lab.action_kind=="shovel":await button(lab.action)
 check(lab.tool_taken,"shovel picked up after paying")
 await aim(lab.DRILL_RACK-Vector3.UP*.05)
 check(lab.action_kind=="drill" and lab.drill_rack.visible,"physical modeled drill on the rack")
 if lab.action_kind=="drill":await button(lab.action)
 check(lab.drill_taken and not lab.tool_taken and lab.rack.visible and not lab.drill_rack.visible and is_instance_valid(lab.drill_tip),"real tool switch, shovel returned")
 await shot("02b-auger-in-hut")
 check(ops.machine.actor and ops.machine.tip and ops.ore_bin and ops.desk_radar,"all imported game assets, not stand-ins")
 check(is_instance_valid(ops.dog.visual_face) and ops.dog.visual_face.head.is_visible_in_tree() and ops.dog.visual_face.eyes.size()==2,"full actual dog head on quarry skeletal rig")
 await shot("02-in-hut")
 await aim(ops.desk_radar.global_position+Vector3.UP*.15)
 check(lab.action_kind=="radar","radar body is selectable from the hut")
 if lab.action_kind=="radar":await button(lab.action)
 check(ops.pickup_ore and not ops.desk_radar.visible,"radar picked up into inventory")
 check(await walk_to(Vector3(0,0,.62),5.),"navigate work cabin freely")
 check(await walk_to(Vector3(0,0,-1.80),6.),"exit through door and reach the equipment level")
 check(await walk_to(Vector3(0,0,-4.0),5.),"reach untouched work surface")
 await aim(Vector3(.0,-.20,-4.55))
 var bore_before:int=lab.terrain.removed_total
 var before_drill:int=lab.drill_cycles
 if lab.dig_button.is_visible_in_tree() and not lab.dig_button.disabled:await button(lab.dig_button)
 await wait(1.05)
 check(lab.drill_cycles>before_drill and lab.terrain.removed_total>bore_before and lab.drill_contact_error<.09,"animated auger drills real untouched ground")
 await shot("03a-actual-drilled-hole")
 check(await walk_to(Vector3(0,0,-1.80),5.),"return to equipment level")
 await aim(Vector3(-2.2,-.37,-5.7))
 if ops.probe.is_visible_in_tree():await button(ops.probe)
 check(ops.radar_until>run.watch.seconds and ops.hand_radar.visible,"physical radar screen held up")
 await shot("03-directional-radar")
 check(await walk_to(Vector3(-2.33,0.,-1.77),6.),"reach right-hand side of actual excavator")
 await aim(ops.machine.seat.global_position-Vector3.UP*.42)
 print("QUARRY_MACHINE_AIM ",[lab.action_kind,ops.machine.actor.position,lab.body.position,ops.machine.seat.global_position])
 if lab.action_kind=="mount":await button(lab.action)
 check(ops.machine.engaged and lab.cam.get_parent()==ops.machine.seat,"actual camera sits in real machine")
 if ops.machine.engaged:
  await button(ops.engine_button)
  check(ops.machine.running,"ignition starts engine")
  await shot("04a-default-seat-view")
  await aim(Vector3(-3.32,-.05,-3.43))
  var h:Dictionary=lab._ray(4.5)
  print("QUARRY_CUT_AIM ",[h,lab.cam.global_position,ops.machine.actor.is_on_floor()])
  var material_before:int=lab.terrain.removed_total
  var fuel_before:=float(run.tank)
  if lab.dig_button.is_visible_in_tree() and not lab.dig_button.disabled:await button(lab.dig_button)
  await wait(1.7)
  check(lab.terrain.removed_total>material_before and lab.last_result.get("count",0)>0,"bucket lip reached and moved actual voxel terrain")
  check(run.tank<fuel_before and ops.machine.cut_contact_error<=.23,"fuel was spent and actual contact measured")
  await shot("04-engine-cab")
  var original:Vector3=ops.machine.actor.global_position
  var stick_at:=Vector2(83.,436.)
  await touch(stick_at,true,11)
  await drag(stick_at+Vector2(0.,44.),Vector2.ZERO,11)
  await wait(1.08);print("QUARRY_DRIVE_DEBUG ",[ops.machine.last_input,ops.machine.moving,ops.machine.running,ops.machine.arm_busy,ops.machine.nav_speed,original,ops.machine.actor.global_position]);await touch(stick_at,false,11)
  check(ops.machine.actor.global_position.distance_to(original)>.20,"mobile stick drives tracked machine")
  await wait(.25);await button(lab.action)
  check(not ops.machine.engaged and lab.cam.get_parent()==lab.body,"leave cabinet onto a valid footing")
  await aim(ops.machine.actor.global_position+Vector3.UP*.60);await shot("05-machine-from-yard")

 print("QUARRY_SMOKE %d/%d"%[checks-failures,checks])
 quit(0 if failures==0 else 1)
