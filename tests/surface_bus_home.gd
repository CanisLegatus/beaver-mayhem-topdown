extends SceneTree

const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0
var game

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,description:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL surface bus: ",description)

func _frames()->void:
 await physics_frame;await physics_frame
 await process_frame;await process_frame

func _at(p:Vector2)->void:
 game.player.position=p
 game.camera.reset_smoothing()
 game.level.stream_at(p,true)
 game.external_action_age=0.0
 await _frames()

func tap(button:Button):
 for pressed in [true,false]:
  var t:=InputEventScreenTouch.new()
  t.index=7;t.pressed=pressed;t.position=button.get_global_rect().get_center()
  root.push_input(t,true)
  await process_frame
 await _frames()

func _run()->void:
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game)
 await process_frame
 var belt:bool="--world30-belt" in OS.get_cmdline_user_args()
 var deadline:=Time.get_ticks_msec()+180000
 while (game.level==null or game.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if game.level==null:_check(false,"boot timed out");quit(1);return
 var wide:bool=belt or "--world-10x-experiment" in OS.get_cmdline_user_args()
 if not wide:game.start_level(42,8)
 game.resume();game.sound.muted=true
 var service=game.surface_bus
 _check(not service.routes.is_empty(),"campaign has autonomous bus service")
 if service.routes.is_empty():quit(1);return
 var run:Dictionary=service.routes[0]
 if belt:
  var arcs:Array=service.routes.filter(func(r):return String(r.id).begins_with("bus:Д1/"))
  if arcs.is_empty():_check(false,"missing physical north belt service");quit(1);return
  run=arcs.front()
 var origin:Dictionary=run.phases[0].stop
 await _at(origin.position)
 var action:Button=game.view.hud.transit_button
 _check(action.visible and action.disabled,"empty curb only shows the next departure")
 game.open_transit()
 _check(game.mode=="playing","no timetable or boarding from an empty stop")
 _check(run.phases.size()>2 and run.total>9.,"real route and intermediate stops")
 var obs:Vector2=game.camera.get_screen_center_position()
 var screen:=Rect2(obs-game.view_world_half(),game.view_world_half()*2).grow(160.)
 var visible_spawn:=false
 var bus_was_offscreen:=false
 var selected:Dictionary={}
 for i in (ceili(run.total/.05)+200 if wide else 2000):
  var live=is_instance_valid(run.node)
  service.step(.05)
  if not live and is_instance_valid(run.node):
   bus_was_offscreen=true
   if screen.has_point(run.node.position):visible_spawn=true
  if run.open and run.phase.stop.id==origin.id and is_instance_valid(run.node) and run.phase_clock<2.:
   selected=run;break
 _check(bus_was_offscreen and not visible_spawn,"bus approaches from beyond camera")
 _check(not selected.is_empty(),"real bus opens its doors at curb")
 if selected.is_empty():quit(1);return
 var physical=run.node
 var d:float=Vector2(run.door).distance_to(origin.position)
 print("arriving ",run.id," at ",origin.name," door ",run.door," curb ",d)
 await _at(Vector2(run.door).move_toward(origin.position,minf(d,49.)))
 _check(action.visible and not action.disabled and "СЕСТЬ" in action.text,"door action when near the bus")
 _check(service.destination(run,run.phase) in action.text,"line and next stop on the visible button")
 _check(action.size.x<=225. and action.size.y<=58.,"two-line invitation fits HUD")
 _check(service.at_stop().id==run.id and service.door_stop().id==run.phase.stop.id,"one consistent global invitation")
 # Isolate nearest-door arbitration: a different stop was first in the
 # registry, but a second accessible door is physically closer to the hero.
 var alternate:Dictionary=run.duplicate()
 alternate.phase=run.phases[1]
 alternate.id="arbitration"
 alternate.door=Vector2(game.player.position).lerp(run.door,.4)
 service.doors.push_front(run)
 service.doors.append(alternate)
 _check(service.at_stop().id==alternate.id and service.door_stop().id==alternate.phase.stop.id and game.nearby_transit().id==alternate.phase.stop.id,"nearest door beats iteration order and nearby static shelter")
 service.doors.pop_front()
 service.doors.pop_back()
 if not action.visible or action.disabled:quit(1);return
 await tap(action)
 _check(game.mode=="transit" and game.separated!=null,"real touch boards without timetable")
 if game.mode!="transit":quit(1);return
 var ride=game.separated
 _check(is_same(run,ride.run) and ride.vehicle==physical,"same service and exact sprite, no switch")
 _check(game.transit_choices.is_empty() and not game.trip.has("to"),"no destination")
 var first:Vector2=ride.vehicle.position
 var phys_mode:int=game.world.process_mode
 _check(game.display.picture.visible and game.world.visible and game.display.viewport.disable_3d and game.display.viewport.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"real top-down world remains visible, no 3D viewport")
 _check(game.camera.get_viewport()==game.display.viewport and game.camera.is_current(),"same 2D world camera is used")
 _check(not game.player.visible and phys_mode==Node.PROCESS_MODE_DISABLED,"player is not a second passenger actor, world physical sim remains paused")
 _check(ride.vehicle.get_parent()==game.world and ride.vehicle.texture!=null,"bus is a visible Sprite2D in the map world")
 var world_bus:Vector2=ride.vehicle.texture.get_size()*ride.vehicle.scale
 _check(world_bus.x>=game.player.body_radius*17.0 and world_bus.x>world_bus.y*3.8,"street bus dimensions use the same actual world scale as the unchanged player")
 var max_step:=0.
 for i in 1600:
  var old:Vector2=ride.vehicle.position
  var test_dt:=1./60. if wide else .05
  service.step(test_dt);ride._step(test_dt)
  max_step=maxf(max_step,ride.vehicle.position.distance_to(old))
  if first.distance_to(ride.vehicle.position)>920.:break
 _check(max_step<36.,"no jump while driving")
 _check(not run.open and not ride.exit_button.visible,"doors close in motion")
 game._cancel_separate_by_input()
 _check(game.mode=="transit" and game.separated==ride,"Escape cannot teleport back")
 var limit:=Time.get_ticks_msec()+6000
 var cell:=Vector2i(-1,-1)
 while Time.get_ticks_msec()<limit:
  await process_frame
  cell=Vector2i((ride.vehicle.position/800.0).floor())
  if game.level.loaded.has(cell):break
 _check(ride.vehicle.position.distance_to(first)>800.0 and game.player.position.distance_to(ride.vehicle.position)<12.,"bus traverses more than a chunk with player aboard")
 _check(game.level.loaded.has(cell) and game.level.loaded[cell].visible,"actual chunks stream and render at the bus position")
 _check(game.camera.get_screen_center_position().distance_to(ride.vehicle.position)<155.0,"world camera tracks the bus with road anticipation and no separate render")
 var point:Vector2=ride.vehicle.position
 var road:Vector2=run.phase.curve.get_closest_point(point)
 _check(point.distance_to(road)<47.0,"bus follows the booked road, with an ordinary lane offset")
 if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("/tmp/beaver_surface_bus.png")
 var next=run.phase.next
 for k in 2:
  for i in 4500:
   service.step(.05);ride._step(.05)
   if run.open and run.phase.stop.id==next.id:break
  _check(game.mode=="transit" and run.open and run.phase.stop.id==next.id and ride.vehicle==physical,"continuous service stop "+str(k))
  print("dwell ",k," ",run.phase.stop.id," ",run.node.position)
  if k==0:next=run.phase.next
 _check(ride.exit_button.visible,"voluntary exit at second stop")
 var expected:Vector2=run.phase.stop.position
 var target:Vector2=run.door
 var suggested:Vector2=service.landing(run)
 print("landing ",suggested," door ",target," curb ",expected)
 await tap(ride.exit_button)
 print("exit ",game.mode," position ",game.player.position," dist ",game.player.position.distance_to(expected)," from door ",game.player.position.distance_to(target))
 _check(game.mode=="playing" and game.player.position.distance_to(expected)<100.,"exit at present curb")
 _check(game.player.position.distance_to(target)<=96. and not game.level.blocked(game.player.position,19.) and game.line_clear(game.player.position,target),"clear landing immediately by door without crossing obstacles")
 _check(game.player.visible and game.camera.position.is_zero_approx() and game.world.process_mode!=Node.PROCESS_MODE_DISABLED,"player and camera restored")
 _check(is_instance_valid(physical) and run.node==physical and service.rider.is_empty(),"vehicle kept after alighting")
 if game.mode!="playing":quit(1);return
 await _frames()
 var transfer:Dictionary=run.phase.stop
 var onward:Dictionary=run.phase.next
 var prior:Dictionary=run.phases[1].stop
 var tap_point:Vector2=action.get_global_rect().get_center()
 var original_offer:String=game.view.hud.transit_offer
 var down:=InputEventScreenTouch.new()
 down.index=7;down.pressed=true;down.position=tap_point
 root.push_input(down,true)
 await process_frame
 # Let the displayed service leave and another arrive on exactly the
 # same line towards the same next stop before lifting the finger.
 var substitute:Dictionary={}
 for i in 7500:
  service.step(.05)
  var near:Dictionary=service.at_stop()
  if not near.is_empty() and near.id!=run.id and near.label==run.label and near.phase.stop.id==transfer.id and near.phase.next.id==onward.id and near.phase_clock<2.:
   substitute=near
   break
 await _frames()
 var up:=InputEventScreenTouch.new()
 up.index=7;up.pressed=false;up.position=tap_point
 root.push_input(up,true)
 await _frames()
 _check(not substitute.is_empty() and game.view.hud.transit_offer!=original_offer,"another real service arrives with the same caption")
 _check(game.mode=="playing","release cannot board a replacement bus")
 if game.mode!="playing" or substitute.is_empty():quit(1);return
 await tap(action)
 _check(game.mode=="transit" and game.separated.vehicle==substitute.node,"fresh tap reboards in original direction")
 if game.mode!="transit":quit(1);return
 await tap(game.separated.exit_button)
 _check(game.mode=="playing","second voluntary exit")
 var returning:Dictionary={}
 for i in 7500:
  service.step(.05)
  var near:Dictionary=service.at_stop()
  if not near.is_empty() and near.label==run.label and near.phase.stop.id==transfer.id and near.phase.next.id==prior.id and near.phase_clock<2.:
   returning=near
   break
 await _frames()
 _check(not returning.is_empty() and service.destination(returning,returning.phase) in action.text,"opposite departure announced at same stop")
 if returning.is_empty():quit(1);return
 await tap(action)
 _check(game.mode=="transit" and game.separated.vehicle==returning.node,"return direction boards a real service")
 if game.mode!="transit":quit(1);return
 var back=game.separated
 for i in 4500:
  service.step(.05);back._step(.05)
  if returning.open and returning.phase.stop.id==prior.id:break
 _check(returning.open and returning.phase.stop.id==prior.id,"travels back by one stop")
 await tap(back.exit_button)
 _check(game.mode=="playing" and game.player.position.distance_to(returning.door)<=96. and not game.level.blocked(game.player.position,19.),"safe curb after actual return trip")
 game.queue_free();await process_frame
 print("Surface bus integration: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
