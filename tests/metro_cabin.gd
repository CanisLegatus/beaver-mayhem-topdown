extends "res://tests/metro_passengers.gd"
## On a rendering host:
## godot --path . --fixed-fps 30 --script tests/metro_cabin.gd -- --legacy-world --capture
## Add --write-movie /tmp/coach.avi before --script for the complete voyage.
var signal_states:={}
var signal_failures:=0
var rail_errors:=0
var inside_frames:=0
var window_progress:=0.

func _step_frame()->void:
 await super._step_frame()
 var coach=station.gallery.cabin
 signal_states[coach.signal_mode]=true
 if coach.signal_mode==2 and (not station.train_open or station.door_slide<.78):signal_failures+=1
 if station.pose.y>=27.5:
  inside_frames+=1
  if not station.gallery.cabin_clear(station.pose):rail_errors+=1
  var local:Vector3=station.train.to_local(station.camera.global_position)
  if Vector2(local.x,local.z+29.32).distance_to(station.pose)>.01:rail_errors+=1

func _walk_into(v:Vector2)->void:
 var start:=Vector2(95,317)
 root.push_input(_touch(start,true),true)
 var event:=InputEventScreenDrag.new()
 event.index=3;event.position=start+v.rotated(station.yaw)*54.
 root.push_input(event,true)
 for j in 17:await _step_frame()
 root.push_input(_touch(start,false),true)

func _run()->void:
 root.size=Vector2i(960,540)
 rendered=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture")
 filming=rendered or OS.get_cmdline_user_args().has("--paced") or (DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--record"))
 screen_dir=Proof.directory("/tmp/beaver-metro-proof")
 if rendered:DirAccess.make_dir_recursive_absolute(screen_dir)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume()
 game.sound.muted=not filming;game.money=25
 var stops:Array=game.transit_network.stops.filter(func(a):return a.mode=="metro")
 var origin:Dictionary=stops[0]
 game.player.position=origin.position
 game.level.stream_at(origin.position,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.external_action_age=0.
 await _frames()
 await _tap(game.view.hud.transit_button)
 await _frames()
 station=game.separated
 if not is_instance_valid(station):printerr("FAIL: no station");quit(1);return
 var art=station.gallery
 var equip=art.cabin
 print("Coach: ",equip.fittings," components, ",equip.sections," extra groups. Glass: ",equip.glass_count)
 _check(equip.sections<=7 and equip.glass_count==19 and equip.passage_count==3,"all panes and doors on bounded instancing")
 _check(station.train.get_child_count()<48 and art.static_active_design_batches()<=38 and art.static_batch_footprint()<=34,"no unbatched car detail")
 await _travel(Vector2(0.,.12))
 await _travel(Vector2(-3.55,-1.23))
 await _turn_to(Vector2(0.,-1.))
 await _frames()
 await _tap(station.action)
 _check(station.ticket and game.money==17,"single ticket at real kiosk")
 if not station.ticket:quit(1);return
 await _travel(Vector2(0.,1.24))
 await _travel(Vector2(0.,4.79))
 await _travel(Vector2(0.,18.7))
 await _travel(Vector2(-2.2,22.26))
 await _turn_to(Vector2(1.7,5.))
 for i in 2000:
  if station.train_open and station.door_slide>.94:break
  await _step_frame()
 _check(station.train_open and equip.signal_mode==2,"green when passable")
 for x in station.MARKS:
  for offset in [-.63,0.,.63]:
   var clear:=true
   for j in 48:
    if not station._can_move(Vector2(x+offset,26.10+j*.062)):clear=false
   _check(clear,"usable threshold: "+str(x+offset))
 for j in 108:await _step_frame()
 await _travel(Vector2(0.,25.7))
 await _travel(Vector2(0.,28.72))
 _check(station.boarding,"same car as passengers")
 if not station.boarding:quit(1);return
 await _travel(Vector2(.0,29.52))
 await _turn_to(Vector2(0.,-1.),30)
 await _screen("21-coach-door")
 for f in 720:
  if station.moving:break
  await _step_frame()
 _check(signal_states.has_all([0,1,2,3]) and signal_failures==0,"opening, safe, closing, locked")
 await _screen("22-glass-door")
 await _travel(Vector2(6.88,29.31))
 await _turn_to(Vector2(-1.,0.),30)
 await _screen("23-coach-aisle")
 await _travel(Vector2(5.,29.32))
 await _walk_into(Vector2.DOWN)
 _check(station.pose.y>30.28 and station.pose.y<=30.465,"forward input hits seat, not through it")
 await _travel(Vector2(5.,29.32))
 await _travel(Vector2(2.5,29.32))
 await _walk_into(Vector2.UP)
 _check(station.pose.y<28.48 and station.pose.y>=28.29,"forward input hits opposite bench")
 await _travel(Vector2(2.5,29.32))
 await _travel(Vector2(2.,30.44))
 await _turn_to(Vector2(-.18,1.),30)
 for f in 1200:
  if station.travel>station.leg_seconds*.34:break
  await _step_frame()
 _check(station.moving and not art.platform.visible and art.speed>12.,"tunnel through the side light")
 var before:float=station.train.position.x
 await _screen("24-coach-tunnel")
 for j in 21:await _step_frame()
 await _screen("25-coach-tunnel-next")
 window_progress=absf(before-station.train.position.x)
 _check(window_progress>7.,"real flow past fixed passenger")
 await _travel(Vector2(2.,29.34))
 await _travel(Vector2(-6.82,29.34))
 await _turn_to(Vector2(1.,.04),30)
 await _screen("26-coach-aisle-return")
 await _travel(Vector2(-5.,29.32))
 await _turn_to(Vector2(0.,-1.))
 for f in 3600:
  if station.train_open and station.door_slide>.94:break
  await _step_frame()
 _check(station.train_open and station.current_stop.id!=origin.id,"arrived somewhere else")
 await _travel(Vector2(-5.,24.78))
 _check(not station.boarding and station.arriving,"alternate door free for egress")
 _check(inside_frames>900 and rail_errors==0,"actual camera stayed in walkable clearance")
 print("Signal states ",signal_states,". Travel behind window in 0.7s: ",window_progress,"m. Walking checks: ",inside_frames," errors: ",rail_errors)
 print("Metro cabin: ",checks," checks, ",failures," failures. Rendered: ",rendered)
 game.queue_free();await process_frame
 quit(1 if failures>0 else 0)
