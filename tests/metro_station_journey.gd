extends SceneTree
const Proof=preload("res://tests/family_capture.gd")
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

func _tap(button:Button)->void:
 var point:=button.get_global_rect().get_center()
 _check(button.is_visible_in_tree() and not button.disabled and root.get_visible_rect().has_point(point),"available touch target: "+button.text)
 print("Tap ",button.text," at ",point)
 root.push_input(_touch(point,true),true)
 await process_frame
 root.push_input(_touch(point,false),true)
 await process_frame

func _walk(screen,point:Vector2,limit:=30.0)->bool:
 # Exercise the live drag-stick movement input and capsule bounds, not a pose teleport.
 var start:=Vector2(80,280)
 root.push_input(_touch(start,true),true)
 var n:=0
 while screen.pose.distance_to(point)>.14 and float(n)*.025<limit :
  var target:=point-Vector2(screen.pose)
  var local:=target.limit_length(minf(target.length()*3.2,1.0)).rotated(screen.yaw)
  var drag:=InputEventScreenDrag.new()
  drag.index=3;drag.position=start+local*54.0
  root.push_input(drag,true)
  screen._advance(.025)
  n+=1
 root.push_input(_touch(start,false),true)
 return screen.pose.distance_to(point)<=.16

func _run()->void:
 rendered=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture")
 screen_dir=Proof.directory("/tmp/beaver-metro-proof")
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
 await _tap(game.view.hud.transit_button)
 await _frames()
 _check(game.mode=="station" and game.separated!=null and not game.separated.is_bus,"3D entry on the stop action")
 if game.separated==null:quit(1);return
 var station=game.separated
 _check(station.camera.current and station.pose.y<0 and not game.display.picture.visible,"concourse is rendered in its own first-person viewport")
 await _screen("02-concourse")
 _check(_walk(station,Vector2(0,1.2)),"can walk up to gates")
 _check(not _walk(station,Vector2(0,3.8),2.5),"a ticketless passenger cannot cross")
 _check(_walk(station,Vector2(0,.1)) and _walk(station,Vector2(-3.55,-1.23)),"walk from gate to actual cashier")
 _check(station.action.visible and station.action.disabled,"empty wallet blocks the purchase")
 if rendered:
  station.yaw=.0;station._advance(.01)
  await _screen("03-cashier")
 game.money=25;station._advance(0)
 await _frames()
 await _tap(station.action)
 if not station.ticket:printerr("FAIL: tap did not buy ticket");quit(1);return
 _check(station.ticket and game.money==17 and station.find_children("*","OptionButton").is_empty(),"one deducted fare and no destination selector")
 _check(not station.action.visible and game.money==17,"ticket already bought: action hidden, no double charge")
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
 for i in range(2000):
  if station.train_open and station.door_slide>.85:break
  station._advance(.025)
 _check(station.train_open and station.reached_train,"train pulls into station and opens its real side doors")
 await _screen("06-train")
 _check(not station._can_move(Vector2(2.5,26.8)),"cannot clip through the carriage side")
 _check(_walk(station,Vector2(0,28.30)),"walk through physical opening and board")
 await _frames()
 _check(game.mode=="station" and station.boarding,"same station viewport when boarding")
 var car=station.train
 var camera=station.camera
 for i in 700:
  if station.moving:break
  station._advance(.05)
 _check(station.leg_seconds>=34. and station.moving,"full length trip")
 station._advance(5.)
 _check(absf(car.position.x)>2. and absf(camera.position.x-car.position.x)<.2 and not station._can_move(Vector2(0,27.)),"moving car carries player, locked doors")
 station.cancel()
 _check(game.separated==station,"no escape teleport")
 await _screen("07-riding")
 var first=station.next_stop.id
 for i in 4000:
  if station.train_open:break
  station._advance(.05)
 _check(station.boarding and station.current_stop.id==first and station.train==car and station.camera==camera,"no car swap on arrival")
 for i in 400:
  if station.moving:break
  station._advance(.05)
 _check(station.moving and station.boarding,"skipping the stop is automatic")
 for i in 4000:
  if station.train_open and station.door_slide>.9:break
  station._advance(.05)
 var landing:Vector2=station.current_stop.position
 _check(station.boarding and station.train==car and station.current_stop.id!=first and game.separated==station,"same car through two stops")
 _check(game.player.position.distance_to(landing)>100,"does not materialize on the street before walking out")
 station.yaw=0.;station._advance(0)
 await _screen("08-arrival")
 _check(_walk(station,Vector2(0,24.7)) and _walk(station,Vector2(0,15.2)) and _walk(station,Vector2(0,2.7)),"walks out of train and rides escalator up")
 _check(_walk(station,Vector2(0,-6.0)),"walks back through gates to street exit")
 await _tap(station.action)
 await _frames()
 _check(game.mode=="playing" and game.player.position.distance_to(landing)<90 and game.display.picture.visible,"emerges at safe world exit rather than originating station")
 _check(game.money==17,"no second ticket or charge to exit")
 game.queue_free();await process_frame
 print("Metro station journey: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
