extends SceneTree
# Campaign port and vessel controls, with no boat teleports or auto throttle.
const Game=preload("res://scripts/game.gd")
const Tap=preload("res://tests/field_hud_tap.gd")
const Coast=preload("res://scripts/world/north_coast.gd")
var total:=0
var failed:=0
var fingers:Dictionary={}
var steering:=0
var steer_button:Button
var overlaps:=0
var outbound_max:=0.
var profile:Dictionary={}
var voyage
func _initialize()->void:_test.call_deferred()
func check(ok:bool,what:String)->void:
 total+=1
 if not ok:failed+=1;printerr("FAIL harbor handoff: ",what)
func frames(n:int)->void:
 for i in n:await process_frame
func push_touch(id:int,at:Vector2,down:bool)->void:
 var event:=InputEventScreenTouch.new()
 event.index=id;event.pressed=down;event.position=at;root.push_input(event,true)
 if down:fingers[id]=at
 else:fingers.erase(id)
func drag(id:int,to:Vector2)->void:
 var event:=InputEventScreenDrag.new()
 event.index=id;event.position=to;event.relative=to-Vector2(fingers[id])
 root.push_input(event,true);fingers[id]=to
func point(surface:Control,u:float,v:float)->Vector2:
 return surface.get_global_transform_with_canvas()*Vector2(surface.size.x*u,surface.size.y*v)
func walk(surface:Control,offset:Vector2)->void:
 var start:=point(surface,.27,.54)
 push_touch(10,start,true)
 drag(10,start+surface.get_global_transform_with_canvas().basis_xform(offset))
func up(id:int)->void:
 if fingers.has(id):push_touch(id,fingers[id],false)
func yaw_point(boat,look:Vector3)->void:
 var d:Vector3=(look-boat.camera.position).normalized()
 var to_yaw:=atan2(-d.x,-d.z)
 var to_pitch:=asin(d.y)
 # Deliver the same right-thumb relative motion as a user would.
 var local:=Vector2(-wrapf(to_yaw-boat.yaw,-PI,PI)/.005,-(to_pitch-boat.pitch)/.0048)
 var start:=point(boat.surface,.67,.40)
 var transform:Transform2D=boat.surface.get_global_transform_with_canvas()
 push_touch(12,start,true)
 drag(12,start+transform.basis_xform(local));up(12)
func sail_tick()->void:
 await physics_frame
 if voyage.touches_dock(voyage.p) or voyage.clearance_at(voyage.p)<0.:overlaps+=1
 outbound_max=maxf(outbound_max,voyage.p.distance_to(voyage.berth))
func heading_hold(boat,wanted:int)->void:
 if wanted==steering:return
 if steering!=0 and is_instance_valid(steer_button):up(8)
 steering=wanted
 if wanted!=0:
  steer_button=boat.steer_l if wanted<0 else boat.steer_r
  push_touch(8,steer_button.get_global_rect().get_center(),true)
func sail_to(boat,target:Vector2,limit:float,tolerance:float)->bool:
 var deadline:=float(voyage.elapsed)+limit
 while voyage.elapsed<deadline and not voyage.docked:
  var error_v:Vector2=target-voyage.p
  if error_v.length()<tolerance:heading_hold(boat,0);return true
  var wanted:=atan2(error_v.x,error_v.y)
  var e:=wrapf(wanted-voyage.heading,-PI,PI)
  heading_hold(boat,0 if absf(e)<.026 else (1 if e>0. else -1))
  await sail_tick()
 heading_hold(boat,0)
 print("HARBOR boat failed waypoint ",target," pos=",voyage.p," hdg=",voyage.heading," incident=",voyage.incident)
 return false
func sample(name:String,began:int)->void:
 profile[name]=Time.get_ticks_usec()-began

func _test()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1280,577)
 root.content_scale_size=Vector2i(960,540)
 root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
 if not FileAccess.file_exists("res://assets/world30/world.bmw") or not ResourceLoader.exists("res://scripts/jobs/port_hub/lab.gd"):
  print("NORTH HARBOR HANDOFF BLOCKED: exact world or hub/vessel assets absent");quit(2);return
 var g=Game.new();root.add_child(g)
 var start:=Time.get_ticks_msec()
 while (not is_instance_valid(g.player) or g.mode=="loading") and Time.get_ticks_msec()-start<120000:await process_frame
 if not is_instance_valid(g.player):check(false,"actual Game startup");quit(1);return
 g.resume();g.set_immortal(true);g.sound.muted=true
 var door:Vector2=Coast.port(Coast.TERMINAL_ID).door
 g.player.position=door+Vector2(0,20.);g.level.stream_at(g.player.position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await frames(4)
 check(g.nearby_north_harbor() and g.view.hud.interact.visible and g.view.hud.interact.text.contains("ВОКЗАЛ"),"actual map context action")
 var tick:=Time.get_ticks_usec()
 await Tap.tap(g.view.hud.interact);await frames(4)
 sample("port_mount_plus_six_frames_us",tick)
 if not is_instance_valid(g.separated):check(false,"hub mounted");quit(1);return
 var hub=g.separated
 check(g.mode=="station" and not g.world.visible and hub.campaign_owner==g,"real port entered, 2D world frozen")
 check(hub.economy.route_id=="zone-3-3" and hub.city_bridge!=null,"real metropolis cargo authority")
 check(hub.surface.get_global_rect().size.distance_to(root.get_visible_rect().size)<2.,"port renderer fills wide phone canvas")
 var initial_yaw:float=hub.yaw
 check(absf(absf(initial_yaw)-PI)<.01,"city arrival faces the public concourse")
 var left:Vector2=point(hub.surface,.27,.54)
 var right:Vector2=point(hub.surface,.67,.43)
 push_touch(10,left,true);drag(10,left+Vector2(2.,0.))
 check(hub.touch.move_id==10 and hub.touch.axis==Vector2.ZERO and hub.touch.pad.visible,"floating centered port stick with deadzone")
 push_touch(12,right,true);drag(12,right+Vector2(20,0));await frames(2)
 check(hub.touch.move_id==10 and hub.touch.look_id==12 and absf(wrapf(hub.yaw-initial_yaw,-PI,PI))>.04,"separate simultaneous port look thumb")
 drag(12,right);up(12);up(10)
 check(hub.touch.axis==Vector2.ZERO and not hub.touch.pad.visible and absf(wrapf(hub.yaw-initial_yaw,-PI,PI))<.01,"port input releases cleanly")
 # Turn around using the right thumb to face the pier, not a camera teleport.
 var to_pier:Vector2=hub.surface.get_global_transform_with_canvas().basis_xform(Vector2(-PI/.005,0.))
 push_touch(12,right,true);drag(12,right+to_pier);up(12);await frames(2)
 check(absf(hub.yaw)<.01,"turn from concourse to pier via right thumb")
 var origin:Vector3=hub.body.position
 walk(hub.surface,Vector2(0,-60))
 var deadline:float=hub.age+12.
 while hub.body.position.z> -20.6 and hub.age<deadline:await physics_frame
 up(10);await frames(3)
 check(origin.z> -11. and hub.body.position.z< -20.1 and hub.contextual.get("key")=="sail","touch walks terminal to actual pier")
 tick=Time.get_ticks_usec()
 await Tap.tap(hub.action)
 await frames(4)
 sample("ship_mount_plus_six_frames_us",tick)
 if not is_instance_valid(hub.voyage):check(false,"actual vessel mounted from pier");quit(1);return
 var boat=hub.voyage;voyage=boat.voyage
 check(boat.ready_play and hub.paused_nav and voyage.port_id==Coast.TERMINAL_ID,"campaign boat, not standalone scene")
 check(boat.surface.get_global_rect().size.distance_to(root.get_visible_rect().size)<2.,"boat renderer fills wide phone canvas")
 check(voyage.docked and voyage.throttle==0. and not boat.more.visible,"boarding doesn't quietly release the ship")
 var walk_start:Vector3=boat.walker
 walk(boat.surface,Vector2(0,-60))
 var walk_deadline:float=voyage.elapsed+8.
 while boat.walker.z> -2.40 and voyage.elapsed<walk_deadline:await physics_frame
 up(10);await frames(5)
 check(walk_start.z>2. and boat.walker.z< -2.20,"touch actually walks through deck and wheelhouse door")
 yaw_point(boat,Vector3(.28,1.66,-3.20));await frames(6)
 if boat._focus()!="helm":
  print("HARBOR helm aim=",boat.yaw," ",boat.pitch," walker=",boat.walker," focus=",boat._focus())
  check(false,"aimed physical wheelhouse helm");quit(1);return
 await Tap.tap(boat.action);await frames(2)
 check(boat.helm and voyage.docked and boat.action.text=="Отдать швартовы","physical helm explicitly offers unmoor")
 await Tap.tap(boat.action);await frames(2)
 check(boat.helm and not voyage.docked and boat.more.visible and not boat.mooring.visible and boat.action.text=="Отойти от руля","unmoor once; no accidental re-dock")
 var coast_wait:float=voyage.elapsed+5.
 while voyage.elapsed<coast_wait:await sail_tick()
 check(not boat.mooring.visible and voyage.p.distance_to(voyage.berth)<2.5,"5s hesitation after unmoor still in the berth")
 var fuel_start:float=voyage.fuel
 await Tap.tap(boat.more);await Tap.tap(boat.more)
 var run_to:float=voyage.elapsed+42.
 while voyage.p.y<109. and voyage.elapsed<run_to:await sail_tick()
 check(voyage.p.y>=109. and voyage.speed>2. and voyage.fuel<fuel_start and overlaps==0,"actual throttle sails 109m through the real dock physics")
 if voyage.p.y<109.:quit(1);return
 print("HARBOR actual sail outbound ",voyage.p," speed=",voyage.speed," fuel=",voyage.fuel," overlap_frames=",overlaps)
 # Turn in open water and put the boat back down the approach by real
 # held rudder touch buttons, using position only to choose fixture inputs.
 if not await sail_to(boat,Vector2(-37.,111.),70.,4.):check(false,"actual rudder turn and first return leg");quit(1);return
 if not await sail_to(boat,Vector2(-17.,74.),55.,3.5):check(false,"real middle return leg");quit(1);return
 if not await sail_to(boat,Vector2(-1.0,44.),35.,1.4):check(false,"physical entrance approach");quit(1);return
 await Tap.tap(boat.less)
 if not await sail_to(boat,Vector2(0.,8.5),50.,1.15):check(false,"real berth approach without warp");quit(1);return
 await Tap.tap(boat.less)
 var settle:float=voyage.elapsed+5.
 while not boat.mooring.visible and voyage.elapsed<settle:await sail_tick()
 check(boat.mooring.visible and voyage.can_moor() and voyage.throttle==0. and overlaps==0 and outbound_max>109.,"safe distinct mooring action only on actual return")
 await Tap.tap(boat.mooring);await frames(4)
 check(voyage.docked and hub.economy.last_return==hub.economy.voyage_id and boat.landed,"return delivered into live port ledger once")
 print("HARBOR round-trip max_m=",outbound_max," fuel=",voyage.fuel," collisions=",overlaps)
 await Tap.tap(boat.port_btn);await frames(4)
 check(not is_instance_valid(hub.voyage) and not hub.paused_nav,"physical port resumed")
 var ledger=hub.economy
 var old_hub_id:int=hub.get_instance_id()
 var returned_id:int=ledger.last_return
 var saved_fuel:float=ledger.fuel
 var saved_hull:float=ledger.hull
 hub.back();await frames(4)
 check(g.mode=="playing" and g.world.visible and g.player.position.distance_to(door)<24. and not is_instance_valid(g.separated),"return to same mapped door")
 await frames(4)
 check(g.nearby_north_harbor() and g.view.hud.interact.visible,"harbor can reopen")
 tick=Time.get_ticks_usec()
 await Tap.tap(g.view.hud.interact);await frames(4)
 sample("warm_port_mount_plus_six_frames_us",tick)
 if not is_instance_valid(g.separated):check(false,"real port reentry");quit(1);return
 var reopened=g.separated
 check(reopened.get_instance_id()!=old_hub_id and reopened.economy==ledger and reopened.economy.last_return==returned_id and is_equal_approx(reopened.economy.fuel,saved_fuel) and is_equal_approx(reopened.economy.hull,saved_hull),"campaign port reentry preserves voyage ledger and hull/fuel")
 reopened.back();await frames(4)
 check(g.mode=="playing" and g.player.position.distance_to(door)<24.,"second normal return at same mapped entrance")
 print("HARBOR timings ",profile)
 print("NORTH HARBOR HANDOFF ",total-failed,"/",total)
 g.queue_free();await frames(2)
 quit(int(failed>0))
