extends "res://tests/metro_station_journey.gd"
## Deterministic 30 Hz metro walk. On a rendering host use:
## godot --path . --fixed-fps 30 --write-movie /tmp/journey.avi --script tests/metro_passengers.gd -- --legacy-world --record
## Recording uses the actual first-person camera and real-time frame pacing.
## Headless skips only frame presentation. All input is native viewport input.
const DT:=1./30.
var station
var filming:=false
var positions:={}
var ids:={}
var journal:={}
var crossing_errors:=0
var max_deck_delta:=0.
var max_curve:=0.
var peak_yaw:=0.
var fastest:=0.
var low_light:=2.
var hi_light:=0.
var previous:=Vector3.INF
var motion:=[]
var colours:={}
var counts:={}
var exit_count:=0
var entrance_count:=0
var stretched:=0
var marker:=0

func _look_at(delta:Vector2)->void:
 var target:=atan2(-delta.x,-delta.y)
 var drag:=InputEventScreenDrag.new()
 drag.index=4;drag.position=Vector2(669.,232.)
 drag.relative=Vector2(-clampf(angle_difference(station.yaw,target),-.117,.117)/.004,0.)
 root.push_input(drag,true)

func _step_frame()->void:
 if filming:await process_frame
 else:
  var begin:=Time.get_ticks_usec()
  station._advance(DT)
  motion.append(Time.get_ticks_usec()-begin)
 var art=station.gallery
 var crowd=art.riders
 var car=station.train
 colours[art.tag]=art.fascia.albedo_color.to_html()
 for npc in crowd.people:
  var id:int=npc.id
  var node:Node3D=npc.node
  var pos:Vector3=node.global_position
  if not ids.has(id):
   ids[id]=node.get_instance_id()
   journal[id]=[]
  elif ids[id]!=node.get_instance_id():crossing_errors+=1
  if not npc.state in journal[id]:journal[id].append(npc.state)
  var p:Vector2=npc.p
  if positions.has(id):
   var old:Dictionary=positions[id]
   if old.aboard!=npc.on_train:
    if not station.train_open or station.door_slide<.78 or not station._at_door(p.x) or absf(p.y-27.12)>.14 or old.pos.distance_to(pos)>.2:crossing_errors+=1
    if npc.on_train:entrance_count+=1
    else:exit_count+=1
   if old.moving and station.moving and old.aboard and npc.on_train and old.relative.distance_to(node.position)>.025:stretched+=1
  positions[id]={"aboard":npc.on_train,"pos":pos,"relative":node.position,"moving":station.moving}
  if npc.on_train!=(node.get_parent()==car):crossing_errors+=1
 if station.moving:
  if previous.is_finite():max_deck_delta=maxf(max_deck_delta,previous.distance_to(car.global_position))
  previous=car.global_position
  max_curve=maxf(max_curve,absf(car.position.z-29.32))
  peak_yaw=maxf(peak_yaw,absf(car.rotation.y))
  fastest=maxf(fastest,art.speed)
  if not art.platform.visible:
   low_light=minf(low_light,art.bounce.light_energy)
   hi_light=maxf(hi_light,art.bounce.light_energy)
 else:previous=Vector3.INF

func _head(active:bool)->void:
 var e:=_touch(Vector2(669.,232.),active)
 e.index=4;root.push_input(e,true)

func _turn_to(delta:Vector2,n:=24)->void:
 _head(true)
 for frame in n:
  _look_at(delta)
  await _step_frame()
 _head(false)

func _travel(to:Vector2,face:bool=true)->void:
 var start:=Vector2(95,317)
 root.push_input(_touch(start,true),true)
 if face:_head(true)
 for j in 470:
  var target:Vector2=to-station.pose
  if target.length()<.135:break
  if face:_look_at(target)
  var drag:=InputEventScreenDrag.new()
  drag.index=3;drag.position=start+target.limit_length(minf(target.length()*4.,1.)).rotated(station.yaw)*54.
  root.push_input(drag,true)
  await _step_frame()
 root.push_input(_touch(start,false),true)
 if face:_head(false)
 _check(Vector2(station.pose).distance_to(to)<.17,"native walking to "+str(to)+", actual "+str(station.pose))

func _run()->void:
 root.size=Vector2i(960,540)
 filming=OS.get_cmdline_user_args().has("--record") and DisplayServer.get_name()!="headless"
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
 var train_id:int=station.train.get_instance_id()
 var camera_id:int=station.camera.get_instance_id()
 var art=station.gallery
 print("Station batch: ",art.static_pieces," pieces / ",art.batch_count," batches; ",art.arch.size()," vaults")
 _check(art.static_pieces>350 and art.static_active_design_batches()<=38 and art.static_batch_footprint()<=34 and art.arch.size()==15,"bounded static batches and tunnel kit")
 await _travel(Vector2(.0,.12))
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
 _check(station.train_open and art.riders.walking_in>=2,"passengers walk up from stairs, wait for the real train")
 for f in 144:await _step_frame()
 await _travel(Vector2(0.,25.7))
 await _travel(Vector2(0.,28.72))
 _check(station.boarding,"walks into carriage through the same door as passengers")
 if not station.boarding:quit(1);return
 var next_id=station.next_stop.id
 for leg in 2:
  for f in 720:
   if station.moving:break
   await _step_frame()
  _check(station.moving and station.boarding,"train departed, leg "+str(leg))
  await _turn_to(Vector2(-2.,2.8))
  for f in 4500:
   if station.train_open:break
   if station.leg_seconds-station.travel<6. and station.leg_seconds-station.travel>4.65:
    _head(true);_look_at(Vector2(-.76,-1.));_head(false)
   await _step_frame()
  _check(station.current_stop.id==next_id and station.train.get_instance_id()==train_id and station.camera.get_instance_id()==camera_id,"same camera and carriage to next station")
  next_id=station.next_stop.id
  for f in 172:await _step_frame()
 print("Riders: ",journal)
 print("Boarded ",entrance_count," alighted ",exit_count," peak ",art.riders.high_water," bad crossings ",crossing_errors," carriage errors ",stretched)
 print("Cumulative X ",station.train.position.x," max step ",max_deck_delta," bend ",max_curve," yaw ",peak_yaw," speed ",fastest," bounce light range ",low_light,"…",hi_light)
 print("Station colours: ",colours)
 if not filming and not motion.is_empty():
  motion.sort()
  print("Headless station._advance (us) n=",motion.size()," p50=",motion[motion.size()/2]," p95=",motion[floori(.95*motion.size())]," max=",motion.back())
 var complete:=0
 for stages in journal.values():
  if "enter" in stages and "wait" in stages and "in" in stages and "ride" in stages and "out" in stages and "exit" in stages:complete+=1
 _check(complete>0 and entrance_count>=4 and exit_count>=4,"real passenger lifecycles across stations")
 _check(crossing_errors==0 and stretched==0,"stable ID, unchanged car parenting while moving, open thresholds only")
 _check(art.riders.high_water<=12 and art.riders.people.size()<=12,"small local population")
 _check(absf(station.train.position.x+960.)<.1 and max_deck_delta<1. and max_curve>9. and peak_yaw>.2 and fastest>=12.,"physical 960 m, continuous bend, no midpoint teleport")
 _check(low_light<.25 and hi_light>1.3 and colours.size()>=3,"passing pools of light, station identity")
 var landing:Vector2=station.current_stop.position
 await _travel(Vector2(.0,24.95))
 await _travel(Vector2(.0,16.9))
 await _travel(Vector2(.0,2.7))
 await _travel(Vector2(.0,-6.))
 await _frames()
 await _tap(station.action)
 await _frames()
 _check(game.mode=="playing" and game.player.position.distance_to(landing)<90.,"real street exit")
 game.queue_free();await process_frame
 print("Metro passenger journey: ",checks," checks, ",failures," failures.")
 quit(1 if failures>0 else 0)
