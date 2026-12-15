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

func _board(origin:Dictionary)->bool:
 await _at(origin.position)
 var action:Button=game.view.hud.transit_button
 _check(action.visible and "АВТОБУС" in action.text,"real curb shows the bus action")
 if not action.visible:return false
 action.pressed.emit();await _frames()
 _check(game.mode=="station" and game.separated.is_bus,"origin opens bus timetable, not metro")
 if game.mode!="station":return false
 var index:=-1
 var best:=0.0
 for i in game.transit_choices.size():
  var terminal:Dictionary=game.transit_choices[i]
  var reach:float=Vector2(terminal.position).distance_to(origin.position)
  if reach<=best:continue
  var trip:Dictionary=game.transit_network.itinerary(origin.id,terminal.id)
  if trip.get("distance",0.)<=2400.0:continue
  index=i;best=reach
 _check(index>=0,"timetable offers a real cross-district route")
 if index<0:return false
 _check(game.display.picture.visible and game.player.visible,"timetable remains on the overhead street")
 _check(game.separated.route_buttons[index].custom_minimum_size.y>=60,"service / direction / stop have a comfortably sized touch row")
 game.separated.route_buttons[index].pressed.emit()
 await _frames()
 _check(game.mode=="transit" and game.separated!=null and game.separated.has_method("stop_surface"),"boarding mounts only the surface presentation")
 return game.mode=="transit" and game.separated!=null and game.separated.has_method("stop_surface")

func _run()->void:
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true
 var bus:Dictionary={}
 for row:Dictionary in game.transit_network.stops:
  if row.mode=="bus":
   bus=row
   break
 _check(not bus.is_empty(),"campaign has a bus stop")
 if bus.is_empty() or not await _board(bus):quit(1);return
 var trip:Dictionary=game.trip
 var ride:Control=game.separated
 var depart:Vector2=game.player.position
 var first:Vector2=ride.vehicle.position
 var phys_mode:int=game.world.process_mode
 var expected:Vector2=trip.exit
 _check(game.display.picture.visible and game.world.visible and game.display.viewport.disable_3d and game.display.viewport.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"real top-down world remains visible, no 3D viewport")
 _check(game.camera.get_viewport()==game.display.viewport and game.camera.is_current(),"same 2D world camera is used")
 _check(not game.player.visible and phys_mode==Node.PROCESS_MODE_DISABLED,"player is not a second passenger actor, world physical sim remains paused")
 _check(ride.vehicle.get_parent()==game.world and ride.vehicle.texture!=null,"bus is a visible Sprite2D in the map world")
 var world_bus:Vector2=ride.vehicle.texture.get_size()*ride.vehicle.scale
 _check(world_bus.x>=game.player.body_radius*17.0 and world_bus.x>world_bus.y*3.8,"street bus dimensions use the same actual world scale as the unchanged player")
 _check(ride.phases.size()>1 and ride.total>9.0,"long route has real intermediate stops and no immediate jump")
 ride.elapsed=ride.total*.5
 var limit:=Time.get_ticks_msec()+6000
 var cell:=Vector2i(-1,-1)
 while Time.get_ticks_msec()<limit:
  await process_frame
  cell=Vector2i((ride.vehicle.position/800.0).floor())
  if game.level.loaded.has(cell):break
 _check(ride.vehicle.position.distance_to(first)>800.0 and game.player.position==depart,"bus traverses more than a chunk without moving the disabled player body")
 _check(game.level.loaded.has(cell) and game.level.loaded[cell].visible,"actual chunks stream and render at the bus position")
 _check(game.camera.get_screen_center_position().distance_to(ride.vehicle.position)<155.0,"world camera tracks the bus with road anticipation and no separate render")
 var point:Vector2=ride.vehicle.position
 var road:Vector2=ride.route.get_closest_point(point)
 _check(point.distance_to(road)<47.0,"bus follows the booked road, with an ordinary lane offset")
 if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("/tmp/beaver_surface_bus.png")
 ride.elapsed=ride.total-.015
 await create_timer(.3).timeout
 _check(game.mode=="playing" and game.player.position.distance_to(expected)<100.0,"completion disembarks near selected stop")
 _check(game.player.visible and game.camera.position.is_zero_approx() and game.world.process_mode!=Node.PROCESS_MODE_DISABLED,"player and camera are restored")
 if not await _board(bus):quit(1);return
 ride=game.separated
 depart=game.player.position
 ride.elapsed=ride.total*.6
 await _frames()
 var escape:=InputEventKey.new()
 escape.keycode=KEY_ESCAPE;escape.pressed=true
 Input.parse_input_event(escape)
 await _frames()
 var departure_cell:=Vector2i((depart/800.0).floor())
 _check(game.mode=="playing" and game.player.position.distance_to(depart)<10.0 and game.level.loaded.has(departure_cell),"escape restores the departure, camera and chunks")
 _check(game.player.visible and game.camera.position.is_zero_approx() and game.display.picture.visible,"escape restores the original surface view")
 game.queue_free();await process_frame
 print("Surface bus integration: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
