extends "res://tests/district_pilot_walk.gd"
## Opt-in exact-route benchmark, not an estimate from transit graph lengths.
## godot --headless --fixed-fps 60 --path . --script tests/transport_route_benchmark.gd -- --district-world-next --seed=42 --mode=metro --phase=24
## Modes: walk, bus, metro. --route=pilot or --route=long (four physical metro legs).
## Long endpoints/line can be replaced with --metro-from, --metro-to, --metro-line;
## set --expect-generation when comparing another generator version.
## Phase is an unmeasured departure delay at the
## same paid-free starting point; all route time runs on normal engine frames.
class SimClock extends Node:
 var seconds:=0.0
 var frames:=0
 func _process(dt:float)->void:
  seconds+=dt;frames+=1

const DirectLink=preload("res://scripts/transit/metro_direct_link.gd")
const ORIGIN:="metro:zone-4-2"
const METRO_EXIT:="metro:zone-4-1"
const HOSPITAL:="civic-hospital-zone-4-1"
const LONG_FROM:="metro:zone-3-0"
const LONG_TO:="metro:zone-3-6"
const LONG_LINE:="metro:В4"
const HOLD_LIMIT:=180.0
const MAX_BUS_STEP:=22.0 # over four times normal cruise displacement at 60 Hz
var game_clock:=SimClock.new()
var begin:=0.0
var segment_start:=0.0
var bucket:=""
var totals:={"walk":0.,"wait":0.,"ride":0.,"dwell":0.,"interaction":0.}
var parts:Array[Dictionary]=[]
var service_ids:Array[String]=[]
var itinerary_ids:Array[String]=[]
var origin:Vector2
var finish:Vector2
var route_case:="pilot"
var long_line:=LONG_LINE
var world_info:={}
var from_metro:Dictionary={}
var to_metro:Dictionary={}
var origin_join:Vector2
var finish_join:Vector2
var phase_delay:=0.
var start_cash:=0
var schedule_start:={}
var body_progress:=0.
var direct_walks:=0
var direct_walk_max_camera_step:=0.
var street_distance:=0.0
var bus_board_steps:Array[float]=[]
var bus_door_gaps:Array[float]=[]
var bus_ride_distance:=0.0
var bus_rider_step:=0.0
var bus_spike_count:=0
var bus_spikes:Array[Dictionary]=[]
var actual_bus_legs:Array[Dictionary]=[]
var actual_metro_legs:Array[Dictionary]=[]
var berth_probe_count:=0
var berth_probe_center_hits:=0
var berth_probe_body_hits:=0
var berth_probe_unstreamed:=0
var berth_probe_hits:={}
var berth_frames:={}
var berth_records:Array[Dictionary]=[]
var berth_recorded:={}
var berth_origin:Dictionary={}
var berth_destination:Dictionary={}

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL transport benchmark: ",what)

func _arg(prefix:String,fallback:String)->String:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with(prefix):return arg.trim_prefix(prefix)
 return fallback

func _stage(next:String)->void:
 if bucket==next:return
 if not bucket.is_empty():
  var how_long:=game_clock.seconds-segment_start
  totals[bucket]+=how_long
  if how_long>.001:parts.append({"kind":bucket,"seconds":snappedf(how_long,.001)})
 segment_start=game_clock.seconds
 bucket=next

func _for_time(when:Callable,limit:float)->bool:
 var expires:=game_clock.seconds+limit
 while not when.call() and game_clock.seconds<expires:await process_frame
 return bool(when.call())

func _real_metro_walk(point:Vector2,limit:=26.0)->bool:
 _stage("walk")
 var bounds:Rect2=station.get_global_rect()
 var start:=bounds.position+bounds.size*Vector2(.16,.47)
 var expires:=game_clock.seconds+limit
 _touch(start,true)
 while station.pose.distance_to(point)>.15 and game_clock.seconds<expires:
  var delta:=point-Vector2(station.pose)
  var local:=delta.limit_length(minf(delta.length()*3.2,1.0)).rotated(station.yaw)
  var drag:=InputEventScreenDrag.new()
  drag.index=3;drag.position=start+local*54.
  root.push_input(drag,true)
  await process_frame
 _touch(start,false)
 var arrived:bool=station.pose.distance_to(point)<=.18
 _check(arrived,"physical metro walk to "+str(point))
 return arrived

func _real_platform(want:int)->bool:
 var current:=Deck.side_at(station.pose)
 var a:=Deck.LANDING if current==0 else Deck.MIRROR-Deck.LANDING
 var b:=Deck.LANDING if want==0 else Deck.MIRROR-Deck.LANDING
 if want!=current:
  for point in [Vector2(6.65,a),land(a),land(b),Vector2(6.65,b)]:
   if not await _real_metro_walk(point):return false
 return await _real_metro_walk(Deck.surface(Vector2(0.,24.52),want))

func _direct_walk(up:bool)->bool:
 var start_z:=DirectLink.BOTTOM+.35 if up else DirectLink.TOP-.38
 var end_z:=DirectLink.TOP-.40 if up else DirectLink.BOTTOM+.35
 if not await _real_metro_walk(Vector2(DirectLink.X,start_z)):return false
 var probe:={"last":station.camera.position,"live":false,"hit":false,"max_step":0.0}
 var watch:=func():
  var at:Vector3=station.camera.position
  probe.max_step=maxf(probe.max_step,at.distance_to(probe.last));probe.last=at
  if station.in_direct_link:probe.live=true
  if station.in_direct_link and (station.boarding or station._warning()):probe.hit=true
 process_frame.connect(watch)
 var moved:=await _real_metro_walk(Vector2(DirectLink.X,end_z))
 process_frame.disconnect(watch)
 direct_walk_max_camera_step=maxf(direct_walk_max_camera_step,probe.max_step)
 _check(moved and probe.live and not station.in_direct_link and not probe.hit and probe.max_step<.16,
  "walk through the visible direct shaft, without snapping or interfering with train doors")
 if moved:direct_walks+=1
 return moved

func _street(path:PackedVector2Array,label:String)->bool:
 _stage("walk")
 var pre:=traced
 var result:=await _walk_street(path,label)
 street_distance+=traced-pre
 return result

func _last_walk(path:PackedVector2Array)->bool:
 return await _street(path,"disembarkment sidewalk → "+("hospital threshold" if route_case=="pilot" else "end station entrance"))

func _walk_mode(pilot:Dictionary)->bool:
 if route_case=="long":
  var road:=_street_route(origin,finish,origin_join,finish_join)
  # Useful for the future larger-map case too; no hidden repositioning on
  # long roads. Each slice shares its previous actual ending point.
  var i:=0
  while i<road.size()-1:
   var j:=mini(i+22,road.size()-1)
   if not await _street(road.slice(i,j+1),"long walk across linked districts %d–%d"%[i,j]):return false
   i=j
  return true
 var corridor:PackedVector2Array=pilot.intercity_road.duplicate()
 var hospital_walk:PackedVector2Array=pilot.hospital_walk
 for point:Vector2 in hospital_walk:
  if not corridor[-1].is_equal_approx(point):corridor.append(point)
 return await _street(corridor,"intercity road and hospital path")

func _metro_mode(pilot:Dictionary)->bool:
 _stage("interaction")
 var entrance:Dictionary=g.nearby_transit()
 if entrance.get("id","")!=from_metro.id:
  _check(false,"metro entrance matches exact origin");return false
 await FieldTap.tap(g.view.hud.transit_button)
 if g.mode!="station" or not is_instance_valid(g.separated):return false
 station=g.separated
 var side:=-1
 for route:Dictionary in g.transit_network.lines:
  if route.mode!="metro" or route_case=="long" and route.id!=long_line:continue
  var a:int=route.stop_ids.find(from_metro.id)
  var b:int=route.stop_ids.find(to_metro.id)
  if a<0 or b<0 or a==b or (route_case=="pilot" and absi(a-b)!=1):continue
  route_under_test=route.id;side=int(b<a)
  var direction:=signi(b-a)
  for i in range(a,b+direction,direction):itinerary_ids.append(route.stop_ids[i])
  break
 if side<0:_check(false,"physical metro itinerary missing");return false
 _check(itinerary_ids.size()==2 if route_case=="pilot" or long_line.ends_with(":express") else itinerary_ids.size() in [4,5,6],"select only the requested local/express service")
 if route_case=="long" and long_line==LONG_LINE and station.services_plan.enabled:
  return await _faction_metro_mode(side)
 var saved_camera:int=station.camera.get_instance_id()
 var saved_consist:int=station.train.get_instance_id()
 var is_express:=long_line.ends_with(":express")
 if is_express:
  var diagram:Dictionary=station.metro_map.diagram_layout()
  var marks:Dictionary=diagram.get("express_points",{}).get(long_line,{})
  _check(marks.size()==2 and marks.has(from_metro.id) and marks.has(to_metro.id),"on-station map marks exactly the operating termini")
  _check(station._express_notice().contains(to_metro.name) and not station.ticket,"direction and class visible before the fare")
 if not await _real_metro_walk(Vector2(0.,0.)) or not await _real_metro_walk(Vector2(-3.55,-1.23)):return false
 _stage("interaction")
 await FieldTap.tap(station.action)
 _check(station.ticket and g.money==start_cash-8,"one native metro fare")
 if not station.ticket:return false
 var use_direct:bool=is_express and side==1 and station.has_direct_link and "--old-platform-bridge" not in OS.get_cmdline_user_args()
 var approach:=[Vector2(0.,.1),Vector2(0.,3.45)] if use_direct else [Vector2(0.,.1),Vector2(0.,18.3)]
 for point in approach:
  if not await _real_metro_walk(point):return false
 if use_direct:
  _check(station.status.text.contains("Путь 2 налево"),"choose correct direction before the descent")
  if not await _direct_walk(false):return false
  if not await _real_metro_walk(Vector2(0.,DirectLink.BOTTOM+.35)):return false
 if not await _real_platform(side):return false
 _stage("wait")
 var pose_at_wait:Vector2=station.pose
 var suitable:=func():return station.train_open and station.door_slide>.91 and station.track_side==side and station.line.id==route_under_test and station.next_stop.id==itinerary_ids[1] and station.dwell_left>=3.
 if not await _for_time(suitable,HOLD_LIMIT):_check(false,"timed metro service never arrived");return false
 _check(station.pose.distance_to(pose_at_wait)<.003,"waiting did not move the player")
 if is_express:
  _check(station._track_offer(side).contains("Экспресс") and station.gallery.destination[0].text.contains("ЭКСПРЕСС"),"correct live service displayed on platform and vehicle")
 service_ids.append(str(station.line.id)+"/"+str(station.departure_number))
 if not await _real_metro_walk(Deck.surface(Vector2(0.,28.72),side)) or not station.boarding:return false
 for id:String in itinerary_ids.slice(1):
  var here:String=station.current_stop.id
  var planned:Dictionary=g.transit_network.itinerary(here,id,route_under_test)
  if is_express:
   var card:Dictionary=planned.get("service_cards",[{}])[0]
   _check(not card.is_empty() and station.service_card==card,"same authored card for HUD, tunnel and scheduled ride")
  var doors_since:=game_clock.seconds
  var expiry:=doors_since+32.
  var extended_for_npc:=0.
  var extended_for_player:=0.
  _stage("dwell")
  while not station.moving and game_clock.seconds<expiry:
   var previous_time:=game_clock.seconds
   var blocked_after_time:bool=station.train_open and station.dwell_left<=.001
   var needs_npcs:bool=blocked_after_time and station.gallery.riders.doorway_busy(station.track_side)
   var needs_player:bool=blocked_after_time and Deck.gap(station.pose,station.track_side)
   await process_frame
   if needs_npcs:extended_for_npc+=game_clock.seconds-previous_time
   if needs_player:extended_for_player+=game_clock.seconds-previous_time
  if not station.moving:_check(false,"metro doors closed and did not leave");return false
  var pull_away:=game_clock.seconds
  _stage("ride")
  var travelled_from:float=station.train.position.x
  var last_train:Vector3=station.train.position
  var last_camera:Vector3=station.camera.position
  var max_train_step:=0.
  var max_camera_step:=0.
  while (station.current_stop.id!=id or station.moving) and game_clock.seconds-pull_away<150.:
   await process_frame
   max_train_step=maxf(max_train_step,last_train.distance_to(station.train.position))
   max_camera_step=maxf(max_camera_step,last_camera.distance_to(station.camera.position))
   last_train=station.train.position;last_camera=station.camera.position
  if station.current_stop.id!=id or station.moving:_check(false,"destination not reached aboard");return false
  var progress:float=absf(station.train.position.x-travelled_from)
  body_progress+=progress
  if is_express:
   var card:Dictionary=planned.service_cards[0]
   _check(absf(progress-float(card.scene_metres))<.5 and absf(game_clock.seconds-pull_away-float(card.seconds))<.06,"entered real tunnel for full authored distance and time")
   _check(max_train_step<.62 and max_camera_step<.7,"no position snap anywhere in the express journey at 60 Hz")
  _check(progress>250. and station.boarding and station.camera.get_instance_id()==saved_camera and station.train.get_instance_id()==saved_consist,"same car and camera actually traveled to "+id)
  actual_metro_legs.append({"from":here,"to":id,"world_length":snappedf(planned.get("distance",0.),.1),
   "visual_longitudinal_m":snappedf(progress,.1),"plan_seconds":snappedf(planned.get("seconds",0.),.001),
   "train_max_frame_m":snappedf(max_train_step,.001),"camera_max_frame_m":snappedf(max_camera_step,.001),
   "moving_seconds":snappedf(game_clock.seconds-pull_away,.001),"preceding_stop_seconds":snappedf(pull_away-doors_since,.001),
   "extra_hold_npcs":snappedf(extended_for_npc,.001),"extra_hold_player":snappedf(extended_for_player,.001)})
 _stage("dwell")
 if not await _for_time(func():return station.train_open and station.door_slide>.91,12.):return false
 if not await _real_metro_walk(Deck.surface(Vector2(0.,24.47),side)) or station.boarding:return false
 if use_direct and station.has_direct_link:
  _check(station.status.text.contains("прямой траволатор"),"visible direct street exit from reverse platform")
  if not await _direct_walk(true):return false
  for v in [Vector2(0.,3.45),Vector2(0.,2.7),Vector2(0.,-6.)]:
   if not await _real_metro_walk(v):return false
 else:
  if not await _real_platform(0):return false
  for v in [Vector2(0.,16.95),Vector2(0.,2.7),Vector2(0.,-6.)]:
   if not await _real_metro_walk(v):return false
 _stage("interaction")
 await FieldTap.tap(station.action)
 var actual_street:Vector2=to_metro.get("street_entrance",to_metro.position)
 _check(g.mode=="playing" and g.player.position.distance_to(actual_street)<20.,"same physical street approach after exiting metro")
 if g.mode!="playing":return false
 _check(g.money==start_cash-8,"ordinary ticket remains the only fare across the whole trip")
 if route_case=="long":return g.player.position.distance_to(finish)<19.
 return await _last_walk(pilot.hospital_walk)

func _faction_metro_mode(side:int)->bool:
 # No service/timer manipulation: ordinary taps/stick, both directions remain
 # live, and every reboarding must use the actual outward service on that rail.
 _check(station.services_plan.hall_id()==route_under_test,"enter the selected V4 hall at its terminus")
 if station.services_plan.hall_id()!=route_under_test:return false
 if not await _real_metro_walk(Vector2(0.,0.)) or not await _real_metro_walk(Vector2(-3.55,-1.23)):return false
 _stage("interaction")
 await FieldTap.tap(station.action)
 _check(station.ticket and g.money==start_cash-8,"one native metro fare")
 if not station.ticket:return false
 if not await _real_metro_walk(Vector2(0.,.1)) or not await _real_metro_walk(Vector2(0.,21.1)):return false
 if not await _real_platform(side):return false
 var last_run:=""
 var run_camera:int=station.camera.get_instance_id()
 for id:String in itinerary_ids.slice(1):
  var here:String=station.current_stop.id
  var required_owner:String=station.services_plan.owners[here]
  var zone_change:bool=station.services_plan.owners[id]!=required_owner
  if not station.boarding:
   _stage("wait")
   var pose_at_wait:Vector2=station.pose
   var suitable:=func():return station.train_open and station.door_slide>.91 and station.track_side==side and station.line.id==route_under_test and station.next_stop.id==id and station.dwell_left>=1.55 and station.operator_id==required_owner and not station.rail_clocks[side].current.get("alight_only",false)
   if not await _for_time(suitable,HOLD_LIMIT):
    _check(false,"timed metro service never arrived");return false
   _check(station.pose.distance_to(pose_at_wait)<.003,"waiting did not move player")
   _check(not station.run_id.is_empty() and station.run_id!=last_run,"operator change requires new outward train")
   last_run=station.run_id;service_ids.append(last_run)
   if not await _real_metro_walk(Deck.surface(Vector2(0.,28.72),side)) or not station.boarding:return false
  else:
   _check(station.run_id==last_run,"same run across a domestic stop")
  _check(station.operator_id==required_owner and station.next_stop.id==id and station.line.id==route_under_test and station.direction==(1 if side==0 else -1),"operator, line, direction and next stop")
  var saved_consist_now:int=station.train.get_instance_id()
  var planned:Dictionary=station.service_card.duplicate()
  var doors_since:=game_clock.seconds
  _stage("dwell")
  if not await _for_time(func():return station.moving,65.):_check(false,"no departure");return false
  var pull_away:=game_clock.seconds
  _stage("ride")
  var travel_plan:float=station.leg_seconds
  var distance_plan:float=station.leg_span
  var last_train:Vector3=station.train.global_position
  var last_camera:Vector3=station.camera.global_position
  var first:Vector3=last_train
  var max_train_step:=0.
  var max_camera_step_on_leg:=0.
  var lock:=true
  while station.moving and game_clock.seconds-pull_away<travel_plan+3.:
   await process_frame
   max_train_step=maxf(max_train_step,last_train.distance_to(station.train.global_position))
   max_camera_step_on_leg=maxf(max_camera_step_on_leg,last_camera.distance_to(station.camera.global_position))
   last_train=station.train.global_position;last_camera=station.camera.global_position
   lock=lock and (not station.moving or not station.train_open and station.door_slide<.001)
  if station.current_stop.id!=id or station.moving:_check(false,"destination not reached aboard");return false
  var progress:float=absf(station.train.global_position.x-first.x)
  body_progress+=progress
  _check(absf(progress-distance_plan)<.51 and absf(game_clock.seconds-pull_away-travel_plan)<.06,"travel expected duration and physical distance")
  _check(station.boarding and station.track_side==side and lock and station.run_id==last_run and station.operator_id==required_owner and station.camera.get_instance_id()==run_camera and station.train.get_instance_id()==saved_consist_now,"same camera/train, closed doors, correct side")
  _check((station.terminal_reason=="frontier")==zone_change,"turnback only at real ownership change")
  _check(max_train_step<.65 and max_camera_step_on_leg<.65,"continuous train and camera even at arrival")
  if zone_change:
   _check(station.direction==(-1 if side==0 else 1),"the old train turns back at the foreign station")

  actual_metro_legs.append({"from":here,"to":id,"name":station.current_stop.name,"world_length":snappedf(planned.get("world_units",0.),.1),"operator":required_owner,"boundary":zone_change,"run":last_run,"track":side,
   "visual_longitudinal_m":snappedf(progress,.1),"plan_seconds":snappedf(travel_plan,.001),
   "train_max_frame_m":snappedf(max_train_step,.001),"camera_max_frame_m":snappedf(max_camera_step_on_leg,.001),
   "moving_seconds":snappedf(game_clock.seconds-pull_away,.001),"preceding_stop_seconds":snappedf(pull_away-doors_since,.001)})
  if zone_change or id==to_metro.id:
   _stage("dwell")
   if not await _for_time(func():return station.train_open and station.door_slide>.91,12.):return false
   if not await _real_metro_walk(Deck.surface(Vector2(0.,24.47),side)) or station.boarding:return false
   _check(station.services_plan.hall_id()==route_under_test and Deck.side_at(station.pose)==side,
    "leave onto the same platform before any change of operator")
 if not await _real_platform(0):return false
 for v in [Vector2(0.,16.95),Vector2(0.,2.7),Vector2(0.,-6.)]:
  if not await _real_metro_walk(v):return false
 _stage("interaction")
 await FieldTap.tap(station.action)
 var actual_street:Vector2=to_metro.get("street_entrance",to_metro.position)
 _check(g.mode=="playing" and g.player.position.distance_to(actual_street)<20.,"same physical street approach after exiting metro")
 if g.mode!="playing":return false
 _check(g.money==start_cash-8,"ordinary ticket remains the only fare across the whole trip")
 return g.player.position.distance_to(finish)<19.

func _bus_legs(a:String,b:String,network)->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 for row:Dictionary in network.lines:
  if row.mode!="bus":continue
  var x:int=row.stop_ids.find(a)
  var y:int=row.stop_ids.find(b)
  if x<0 or y<0 or x==y:continue
  var dir:=signi(y-x)
  var adjacent:String=row.stop_ids[x+dir]
  result.append({"from":a,"to":b,"line":row.id,"next":adjacent,"stops":absi(y-x)})
 return result

func _bus_plan()->Dictionary:
 # Choose by access distance from the requested endpoints; examine real
 # services, not one arbitrary line indexed in the generation. Prefer fewer
 # transfers when walk costs tie. A same-stop 'trip' cannot win by design.
 var net=g.transit_network
 var stops:Array=net.stops.filter(func(v):return v.mode=="bus" and g.surface_bus.by_stop.has(v.id))
 var starts:Array=stops.duplicate()
 var ends:Array=stops.duplicate()
 starts.sort_custom(func(a,b):return a.position.distance_squared_to(origin)<b.position.distance_squared_to(origin))
 ends.sort_custom(func(a,b):return a.position.distance_squared_to(finish)<b.position.distance_squared_to(finish))
 if not starts.is_empty():
  print("NEAREST REAL STOPS ",starts[0].id," @ ",roundi(origin.distance_to(starts[0].position)),"u from origin, ",ends[0].id," @ ",roundi(finish.distance_to(ends[0].position)),"u from destination")
 var choice:Dictionary={}
 var best:=INF
 for a in starts.slice(0,5):
  for b in ends.slice(0,5):
   if a.id==b.id:continue
   var legs:=_bus_legs(a.id,b.id,net)
   var route:Array=[]
   if not legs.is_empty():
    route=[legs.front()]
   else:
    var min_legs:=99999
    for change in stops:
     if change.id in [a.id,b.id]:continue
     var l:=_bus_legs(a.id,change.id,net)
     var r:=_bus_legs(change.id,b.id,net)
     if not l.is_empty() and not r.is_empty() and l[0].stops+r[0].stops<min_legs:
      route=[l[0],r[0]]
      min_legs=l[0].stops+r[0].stops
   if route.is_empty():continue
   var w:float=origin.distance_to(a.position)+finish.distance_to(b.position)
   # No timetable assumptions enter candidate selection; a change has a
   # 0.5-u tie-breaker. Wait/ride are measured only in the actual game.
   var ranking:=w+.5*(route.size()-1)
   if ranking<best:
    best=ranking
    choice={"from":a,"to":b,"legs":route}
 return choice

func _route_length(route:PackedVector2Array)->float:
 var total:=0.
 for i in range(1,route.size()):total+=route[i-1].distance_to(route[i])
 return total

func _street_route(a:Vector2,b:Vector2,join_a:Vector2,join_b:Vector2)->PackedVector2Array:
 if a.distance_to(b)<=1600. and g.level.planner.clear_body(g.level,a,b):
  print("Access walk: clear direct path ",roundi(a.distance_to(b)),"u")
  return PackedVector2Array([a,b])
 var roads:AStar2D=g.level.model.country.graph
 var first:=roads.get_closest_point(join_a)
 var last:=roads.get_closest_point(join_b)
 var result:=PackedVector2Array([a])
 if result[-1].distance_to(join_a)>18.:result.append(join_a)
 for pt:Vector2 in roads.get_point_path(first,last):
  if result[-1].distance_to(pt)>18.:result.append(pt)
 if result[-1].distance_to(join_b)>18.:result.append(join_b)
 result.append(b)
 if a.distance_to(b)<=1600.:
  var nearby:PackedVector2Array=g.level.planner.path(g.level,a,b,true)
  if not nearby.is_empty() and nearby[-1].distance_to(b)<30.:
   nearby.insert(0,a)
   nearby.append(b)
   if _route_length(nearby)+20.<_route_length(result):
    print("Access walk: local collision-grid path ",roundi(_route_length(nearby)),"u, roads ",roundi(_route_length(result)),"u")
    return nearby
 print("Access walk: connected road path ",roundi(_route_length(result)),"u")
 return result

func _right_bus(run:Dictionary,leg:Dictionary)->bool:
 return not run.is_empty() and String(run.id).get_slice("/",0)==leg.line and run.phase.stop.id==leg.from and run.phase.next.id==leg.next and run.open and is_instance_valid(run.node)

func _short_walk(near:Vector2,seconds:=2.8)->void:
 _stage("walk")
 var hud=g.view.hud
 var anchor:Vector2=hud.get_global_transform()*hud.stick_home(false)
 var expires:=game_clock.seconds+seconds
 var last:Vector2=g.player.position
 _stick(anchor,true)
 while game_clock.seconds<expires and g.player.position.distance_to(near)>10. and g.mode=="playing":
  var p:Vector2=g.player.position
  _drag(anchor+p.direction_to(near)*54.)
  await physics_frame
  street_distance+=last.distance_to(g.player.position)
  last=g.player.position
 _stick(anchor,false)
 await physics_frame

func _bus_sample(run:Dictionary,vehicle:Sprite2D)->Dictionary:
 # Debug the production position against its actual road centre; do not
 # generate a new path or change the bus's appearance/clock to make it pass.
 var phase:Dictionary=run.phase
 var curve:Curve2D=phase.curve
 var f:=clampf((run.phase_clock-g.surface_bus.DWELL)/float(phase.seconds),0.,1.)
 var distance:float=float(phase.length)*g.separated._distance_ratio(f)
 var span_left:=float(phase.length)-distance
 var center:=curve.sample_baked(distance)
 var tangent:=curve.sample_baked(maxf(0.,distance-50.)).direction_to(curve.sample_baked(minf(phase.length,distance+50.)))
 var berth:Vector2=phase.next_heading
 var stress:=rad_to_deg(angle_difference(berth.angle(),tangent.angle()))
 return {"id":str(run.id),"from":str(phase.stop.id),"to":str(phase.next.id),"phase_seconds":snappedf(run.phase_clock,.001),
  "bench_seconds":snappedf(game_clock.seconds-begin,.001),"simulation_clock":snappedf(game_clock.seconds,.001),
  "road":center,"vehicle":vehicle.position,"yaw":vehicle.rotation,"leg_length":phase.length,"leg_seconds":phase.seconds,
  "node_id":vehicle.get_instance_id(),"along":distance,"span_left":span_left,"raw_yaw":tangent.angle(),"berth_yaw":berth.angle(),"shortest_berth_angle_deg":stress}

func _probe_berth(snap:Dictionary,run:Dictionary)->void:
 var region: String="leave" if snap.along<=164. else ("arrive" if snap.span_left<=164. else "")
 if region.is_empty():return
 var key:="%s>%s/%s"%[snap.from,snap.to,region]
 var i:int=berth_frames.get(key,0)
 berth_frames[key]=i+1
 if run.open and not berth_recorded.has(snap.from):
  berth_recorded[snap.from]=true
  berth_records.append({"stop":snap.from,"p":str(snap.vehicle),"door":str(run.door),"heading":snappedf(snap.yaw,.0001),"id":snap.node_id})
 if i%4!=0:return
 var center:Vector2=snap.vehicle
 var direction:=Vector2.from_angle(snap.yaw)
 var transverse:=direction.orthogonal()
 var body:=false
 var ready:=true
 for x:float in [-106.,0.,106.]:
  for y:float in [-24.,0.,24.]:
   var at:=center+direction*x+transverse*y
   if not g.level.loaded.has(Vector2i((at/800.).floor())):
    ready=false;continue
   body=body or g.level.blocked(at,5.)
 if not ready:
  berth_probe_unstreamed+=1;return
 berth_probe_count+=1
 var hit:bool=g.level.blocked(center,22.)
 if hit:berth_probe_center_hits+=1
 if body:
  berth_probe_body_hits+=1
  if not berth_probe_hits.has(key):
   berth_probe_hits[key]={"p":str(center),"yaw":snappedf(snap.yaw,.001),"tick":snappedf(snap.phase_seconds,.001)}

func _bus_leg(leg:Dictionary)->bool:
 _stage("wait")
 var service=g.surface_bus
 var wait_end:=game_clock.seconds+HOLD_LIMIT
 var run:Dictionary={}
 while game_clock.seconds<wait_end and run.is_empty():
  var first:Dictionary=service.at_stop()
  if _right_bus(first,leg) and g.view.hud.transit_button.visible and not g.view.hud.transit_button.disabled and first.phase_clock<service.DWELL-.83:
   run=first
   break
  for expected in service.doors:
   if not _right_bus(expected,leg) or expected.phase_clock>service.DWELL-2.5:continue
   var place:Vector2=service.landing(expected)
   if place.is_finite() and g.player.position.distance_to(place)>11. and g.player.position.distance_to(place)<340.:
    await _short_walk(place)
    _stage("wait")
    break
  await process_frame
 if run.is_empty():
  _check(false,"no accessible open door for "+str(leg)+"; at "+str(g.player.position))
  return false
 var physical:Sprite2D=run.node
 var prev:Vector2=physical.position
 var delta:float=g.player.position.distance_to(prev)
 bus_board_steps.append(snappedf(delta,.1))
 bus_door_gaps.append(snappedf(g.player.position.distance_to(run.door),.1))
 _check(physical.is_visible_in_tree() and physical.texture!=null and g.player.position.distance_to(run.door)<=service.BOARD_RADIUS,"real boarding door and visible road vehicle")
 _stage("interaction")
 await FieldTap.tap(g.view.hud.transit_button)
 if g.mode!="transit" or not is_instance_valid(g.separated):
  _check(false,"native touch did not board");return false
 var ride=g.separated
 _check(is_same(run,ride.run) and ride.vehicle==physical and g.trip.get("service","")==run.id,"actual same bus and vehicle")
 service_ids.append(run.id)
 var last:=_bus_sample(run,physical)
 var leg_marker:=""
 var road_watch:=game_clock.seconds+300.0
 while g.mode=="transit" and game_clock.seconds<road_watch:
  var here:Vector2=physical.position
  var distance:=here.distance_to(prev)
  var sample:=_bus_sample(run,physical)
  _probe_berth(sample,run)
  var visit_id:="%s>%s"%[sample.from,sample.to]
  if leg_marker!=visit_id and sample.phase_seconds>=service.DWELL:
   leg_marker=visit_id
   actual_bus_legs.append({"from":sample.from,"to":sample.to,"length":snappedf(sample.leg_length,.1),"seconds":snappedf(sample.leg_seconds,.001)})
  if distance>MAX_BUS_STEP:
   bus_spike_count+=1
   if bus_spikes.size()<16:
    var issue:={"id":sample.id,"physical_node_id":sample.node_id,"previous_node_id":last.node_id,
     "left_to_berth_u":snappedf(sample.span_left,.1),
     "raw_tangent_change_deg":snappedf(rad_to_deg(angle_difference(last.raw_yaw,sample.raw_yaw)),.1),
     "berth_angle_deg_old":snappedf(last.shortest_berth_angle_deg,.1),"berth_angle_deg_new":snappedf(sample.shortest_berth_angle_deg,.1),
     "from":sample.from,"to":sample.to,"phase_seconds":sample.phase_seconds,"bench_seconds":sample.bench_seconds,
     "frame_seconds":snappedf(float(sample.simulation_clock)-float(last.simulation_clock),.001),
     "map_delta":snappedf(distance,.01),"center_delta":snappedf(Vector2(sample.road).distance_to(last.road),.01),
     "yaw_delta_degrees":snappedf(rad_to_deg(angle_difference(float(last.yaw),float(sample.yaw))),.1),
     "before":str(last.vehicle),"after":str(sample.vehicle),"road_before":str(last.road),"road_after":str(sample.road)}
    bus_spikes.append(issue)
    print("BUS MOTION SPIKE ",JSON.stringify(issue))
  last=sample
  bus_rider_step=maxf(bus_rider_step,distance)
  bus_ride_distance+=distance
  prev=here
  _stage("ride" if run.phase_clock>=service.DWELL else "dwell")
  if run.phase.stop.id==leg.to and run.open and ride.exit_button.visible:
   var actual_door:Vector2=run.door
   var curb:Vector2=service.landing(run)
   _stage("interaction")
   await FieldTap.tap(ride.exit_button)
   _check(curbsafe(curb,actual_door,physical,run),"physical bus exit at current curb, no wrong stop")
   return g.mode=="playing"
  if not is_same(ride.vehicle,physical):_check(false,"bus replaced during ride");return false
  await process_frame
 _check(false,"bus ride timed out without target stop")
 return false

func curbsafe(curb:Vector2,physical_door:Vector2,bus:Sprite2D,run:Dictionary)->bool:
 return g.mode=="playing" and curb.is_finite() and g.player.position.distance_to(curb)<2.0 and g.player.position.distance_to(physical_door)<=106. and not g.level.blocked(g.player.position,19.) and bus==run.node

func _bus_mode(choice:Dictionary)->bool:
 var a:Dictionary=choice.from
 var first:=_street_route(origin,a.position,origin_join,a.road_position)
 print("Bus plan: ",choice.legs," origin access route points ",first.size())
 if not await _street(first,"shared origin → accessible bus shelter"):return false
 itinerary_ids.append(a.id)
 for leg:Dictionary in choice.legs:
  if not await _bus_leg(leg):return false
  itinerary_ids.append(leg.to)
 _check(bus_rider_step<=MAX_BUS_STEP and bus_ride_distance>400.,"continuous bus movement, measured sprite displacement per frame; peak %.2fu"%bus_rider_step)
 var at:Vector2=g.player.position
 var tail:=_street_route(at,finish,choice.to.road_position,finish_join)
 return await _last_walk(tail)

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 var mode:=_arg("--mode=","walk")
 route_case=_arg("--route=","pilot")
 phase_delay=clampf(float(_arg("--phase=","0")),0.,120.)
 g=Game.new();game=g;root.add_child(g);root.add_child(game_clock)
 await process_frame
 var wanted_generation:=int(_arg("--expect-generation=","9"))
 var wanted_seed:=int(_arg("--seed=","42"))
 _check(g.level.model.generation==wanted_generation and g.world_seed==wanted_seed,"the requested campaign generator and seed, via real startup")
 _check(absf(g.get_process_delta_time()-1./60.)<.001,"run with --fixed-fps 60")
 world_info={"seed":g.world_seed,"generation":g.level.model.generation,"chunks_per_side":g.level.model.chunk_count,"provinces_per_side":g.level.model.province_count}
 var pilot:Dictionary=g.level.model.get("district_pilot")
 if failures>0 or (route_case=="pilot" and pilot.is_empty()) or mode not in ["walk","bus","metro"] or route_case not in ["pilot","long"]:quit(1);return
 long_line=_arg("--metro-line=",LONG_LINE)
 from_metro=g.transit_network.stop(ORIGIN if route_case=="pilot" else _arg("--metro-from=",LONG_FROM))
 to_metro=g.transit_network.stop(METRO_EXIT if route_case=="pilot" else _arg("--metro-to=",LONG_TO))
 if from_metro.is_empty() or to_metro.is_empty():_check(false,"benchmark station endpoints are present");quit(1);return
 origin=from_metro.get("street_entrance",from_metro.position)
 origin_join=from_metro.road_position
 if route_case=="pilot":
  var start:Dictionary=pilot.origin_station
  var end:Dictionary=pilot.hospital
  finish=end.approach
  finish_join=end.road_join
  _check(origin==start.approach and ORIGIN=="metro:"+str(start.zone) and HOSPITAL=="civic-hospital-"+str(end.zone),"same exact pilot station and hospital physical endpoints")
 else:
  finish=to_metro.get("street_entrance",to_metro.position)
  finish_join=to_metro.road_position
  var length:=0
  for line:Dictionary in g.transit_network.lines:
   if line.mode=="metro" and line.id==long_line and from_metro.id in line.stop_ids and to_metro.id in line.stop_ids:length=absi(line.stop_ids.find(from_metro.id)-line.stop_ids.find(to_metro.id))
  _check(length==1 if long_line.ends_with(":express") else length in [3,4,5],"actual published terminal corridor for all modes")
 if failures>0:quit(1);return
 # Only placement in the test: before the measured run. Thereafter player
 # position is controlled by real touch and the production vehicle/exit code.
 g.player.position=origin
 g.level.stream_at(origin,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.
 g.sound.muted=true;g.set_immortal(true);g.money=25
 start_cash=g.money
 await physics_frame;await physics_frame
 var phase_finish:=game_clock.seconds+phase_delay
 while game_clock.seconds+.0001<phase_finish:await process_frame
 _check(g.player.position.distance_to(origin)<2.,"same origin after any unmeasured phase shift")
 schedule_start={"world":snappedf(float(g.strategy.state.time),.001),"bus":snappedf(g.surface_bus.clock,.001)}
 var choice:Dictionary=_bus_plan() if mode=="bus" else {}
 if mode=="bus" and choice.is_empty():
  print("TRANSPORT ",JSON.stringify({"case":route_case,"mode":mode,"phase":phase_delay,"world":world_info,"origin_id":from_metro.id,"status":"no_connected_bus_between_nearby_served_stops","origin":str(origin),"destination_id":HOSPITAL if route_case=="pilot" else to_metro.id,"destination":str(finish),"coverage_search":"5 closest served stops each end; 0 or 1 change"}))
  g.queue_free();await process_frame;quit(0 if failures==0 else 1);return
 begin=game_clock.seconds;segment_start=begin
 var success:=false
 if mode=="walk":success=await _walk_mode(pilot)
 elif mode=="metro":success=await _metro_mode(pilot)
 else:success=await _bus_mode(choice)
 _stage("")
 var endpoint:Dictionary={}
 if g.mode=="playing":
  endpoint=g.nearby_building() if route_case=="pilot" else g.transit_network.near_entry(g.player.position,85.,"metro")
 var close:bool=g.player.position.distance_to(finish)<19.
 var expected_id:String=HOSPITAL if route_case=="pilot" else to_metro.id
 _check(success and close and endpoint.get("id","")==expected_id,"real agreed physical destination, not arrival popup")
 var split:Dictionary={}
 for kind in totals:split[kind]=snappedf(totals[kind],.001)
 print("TRANSPORT ",JSON.stringify({"case":route_case,"mode":mode,"phase":phase_delay,"world":world_info,"origin_id":from_metro.id,"status":("arrived" if failures==0 else "arrived_with_regressions") if success and close and endpoint.get("id","")==expected_id else "failed_before_goal","simulation_seconds":snappedf(game_clock.seconds-begin,.001),"parts":split,"timeline":parts,"origin":str(origin),"destination_id":HOSPITAL if route_case=="pilot" else to_metro.id,"destination":str(finish),"remaining_to_threshold":snappedf(g.player.position.distance_to(finish),.001),"clock_before":schedule_start,"street_distance":snappedf(street_distance,.1),"metro_distance":snappedf(body_progress,.1),"direct_shaft_walks":direct_walks,"direct_shaft_max_camera_step":snappedf(direct_walk_max_camera_step,.001),"bus_distance":snappedf(bus_ride_distance,.1),"bus_max_frame_step":snappedf(bus_rider_step,.1),"bus_spike_count":bus_spike_count,"bus_motion_spikes":bus_spikes,"road_legs":actual_bus_legs,"berth_stops":berth_records,
  "berth_collision_samples":{"samples":berth_probe_count,"centers_blocked":berth_probe_center_hits,"body_blocked":berth_probe_body_hits,"unstreamed":berth_probe_unstreamed,"first_hit_per_end":berth_probe_hits},"rail_legs":actual_metro_legs,"board_vehicle_center_gaps":bus_board_steps,"board_door_gaps":bus_door_gaps,"money_spent":start_cash-int(g.money),"itinerary":itinerary_ids,"service":service_ids,"checks":checks,"failures":failures}))
 g.queue_free();await process_frame
 quit(0 if success and failures==0 else 1)
