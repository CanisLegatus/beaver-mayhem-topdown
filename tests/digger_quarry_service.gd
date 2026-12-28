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
 var sun_direction:Vector3=ops.sky.solar_vector
 await wait(1.0)
 check(run.watch.seconds==0. and ops.sky.solar_vector==sun_direction and run.stock.satiety==70. and not run.watch.finished,"sky and shift paused before check-in")
 lab.request_dig()
 check(lab.terrain.removed_total==0,"cannot dig before paying")
 print("QUARRY_ASSET ", [ops.clock_press,ops.desk_radar,ops.ore_bin,ops.machine.actor,ops.cast.dog_route,ops.delivery.phone.global_position])
 await aim(ops.check_target)
 print("QUARRY_CHECKIN_AIM ",[lab.action_kind,lab.cam.global_position,ops.check_target,lab._ray(3.),lab.body.position])
 check(lab.action_kind=="checkin" and lab.action.is_visible_in_tree(),"physical clock on sightline")
 if lab.action_kind!="checkin":
  quit(4);return
 await button(lab.action)
 check(ops.mode=="lease" and not run.active() and run.balance.call()==88,"physical check-in requests confirmation before rent")
 await shot("01-check-in")
 await button(ops.confirm)
 check(run.active() and run.balance.call()==52 and run.expenses==36,"button pays the $36 lease exactly once")
 check(not run.begin() and run.balance.call()==52,"no repeated debit")
 await wait(.35)
 check(run.watch.seconds>0. and ops.sky.solar_vector!=sun_direction,"scientific sky and active clock advance only after lease")
 # Controlled schedule keeps the courier assertions independent of the raid fixture below.
 run.watch.raids.clear()
 check(await walk_to(Vector3(-1.17,0.,2.19),5.),"walk to phone")
 await aim(ops.PHONE+Vector3.UP*.12)
 print("QUARRY_PHONE ",[lab.action_kind,lab.cam.global_position])
 if lab.action_kind=="phone":await button(lab.action)
 check(ops.mode=="order","modeled phone opens shared ordering")
 if ops.mode!="order":quit(3);return
 await button(ops.lines.diesel[3])
 await button(ops.lines.food[3])
 await button(ops.express_button)
 await button(ops.confirm)
 check(run.watch.delivery.asked.diesel==1 and run.watch.delivery.asked.food==1 and run.expenses==72 and run.balance.call()==16,"ordered diesel and dog food at known express price")
 var pack:Dictionary=run.watch.delivery.packed.duplicate()
 check(await walk_to(Vector3(0,0,.62),6.),"reach hut door")
 check(await walk_to(Vector3(0,0,-1.80),6.),"walk outside")
 check(await walk_to(Vector3(5.36,0,-1.90),11.),"reach modeled receiving area")
 var until:=float(run.watch.delivery.get("due",run.watch.seconds))
 if until>=run.watch.seconds:await wait(until-float(run.watch.seconds)+.15)
 check(ops.delivery.courier.visible and ops.delivery.car.visible and ops.delivery.delivery_phase=="knock","same native animated courier and van arrived")
 var mark:Vector3=ops.delivery.door.to_global(Vector3(.43,1.05,.03))
 await aim(mark)
 print("QUARRY_DOOR ",[lab.action_kind,lab.body.position,mark,ops.delivery.delivery_phase])
 if lab.action_kind=="knock":await button(lab.action)
 check(run.watch.delivery.phase=="open","physical model door opens")
 await wait(1.40)
 await aim(ops.delivery.bag.global_position+Vector3.UP*.10)
 print("QUARRY_BAG ",[lab.action_kind,lab.body.position,ops.delivery.bag.global_position,ops.delivery.visible_bag_count(),pack])
 if lab.action_kind=="receive":await button(lab.action)
 check(ops.mode=="bag" and ops.delivery.visible_bag_count()==pack.diesel+pack.food,"physical ordered items are countable in open bag")
 if ops.mode=="bag":await button(ops.confirm)
 check(run.stock.diesel==2+pack.diesel and run.stock.food==1+pack.food and run.watch.delivery.phase=="leave","accepted physical items, actual stocks updated")
 # Feed from the physical interaction, then trigger a scheduled ordinary
 # raid. The actual dog rig must travel and reach the visible thief.
 check(await walk_to(Vector3(4.21,0.,.16),6.),"free walk from delivery to feed point")
 await aim(ops.DOG_AT+Vector3.UP*.25)
 print("QUARRY_FEED ",[lab.action_kind,lab.body.position,ops.dog.global_position])
 if lab.action_kind=="feed":await button(lab.action)
 check(run.stock.satiety>=90.,"feed through physical Zhuchka interaction")
 var old_dog:Vector3=ops.dog.global_position
 var patrol_at:=ceili(float(run.watch.seconds))+1
 run.watch.raids.append([patrol_at,9,8,0,0,0,0])
 var intercepted:=false
 var moved:=false
 for turn in 28:
  await wait(.25)
  moved=moved or ops.dog.global_position.distance_to(old_dog)>.18
  if run.watch.last=="dogs":
   intercepted=true
   break
 check(moved and intercepted and run.stolen==0,"actual dog path deters the fuel thief")
 await shot("07-dog-intercepts")

 # The harness exposes one genuine preseeded seam by using the production
 # voxel operation at known fixture coordinates. Full shovel animation is
 # independently walked/tested; no fabricated ore is inserted in inventory.
 var floor_=lab.terrain
 var seam:Dictionary=floor_.deposits[0]
 for cell:Vector3i in seam.cells:
  for height in range(Terrain.DIM.y-3,cell.y-1,-1):
   var c:=Vector3i(cell.x,height,cell.z)
   if int(floor_.get_cell(c)) in [0,4]:continue
   var result:Dictionary=floor_.dig(floor_.center(c)+Vector3.UP*.205,Vector3.UP,Vector3(-100.,0.,0.),true,true,height>cell.y)
   run.collect(result)
  if run.carried_ore>0:break
 check(run.carried_ore>0,"picked up actual removed preseed ore, not fixture coin credit")
 check(await walk_to(Vector3(2.85,0.,.18),5.),"walk to the physical ore bin")
 await aim(ops.bin_target)
 var ore_count:=int(run.carried_ore)
 var before_sale:=int(run.balance.call())
 print("QUARRY_SELL ",[lab.action_kind,lab.body.position,ops.bin_target,ore_count])
 if lab.action_kind=="sell":await button(lab.action)
 await wait(.55)
 check(ore_count>0 and run.carried_ore==0 and run.sold_ore==ore_count and run.balance.call()==before_sale+ore_count*run.RATE and ops.ore_pile.visible,"physical delivery to ore bin paid on contact exactly once")
 await shot("08-sale")

 # Let production physics end the shift while we are still at the ore
 # bin. The test only advances the fixture clock; checkout is real input.
 run.watch.raids.clear();run.watch.index=0;run.watch.stage="quiet";run.watch.started=959.70;run.watch.seconds=959.70
 var before_bell:Vector3=lab.body.position
 var already_paid:=int(run.balance.call())
 await wait(.6)
 check(ops.mode.is_empty() and run.watch.seconds==960. and run.checkout_pending() and lab.body.position.distance_to(before_bell)<.15,"16-minute bell is nonmodal and does not teleport")
 check(not lab.dig_button.visible and not lab._is_working(),"all earning and work stopped before checkout")
 lab.back();if lab.closing:printerr("FAIL left without checkout");quit(1);return
 check(await walk_to(Vector3(0,0,-1.80),6.) and await walk_to(Vector3(0,0,.62),6.) and await walk_to(Vector3(.85,0,2.52),6.),"actual steering returns through the hut door to the terminal after the bell")
 await aim(ops.check_target)
 if lab.action_kind=="checkout":await button(lab.action)
 check(ops.mode=="receipt" and run.state.phase=="finished" and not run.checkout(),"physical checkout opens one receipt")
 check(ops.paragraph.text.contains("Чистый итог") and not lab.dig_button.visible and run.balance.call()==already_paid,"receipt displays net without a duplicate payout")
 await shot("09-shift-receipt")
 print("QUARRY_SERVICES %d/%d"%[checks-failures,checks])
 quit(0 if failures==0 else 1)
