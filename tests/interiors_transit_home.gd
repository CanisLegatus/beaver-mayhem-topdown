extends SceneTree

const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0
var game

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,description:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL interiors/transit: ",description)

func _frames()->void:
 await physics_frame;await physics_frame
 await process_frame;await process_frame

func _at(p:Vector2)->void:
 game.player.position=p
 game.camera.reset_smoothing()
 game.level.stream_at(p,true)
 game.external_action_age=0.0
 await _frames()

func _screen_shot(name:String)->void:
 if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--capture"):return
 await create_timer(.4).timeout
 await RenderingServer.frame_post_draw
 var shot:=root.get_texture().get_image()
 if shot!=null and not shot.is_empty():shot.save_png("/tmp/beaver_"+name+".png")

func _room_for(type:String)->Dictionary:
 var list:Array=game.building_portals.by_id.values()
 list.sort_custom(func(a,b):return Vector2(a.door).distance_squared_to(game.player.position)<Vector2(b.door).distance_squared_to(game.player.position))
 for site:Dictionary in list:
  if site.kind!=type:continue
  var safe:Dictionary=game.building_portals.resolve(game.level,site.id)
  if safe.is_empty():continue
  await _at(safe.approach)
  var local:Dictionary=game.nearby_building()
  if not local.is_empty() and local.id==site.id:return local
 return {}

func _run()->void:
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true
 var house:Dictionary=await _room_for("house")
 _check(not house.is_empty(),"real approach resolves ordinary home")
 if house.is_empty():quit(1);return
 var door:Vector2=house.door
 var normal:Vector2=house.normal
 var boundary:KinematicCollision2D=game.player.move_and_collide(-normal*48.0)
 _check(boundary!=null and game.player.position.distance_to(door)>3.0,"player cannot walk across the legacy shell threshold")
 await _at(house.approach)
 await _screen_shot("exterior_portal")
 var button:Button=game.view.hud.building_button if game.view.hud.building_button.visible else game.view.hud.interact
 _check(button.visible,"entrance action shown beside real door")
 button.pressed.emit()
 await _frames()
 _check(game.mode=="building" and game.separated!=null,"real prompt opens separate room")
 if game.separated==null:quit(1);return
 var room:Control=game.separated
 var first:Dictionary=room.plan.duplicate(true)
 var world_time:float=game.strategy.state.time
 var phys_pos:Vector2=game.player.position
 await create_timer(.65).timeout
 _check(not game.display.picture.visible and game.player.position==phys_pos and game.world.process_mode==Node.PROCESS_MODE_DISABLED,"exterior render and physical player are inactive while inside")
 _check(game.strategy.state.time>world_time,"abstract world clock runs while visiting")
 _check(room.plan.width>3 and room.plan.props.size()>3 and room.at_exit(),"generated and furnished room starts at its own exit")
 for subject:Dictionary in room.people:_check(room.person_slots.has(subject.id),"occupant appears once at an interior floor anchor")
 await _screen_shot("house_interior")
 _check(game.view.hud.interact.visible and "Выйти на улицу" in game.view.hud.interact.text and not room.exit_button.visible,"single outdoor-style HUD action owns the indoor exit")
 game.view.hud.interact.pressed.emit()
 await _frames()
 _check(game.mode=="playing" and game.player.position.distance_to(house.approach)<20.0,"exits to the same facade")
 game.enter_building()
 await _frames()
 _check(game.separated!=null and game.separated.plan==first,"the same entrance restores deterministic layout")
 game._close_separate();await _frames()
 var hq:Dictionary=await _room_for("hq")
 _check(not hq.is_empty(),"HQ has a real separate entrance")
 if not hq.is_empty():
  game.enter_building();await _frames()
  var terminal_room:Control=game.separated
  for zone:Dictionary in terminal_room.plan.rooms:
   if zone.kind!="meeting":continue
   var rect:Rect2i=zone.rect
   for y in range(rect.position.y,rect.end.y):
    for x in range(rect.position.x,rect.end.x):
     if not terminal_room._free(Vector2i(x,y)):continue
     terminal_room.avatar=terminal_room._centre(Vector2i(x,y))
     if terminal_room.field_action_text()=="Открыть терминал":break
    if terminal_room.field_action_text()=="Открыть терминал":break
  await _frames()
  _check(game.mode=="building" and game.active_portal.kind=="hq" and game.view.hud.interact.visible and "Открыть терминал" in game.view.hud.interact.text and not terminal_room.service_button.visible,"HQ exposes the terminal only through its nearby shared context action")
  game.view.hud.interact.pressed.emit()
  await _frames()
  if game.civic_administration_required():
   _check(game.mode=="building" and "администрации" in game.separated.status.text,"HQ explains that orders moved to the administration desk")
   game.separated.request_exit(true);await _frames()
  else:
   _check(game.mode=="strategy" and game.view.strategy_view.selected==hq.province,"legacy HQ terminal opens the existing command interface")
   game.resume()
 for kind:String in ["bus","metro"]:
  var origin:Dictionary={}
  for item:Dictionary in game.transit_network.stops:
   if item.mode==kind:origin=item;break
  _check(not origin.is_empty(),kind+" stop found in real generation")
  if origin.is_empty():continue
  await _at(origin.position)
  _check(game.view.hud.transit_button.visible,kind+" button only at stop")
  game.view.hud.transit_button.pressed.emit();await _frames()
  _check(game.mode=="station" and game.transit_stop.id==origin.id and (kind=="bus")==game.separated.is_bus,kind+" platform is correct local scene")
  if game.mode!="station":continue
  await _screen_shot(kind+"_platform")
  var choices:Array=game.transit_choices
  _check(choices.size()>1,kind+" offers destinations")
  game.separated.destination_selected.emit(0)
  await _frames()
  _check(game.mode=="transit" and game.trip.mode==kind and game.trip.from.id==origin.id and game.trip.to.id!=origin.id,kind+" boards service on the chosen route")
  if game.mode!="transit":continue
  await _screen_shot(kind+"_interior")
  var landing:Vector2=game.trip.exit
  if kind=="bus":
   game.separated.elapsed=game.separated.total-.015
   game.separated._process(.05)
  else:
   _check(game.trip.leg_seconds[0]>=34,"metro route is a full timed leg")
   game.separated.elapsed=game.separated.total-.01
   game.separated.set_focused(true);game.separated._process(1.70)
   await _frames()
   _check(game.mode=="station" and game.separated.arriving,"train arrives in a 3D station rather than teleporting outdoors")
   if game.mode=="station":game._transit_surface_exit()
  await create_timer(.3).timeout
  _check(game.mode=="playing" and game.player.position.distance_to(landing)<90 and game.player.position.distance_to(origin.position)>100,kind+" arrived and returns to a different reachable point")
 await _at(game.level.home_site.door)
 _check(game.can_enter_home(),"player's private home remains available")
 game.enter_home();await _frames()
 var before:float=game.strategy.state.time
 var exterior_elapsed:float=game.elapsed
 var home_entry:Vector2=game.player.position
 await create_timer(.65).timeout
 _check(game.mode=="home" and not game.simulating() and game.world.process_mode==Node.PROCESS_MODE_DISABLED and game.elapsed==exterior_elapsed and game.player.position==home_entry,"own house suspends exterior actors and the physical clock")
 _check(game.strategy.state.time>before,"aggregate strategy continues while visiting the own house")
 game._close_home()
 game.queue_free();await process_frame
 print("Interiors and transit integration: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
