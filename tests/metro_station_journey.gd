extends SceneTree
const Game=preload("res://scripts/game.gd")
var failures:=0
var checks:=0
var game
var screen_dir:=""
var rendered:=false

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL metro journey: ",what)

func _frames()->void:
 await physics_frame;await physics_frame
 await process_frame;await process_frame

func _screen(name:String)->void:
 if not rendered:return
 await process_frame
 await RenderingServer.frame_post_draw
 var shot:=root.get_texture().get_image()
 if shot!=null and not shot.is_empty():shot.save_png(screen_dir+"/"+name+".png")

func _touch(at:Vector2,pressed:bool)->InputEventScreenTouch:
 var event:=InputEventScreenTouch.new()
 event.index=3;event.position=at;event.pressed=pressed
 return event

func _walk(screen,point:Vector2,limit:=30.0)->bool:
 # Exercise the live drag-stick movement input and capsule bounds, not a pose teleport.
 var start:=Vector2(80,280)
 screen._gui_input(_touch(start,true))
 var n:=0
 while screen.pose.distance_to(point)>.14 and float(n)*.025<limit and not screen.boarding:
  var target:=point-Vector2(screen.pose)
  var local:=target.limit_length(minf(target.length()*3.2,1.0)).rotated(screen.yaw)
  var drag:=InputEventScreenDrag.new()
  drag.index=3;drag.position=start+local*54.0
  screen._gui_input(drag)
  screen._advance(.025)
  n+=1
 screen._gui_input(_touch(start,false))
 return screen.pose.distance_to(point)<=.16 or screen.boarding

func _run()->void:
 rendered=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture")
 screen_dir="/tmp/beaver-metro-proof"
 if rendered:DirAccess.make_dir_recursive_absolute(screen_dir)
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume()
 game.sound.muted=true
 var stops:Array=game.transit_network.stops.filter(func(a):return a.mode=="metro")
 _check(stops.size()==9,"nine sparse stops in seed 42")
 if stops.is_empty():quit(1);return
 var origin:Dictionary=stops[0]
 game.player.position=origin.position
 game.level.stream_at(origin.position,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.external_action_age=0.0
 await _frames()
 await _screen("01-entrance")
 game.view.hud.transit_button.pressed.emit()
 await _frames()
 _check(game.mode=="station" and game.separated!=null and not game.separated.is_bus,"3D entry on the stop action")
 if game.separated==null:quit(1);return
 var station=game.separated
 _check(station.camera.current and station.pose.y<0 and not game.display.picture.visible,"concourse is rendered in its own first-person viewport")
 await _screen("02-concourse")
 _check(_walk(station,Vector2(0,1.2)),"can walk up to gates")
 _check(not _walk(station,Vector2(0,3.8),2.5),"a ticketless passenger cannot cross")
 _check(_walk(station,Vector2(0,.1)) and _walk(station,Vector2(-3.55,-1.23)),"walk from gate to actual cashier")
 _check(station.chooser.visible and station.action.disabled,"empty wallet blocks the purchase")
 if rendered:
  station.yaw=.0;station._advance(.01)
  await _screen("03-cashier")
 game.money=25;station._advance(0)
 station.action.pressed.emit()
 _check(station.ticket and game.money==17 and station.destination==0,"one deducted fare and selected destination")
 station.action.pressed.emit()
 _check(game.money==17,"single purchase, no double charge")
 station._advance(0.0)
 _check(_walk(station,Vector2(0,1.2)) and _walk(station,Vector2(0,4.7)),"paying lets player pass turnstile")
 station.yaw=PI;station._advance(0.0)
 await _screen("04-escalator")
 _check(_walk(station,Vector2(0,18.3)),"walks continuously down real moving escalator")
 _check(station.gate_used and station.pose.y>16 and station.wait_left>5.0 and not station.train_open,"train must be waited for on the platform")
 station.yaw=PI;station._advance(0)
 await _screen("05-platform")
 _check(not station._can_move(Vector2(0,27.50)),"falling on the tracks or boarding empty space is blocked")
 if rendered:station.set_focused(true)
 station._advance(5.5)
 _check(not station.train_open,"a few seconds are not enough for a train")
 for i in range(600):
  if station.train_open:break
  station._advance(.025)
 _check(station.train_open and station.reached_train,"train pulls into station and opens its real side doors")
 await _screen("06-train")
 _check(not station._can_move(Vector2(2.5,26.8)),"cannot clip through the carriage side")
 _check(_walk(station,Vector2(0,28.30)),"walk through physical opening and board")
 await _frames()
 _check(game.mode=="transit" and game.trip.mode=="metro","boarding, not selection, starts the ride")
 if game.mode!="transit":quit(1);return
 var ride=game.separated
 var landing:Vector2=game.trip.exit
 _check(ride.total>=34.0 and ride.elapsed<2.0,"first leg is a full movement segment")
 await _screen("07-riding")
 ride.elapsed=ride.total-.01
 ride.set_focused(true);ride._process(1.70)
 await create_timer(.14).timeout
 await _frames()
 _check(game.mode=="station" and game.separated.arriving and game.separated.pose.y>28,"real arrival puts passenger inside open car at destination")
 if game.mode!="station":quit(1);return
 _check(game.player.position.distance_to(landing)>100,"does not materialize on the street before walking out")
 station=game.separated
 station.yaw=0.;station._advance(0)
 await _screen("08-arrival")
 _check(_walk(station,Vector2(0,24.7)) and _walk(station,Vector2(0,15.2)) and _walk(station,Vector2(0,2.7)),"walks out of train and rides escalator up")
 _check(_walk(station,Vector2(0,-6.0)),"walks back through gates to street exit")
 station.action.pressed.emit()
 await _frames()
 _check(game.mode=="playing" and game.player.position.distance_to(landing)<90 and game.display.picture.visible,"emerges at safe world exit rather than originating station")
 _check(game.money==17,"no second ticket or charge to exit")
 game.queue_free();await process_frame
 print("Metro station journey: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
