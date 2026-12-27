extends SceneTree
# Requires exact V7 world + port_hub and maritime preview modules.
const Game=preload("res://scripts/game.gd")
const Tap=preload("res://tests/field_hud_tap.gd")
const Coast=preload("res://scripts/world/north_coast.gd")
var total:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,what:String)->void:
 total+=1
 if not ok:failed+=1;printerr("FAIL harbor handoff: ",what)
func frames(n:int)->void:
 for i in n:await process_frame
func _test()->void:
 root.size=Vector2i(1280,720)
 root.content_scale_size=root.size
 root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 if not FileAccess.file_exists("res://assets/world30/world.bmw") or not ResourceLoader.exists("res://scripts/jobs/port_hub/lab.gd") or not ResourceLoader.exists("res://scripts/jobs/maritime/lab.gd"):
  print("NORTH HARBOR HANDOFF BLOCKED: exact world or hub/vessel assets absent");quit(2);return
 var g=Game.new();root.add_child(g)
 var start:=Time.get_ticks_msec()
 while (not is_instance_valid(g.player) or g.mode=="loading") and Time.get_ticks_msec()-start<120000:await process_frame
 if not is_instance_valid(g.player):check(false,"actual Game startup");quit(1);return
 g.resume();g.set_immortal(true);g.sound.muted=true
 var door:Vector2=Coast.port(Coast.TERMINAL_ID).door
 # The validated road-map fixture starts immediately outside the terminal,
 # not in a second fake menu or the 3D space.
 g.player.position=door+Vector2(0,20.);g.level.stream_at(g.player.position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await frames(4)
 check(g.nearby_north_harbor() and g.view.hud.interact.visible and g.view.hud.interact.text.contains("ВОКЗАЛ"),"actual map context action")
 await Tap.tap(g.view.hud.interact);await frames(4)
 if not is_instance_valid(g.separated):check(false,"hub mounted");quit(1);return
 var hub=g.separated
 check(g.mode=="station" and not g.world.visible and hub.campaign_owner==g,"real port entered, 2D world frozen")
 check(hub.economy.route_id=="zone-3-3" and hub.city_bridge!=null,"real metropolis cargo authority")
 # Real touchscreen gesture through the existing port controller.
 var e:=InputEventScreenTouch.new()
 e.index=11;e.pressed=true;e.position=Vector2(90,420);hub._gesture(e)
 var drag:=InputEventScreenDrag.new()
 drag.index=11;drag.position=e.position+Vector2(0,-51);drag.relative=Vector2(0,-51);hub._gesture(drag)
 var origin:Vector3=hub.body.position
 var deadline:=Time.get_ticks_msec()+12000
 while hub.body.position.z> -20.6 and Time.get_ticks_msec()<deadline:await physics_frame
 e=InputEventScreenTouch.new();e.index=11;e.position=Vector2(90,369);e.pressed=false;hub._gesture(e)
 await frames(3)
 check(origin.z> -11. and hub.body.position.z< -20.1 and hub.contextual.get("key")=="sail","physically walk terminal to pier and see real embark action")
 await Tap.tap(hub.action)
 await frames(4)
 if not is_instance_valid(hub.voyage):check(false,"actual vessel mounted from pier");quit(1);return
 var boat=hub.voyage
 check(boat.ready_play and hub.paused_nav and boat.voyage.port_id==Coast.TERMINAL_ID,"real boat voyage state")
 # Boat movement mirrors its tested deck walk, avoiding any teleport to helm.
 for i in 200:boat.walk_local(Vector2(0,-1),1./60.)
 boat._render();boat.yaw=0.;boat.pitch=-.80;boat._render()
 for i in 19:boat.walk_local(Vector2(.42,.42),.01667);boat._render()
 var control:Vector3=Vector3(.28,1.66,-3.20)-boat.camera.position
 boat.yaw=atan2(-control.x,-control.z);boat.pitch=atan2(control.y,Vector2(control.x,control.z).length());boat._render();boat._ui()
 check(boat._focus()=="helm","physical wheelhouse and reachable helm")
 if boat._focus()=="helm":
  await Tap.tap(boat.action);await frames(2)
  check(boat.helm and not boat.voyage.docked,"steering action departs")
  # Immediate legitimate mooring while still within berth radius. Long
  # distance navigation, cargo and winch are independently tested by vessel.
  await Tap.tap(boat.action);await frames(3)
  check(boat.voyage.docked and hub.economy.last_return==hub.economy.voyage_id,"mooring delivers the real voyage return once")
 await Tap.tap(boat.port_btn);await frames(4)
 check(not is_instance_valid(hub.voyage) and not hub.paused_nav,"physical port resumed")
 var ledger=hub.economy
 var old_hub_id:int=hub.get_instance_id()
 var returned_id:int=ledger.last_return
 var saved_fuel:float=ledger.fuel
 var saved_hull:float=ledger.hull
 hub.back();await frames(4)
 check(g.mode=="playing" and g.world.visible and g.player.position.distance_to(door)<24. and not is_instance_valid(g.separated),"return to same mapped door, no fake campaign")
 # Enter the same actual map door again. Campaign binding must retain the
 # completed vessel return and all stock even though the 3D node was freed.
 await frames(4)
 check(g.nearby_north_harbor() and g.view.hud.interact.visible,"harbor can be reopened after return")
 await Tap.tap(g.view.hud.interact);await frames(4)
 if not is_instance_valid(g.separated):check(false,"real port reentry");quit(1);return
 var reopened=g.separated
 check(reopened.get_instance_id()!=old_hub_id and reopened.economy==ledger and reopened.economy.last_return==returned_id and is_equal_approx(reopened.economy.fuel,saved_fuel) and is_equal_approx(reopened.economy.hull,saved_hull),"campaign port reentry preserves completed voyage ledger and hull/fuel")
 reopened.back();await frames(4)
 check(g.mode=="playing" and g.player.position.distance_to(door)<24.,"second normal return at same mapped entrance")
 print("NORTH HARBOR HANDOFF ",total-failed,"/",total)
 quit(int(failed>0))
