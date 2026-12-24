extends SceneTree
const Game=preload("res://scripts/game.gd")
const FARE:=8
var failures:=0
var checks:=0
var game
var station
var capture_dir:=""

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL metro map: ",what)

func _frames(n:=3)->void:
 for i in n:await process_frame

func _screen(filename:String)->void:
 if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame
 await RenderingServer.frame_post_draw
 var shot:=root.get_texture().get_image()
 if shot!=null and not shot.is_empty():shot.save_png(capture_dir.path_join(filename+".png"))

func _touch(at:Vector2,pressed:bool,index:=3)->void:
 var event:=InputEventScreenTouch.new()
 event.index=index;event.position=at;event.pressed=pressed
 root.push_input(event,true)

func _tap(control:Button,label:String)->void:
 var shared=game!=null and game.has_method("uses_shared_hud") and game.uses_shared_hud() and is_instance_valid(station) and control==station.action
 if shared:
  var arcade=game.view.hud.arc
  await process_frame
  var key:="context" if game.equipment.combat else "primary"
  var centre:Vector2=arcade.centers[key]
  var at:Vector2=arcade.get_global_transform_with_canvas()*centre
  _check(arcade.is_visible_in_tree() and root.get_visible_rect().has_point(at) and arcade.hit(centre)==key and not station.field_action_text().is_empty(),label+" shared touch target fits")
  _touch(at,true);await process_frame
  _touch(at,false);await process_frame
  return
 var r:=control.get_global_rect()
 var point:=r.get_center()
 _check(control.is_visible_in_tree() and not control.disabled and root.get_visible_rect().grow(.5).encloses(r),label+" touch target fits")
 print("Touch ",label," · ",point," · size ",r.size)
 _touch(point,true)
 await process_frame
 _touch(point,false)
 await process_frame

func _walk(point:Vector2,max_seconds:=21.0)->bool:
 # Emit a real left-side screen gesture before updating the game. The
 # headless runner clocks normal simulation at .035-s steps, never moves
 # the player by assignment after reaching the actual city entrance.
 var bounds:Rect2=station.get_global_rect()
 var start:=bounds.position+bounds.size*Vector2(.16,.47)
 _touch(start,true)
 var n:=0
 while station.pose.distance_to(point)>.15 and n*.035<max_seconds:
  var target:=point-Vector2(station.pose)
  var local:=target.limit_length(minf(target.length()*3.2,1.0)).rotated(station.yaw)
  var drag:=InputEventScreenDrag.new()
  drag.index=3;drag.position=start+local*54.
  root.push_input(drag,true)
  station._advance(.035)
  n+=1
 _touch(start,false)
 return station.pose.distance_to(point)<=.16

func _wait(when:Callable,seconds:=100.0)->bool:
 var tick:=.075
 for i in ceili(seconds/tick):
  if when.call():return true
  station._advance(tick)
 return bool(when.call())

func _open_doors()->bool:
 return _wait(func():return station.train_open and station.door_slide>.86)

func _in_motion()->bool:
 return _wait(func():return station.moving,23.)

func _map_bounds(label:String)->void:
 var plan:Control=station.metro_map
 var inner:Rect2=plan.panel_rect
 var expected:Rect2=root.get_visible_rect()
 _check(expected.grow(.5).encloses(plan.get_global_rect()),label+" overlay fits inside viewport")
 _check(inner.encloses(plan.dismiss_button.get_rect()),label+" close button belongs inside the diagram")
 _check(plan.dismiss_button.size.y>=48.,label+" close button comfortable target")
 var geom:Dictionary=plan.diagram_layout()
 var all_points:=true
 for row:Dictionary in geom.points:
  for pos:Vector2 in row.values():all_points=all_points and plan.diagram_bounds().grow(1.).has_point(pos)
 _check(all_points and geom.cross and geom.points[0][geom.hub]==geom.points[1][geom.hub],
  label+" schematic plots a single interchange at the intersection")
 print("Layout ",label,": ",plan.get_global_rect()," panel ",inner," close ",plan.dismiss_button.get_global_rect())

func _run()->void:
 Input.emulate_mouse_from_touch=true
 var args:=OS.get_cmdline_user_args()
 for arg:String in args:
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 if not capture_dir.is_empty():DirAccess.make_dir_recursive_absolute(capture_dir)
 root.size=Vector2i(1200 if "wide" in args else 960,540)
 game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume()
 game.sound.muted=false
 var lines:Array=game.transit_network.lines.filter(func(a):return a.mode=="metro")
 var stops:Array=game.transit_network.stops.filter(func(a):return a.mode=="metro")
 _check(lines.size()==2 and stops.size()==9,"published seed has two lines and nine stations")
 if lines.size()!=2:quit(1);return
 var first:Dictionary=lines[0]
 var second:Dictionary=lines[1]
 var transfer_id:=""
 for id:String in first.stop_ids:
  if id in second.stop_ids:transfer_id=id;break
 _check(not transfer_id.is_empty() and game.transit_network.stop(transfer_id).name=="Плотина","shared interchange discovered in the real network")
 if transfer_id.is_empty():quit(1);return
 var origin:Dictionary=game.transit_network.stop(first.stop_ids.front())
 game.player.position=origin.position
 game.level.stream_at(origin.position,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.external_action_age=0.0
 game.money=25
 await _frames()
 await _tap(game.view.hud.transit_button,"entrance")
 await _frames()
 station=game.separated
 if not is_instance_valid(station) or game.mode!="station":_check(false,"real entrance starts 3D metro");quit(1);return
 _check(station.metro_map.route_lines.size()==2 and station.metro_map.stop_by_id.size()==9,"map uses real stations one time per id")
 _check(station.metro_map.connections[transfer_id].size()==2,"map connects the shared interchange")
 _check(station.metro_map.mounted_boards.size()==3,"same generated plan mounted on both platforms and in the car")
 _check(not station.map_button.visible,"map cannot obstruct fare purchase initially")
 _check(_walk(Vector2(0,0.)) and _walk(Vector2(-3.55,-1.23)),"walked from street to cashier")
 await _tap(station.action,"ticket")
 _check(game.money==25-FARE and station.ticket,"exactly one fare charged")
 _check(_walk(Vector2(0,.1)) and _walk(Vector2(0,18.3)),"one fare, physical turnstile and escalator")
 await _frames()
 _check(station.gate_used and station.map_button.visible and not station.action.visible,"map visible on platform outside fare action")
 await _tap(station.map_button,"open map on platform")
 _check(station.metro_map.visible and game.money==17 and game.mode=="station","opening map causes no fare or exit")
 _map_bounds("platform")
 _check(station.metro_map.live.station==origin.id and station.metro_map.live.transfer==transfer_id,"map shows where you are and closest change in your direction")
 var before_wait:float=station.wait_left
 var board_pose:Vector2=station.pose
 for i in 16:station._advance(.05)
 _check(station.wait_left<before_wait and station.pose.distance_to(board_pose)<.01,"map doesn't pause timetable or move the player")
 var geom:Dictionary=station.metro_map.diagram_layout()
 var irrelevant:Vector2=station.metro_map.get_global_transform_with_canvas()*geom.points[0][transfer_id]
 _touch(irrelevant,true)
 await process_frame
 _touch(irrelevant,false)
 await process_frame
 _check(station.metro_map.visible and station.current_stop.id==origin.id and game.money==17,"map surface taps cannot pick a destination")
 await _screen("platform-map-%d"%root.size.x)
 await _tap(station.metro_map.dismiss_button,"fold map on platform")
 _check(not station.metro_map.visible and station.map_button.visible,"can reopen map after closing")
 _check(_open_doors() and station.line.id==first.id,"first line actually arrives with open physical doors")
 _check(_walk(Vector2(0,28.30)) and station.boarding,"board the physical first car")
 var car=station.train
 var camera=station.camera
 _check(_in_motion(),"first line departs after dwell and door closure")
 _check(_walk(Vector2(4.4,28.30),5.) and station.moving and station.boarding and station.train==car and station.camera==camera,
  "walk along the moving car in the tunnel without replacing the train or camera")
 _check(absf(station.camera.position.x-station.train.position.x)>2.0 and absf(station.camera.position.x-station.train.position.x)<8.0,
  "camera remains inside that carriage in world space")
 await _frames()
 await _tap(station.map_button,"open map in moving car")
 var progress:float=station.travel
 for i in 42:station._advance(.075)
 _check(station.moving and station.travel>progress and station.metro_map.live.moving,"read the line diagram while actually rolling")
 _check(station.announcer.last_clip=="next_"+str(station.next_stop.get("pa_key","")),"next-station announcement still plays with the map open")
 _map_bounds("moving carriage")
 await _screen("car-map-%d"%root.size.x)
 await _tap(station.metro_map.dismiss_button,"fold map on first line")
 _check(not station.metro_map.visible and station.boarding,"closing map leaves rider in place")
 for leg in range(first.stop_ids.size()):
  _check(_open_doors(),"arrives physically at first line stop")
  if str(station.current_stop.id)==transfer_id:break
  _check(_in_motion(),"remaining in car skips the intervening stop")
 _check(station.current_stop.id==transfer_id and station.line.id==first.id and station.boarding,"arrives at generated interchange in the first car")
 if station.current_stop.id!=transfer_id:quit(1);return
 _check(station.announcer.last_clip=="arrival_"+str(station.current_stop.get("pa_key","")),"arrival announcement survives the itinerary")
 var first_service:int=station.departure_number
 _check(_walk(Vector2(5.,28.30),4.) and _walk(Vector2(5.,24.4),5.),"walk through the same physical carriage door onto the platform")
 _check(not station.boarding and station.ticket and game.player.position.distance_to(origin.position)<90.,"no street transition or second fare at the transfer")
 _check(absf(station.camera.position.x-(station.gallery.platform.position.x+station.pose.x))<.4
  and absf(station.gallery.platform.position.x)>100.,"world-space camera leaves the car at the actual recycled platform")
 var mouth:int=station.announcer.sequence
 _check(_wait(func():return station.door_notice.visible,15.),"visible door warning starts before leaves move")
 _check(station.train_open and station.door_notice.text.contains("закроются") and station.dwell_left>0.,
  "platform sees a countdown before doors close")
 _check(_wait(func():return station.announcer.last_clip=="close",3.0) and station.announcer.sequence>=mouth,
  "visible warning accompanies the existing close announcement")
 await _frames()
 await _tap(station.map_button,"map during transfer")
 _check(station.metro_map.live.transfer==transfer_id and station.metro_map.live.upcoming_line==second.id
  and station.metro_map.live.follow.contains(str(second.name)),"shows the distinct next line and direction without selecting it")
 await _screen("transfer-map-%d"%root.size.x)
 _check(_wait(func():return station.leaving>0.,8.),"first train departs while the player stays on platform")
 _check(_wait(func():return station.departure_number!=first_service and not station.train_open,16.),
  "old service leaves its bay before the next arrives")
 _check(not station.boarding and not station._can_move(Vector2(5.,27.45)),"no entering an absent train")
 _check(station.metro_map.live.line==second.id and station.metro_map.live.now.contains("Ожидание"),
  "countdown switches to the actual upcoming service")
 await _tap(station.metro_map.dismiss_button,"fold map at interchange")
 _check(_open_doors() and station.line.id==second.id,"wait for and board a different scheduled line")
 _check(_walk(Vector2(5.,28.30)) and station.boarding and game.money==17,"physical transfer with the same ticket")
 _check(_in_motion(),"second-line train moves out of interchange")
 _check(_walk(Vector2(0.0,28.80),6.) and station.moving,"can also walk along the carriage on the second line")
 _check(_open_doors() and station.current_stop.id!=transfer_id and station.line.id==second.id,"arrives at a real stop on second line")
 var landing:Vector2=station.current_stop.position
 _check(_walk(Vector2(0,24.7)) and _walk(Vector2(0,15.2)) and _walk(Vector2(0,-6.0),24.),
  "walk out of car, through station and up to the street exit")
 await _frames()
 await _tap(station.action,"actual street exit")
 await _frames()
 _check(game.mode=="playing" and game.player.position.distance_to(landing)<90. and game.money==17,
  "exit is the second line's station with one total fare")
 game.queue_free()
 await process_frame
 print("Metro map and physical transfer %dx%d: %d checks, %d failures."%[root.size.x,root.size.y,checks,failures])
 quit(1 if failures>0 else 0)
