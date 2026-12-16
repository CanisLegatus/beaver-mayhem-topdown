extends SceneTree
const Game=preload("res://scripts/game.gd")
const Traffic=preload("res://scripts/transit/street_traffic.gd")
const Geometry=preload("res://scripts/world/building_geometry.gd")
const Bus=preload("res://scripts/transit/bus_service.gd")
var g
var passed:=0
var failed:=0
var walk_frames:=0
var max_move:=0.

func _initialize()->void:_run.call_deferred()
func check(ok:bool,label:String)->bool:
 if ok:passed+=1
 else:failed+=1;printerr("FAIL centre renewal: ",label)
 return ok

func frames(n:int)->void:
 for i in n:await physics_frame

func drag(at:Vector2,index:int)->void:
 var d:=InputEventScreenDrag.new()
 d.index=index;d.position=at
 root.push_input(d,true)

func press(at:Vector2,holding:bool,index:int)->void:
 var t:=InputEventScreenTouch.new()
 t.index=index;t.position=at;t.pressed=holding
 root.push_input(t,true)

func walking(path:PackedVector2Array)->bool:
 var anchor:Vector2=g.view.hud.get_global_transform()*g.view.hud.stick_home(false)
 var next:=0
 var stale:=0
 var last:Vector2=g.player.position
 var detour:=PackedVector2Array()
 press(anchor,true,8)
 for i in 3900:
  if g.mode!="playing":break
  var point:Vector2=g.player.position
  var step:=last.distance_to(point)
  max_move=maxf(max_move,step);walk_frames+=1;last=point
  stale=stale+1 if step<.19 else 0
  while next<path.size()-1 and point.distance_to(path[next])<17.:
   next+=1;detour.clear()
  if next==path.size()-1 and point.distance_to(path[-1])<12.:break
  if stale>25 and (detour.is_empty() or i%30==0):detour=g.level.planner.path(g.level,point,path[next],true)
  while not detour.is_empty() and point.distance_to(detour[0])<12.:detour.remove_at(0)
  var aimed:=path[next] if detour.is_empty() else detour[0]
  drag(anchor+point.direction_to(aimed)*54.,8)
  await physics_frame
 press(anchor,false,8)
 await frames(4)
 return g.player.position.distance_to(path[-1])<18.

func fixture(at:Vector2)->void:
 g.player.position=at;g.player.velocity=Vector2.ZERO
 g.level.stream_at(at,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.
 await frames(10)

func within_lane(p:Vector2,lanes:Array,tolerance:=0.)->bool:
 for road:Dictionary in lanes:
  if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,road.a,road.b))<=pow(float(road.width)*.5+tolerance,2.):return true
 return false

func car_proof(model,core:Dictionary)->void:
 var traffic:=g.street_traffic as Traffic
 if not check(is_instance_valid(traffic),"same live traffic runtime"):return
 traffic.set_process(false)
 var car:=Traffic.Car.new()
 var chosen:Dictionary={}
 for candidate:Dictionary in model.country.nearby_segments(core.cell):
  if candidate.width<Traffic.MIN_WIDTH:continue
  if not Rect2(Vector2(core.cell)*800.,Vector2.ONE*800.).has_point(candidate.a) or Vector2(candidate.a).distance_to(candidate.b)<55.:continue
  chosen=candidate;break
 if not check(not chosen.is_empty(),"actual arterial chosen next to core"):return
 car.from_id=traffic._road_id(chosen.a);car.to_id=traffic._road_id(chosen.b)
 car.direction=Vector2(chosen.a).direction_to(chosen.b)
 car.pos=Vector2(chosen.a).lerp(chosen.b,.31)+traffic._right(car.direction)*traffic._lane_offset(chosen.width)
 if not check(traffic._make_hop(car),"native car spline starts at real address"):return
 var traveled:=0.
 var sidewalk_only:=0
 traffic.cars.append(car)
 for i in 144:
  var here:=car.pos
  traffic._advance(car,6.)
  traveled+=here.distance_to(car.pos)
  if within_lane(car.pos,core.pedestrian_only) and not within_lane(car.pos,model.country.nearby_segments(Vector2i((car.pos/800.).floor())),5.):
   sidewalk_only+=1
 traffic.cars.erase(car)
 traffic.set_process(true)
 check(traveled>600. and sidewalk_only==0,"real native car navigates a surviving arterial, not a pedestrian-only lane")
 print("CENTRE CAR ",traveled," units, illegal sidewalk samples ",sidewalk_only)

func sprite_proof(model,core:Dictionary)->void:
 var bus:=g.surface_bus as Bus
 if not check(is_instance_valid(bus),"actual whole world bus simulator"):return
 var window:=Rect2(Vector2(core.cell)*800.,Vector2.ONE*800.)
 var picked:Dictionary={}
 var phase:Dictionary={}
 for run:Dictionary in bus.routes:
  for line:Dictionary in run.phases:
   var curve:Curve2D=line.curve
   if curve.sample_baked(0.).distance_to(g.player.position)<580.:continue
   if not Array(curve.get_baked_points()).any(func(at):return window.has_point(at)):continue
   picked=run;phase=line;break
  if not picked.is_empty():break
 if not check(not picked.is_empty(),"actual incoming bus phase traverses centre"):return
 bus.clock=float(phase.start)+Bus.DWELL-float(picked.spread)-.4
 var positions:=0
 var illegal:=0
 var total:=0.0
 var last:=Vector2.INF
 for i in ceili((float(phase.seconds)+1.)*12.):
  bus.step(1./12.)
  var sprite:Variant=picked.node
  if not is_instance_valid(sprite) or not sprite is Sprite2D:continue
  var here:Vector2=sprite.position
  if last.is_finite():total+=last.distance_to(here)
  last=here
  if not window.has_point(here):continue
  positions+=1
  if within_lane(here,core.pedestrian_only) and not within_lane(here,model.country.nearby_segments(core.cell),5.):
   illegal+=1
 check(positions>=4 and total>180. and illegal==0,"actual moving bus Sprite2D never drives on marked walk-only pavement")
 print("CENTRE BUS SPRITE centre samples ",positions,", distance ",total,", illegal sidewalk samples ",illegal)

func _run()->void:
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=true
 g=Game.new();root.add_child(g)
 await process_frame
 g.start_level(42,9);g.resume();g.sound.muted=true;g.set_immortal(true)
 var model=g.level.model
 var core:Dictionary=model.district_centre
 var pilot:Dictionary=model.district_pilot
 if not check(core.has("pedestrian_only") and core.frontage.size()>=2,"actual transactional core rewrite and real perimeter"):quit(1);return
 check(core.before-core.after>=4. and core.walk_pct>=8. and core.built_margin>=.30,"actual geometry clears all three thresholds")
 var graph:AStar2D=model.country.graph
 for turn:Dictionary in core.pedestrian_only:
  var a:=graph.get_closest_point(turn.a)
  var b:=graph.get_closest_point(turn.b)
  var exact:bool=graph.get_point_position(a).is_equal_approx(turn.a) and graph.get_point_position(b).is_equal_approx(turn.b)
  check(turn.usage=="walk" and (not exact or not graph.are_points_connected(a,b,true)),"walk edge is not a traversable vehicle edge")
  check(not model.country.nearby_segments(core.cell).any(func(r):return r.a==turn.a and r.b==turn.b),"walk edge no longer painted as asphalt")
 var bus_edges:int=0
 var off_lanes:int=0
 var region:=Rect2(Vector2(core.cell)*800.,Vector2.ONE*800.)
 for geo:PackedVector2Array in g.transit_network._bus_legs.values():
  for point:Vector2 in geo:
   if not region.has_point(point):continue
   bus_edges+=1
   if within_lane(point,core.pedestrian_only) and not within_lane(point,model.country.nearby_segments(core.cell)):off_lanes+=1
 check(bus_edges>0 and off_lanes==0,"all active bus routes through core follow surviving arterial nodes")
 print("CENTRE BUS ",bus_edges," real route samples, illegal sidewalk samples ",off_lanes)
 car_proof(model,core)
 var monument:Dictionary=pilot.plaza.market_landmark
 check(not monument.collision and Rect2(pilot.plaza.footprint).encloses(monument.footprint) and Vector2(monument.position).distance_to(pilot.plaza.workpoint)>48.,
  "actual street-clock medallion stays out of the vendor's walking aisle")
 await fixture(pilot.plaza.approach)
 sprite_proof(model,core)
 check(await walking(pilot.market_walk),"native stick and collision approach plaza → market")
 var back:PackedVector2Array=pilot.market_walk.duplicate();back.reverse()
 check(await walking(back),"native stick return market → plaza")
 check(await walking(pilot.centre_to_suburb),"native full walk plaza → suburb across original path")
 for site:Dictionary in core.frontage:
  await fixture(site.road_join)
  var incoming:PackedVector2Array=site.path.duplicate()
  incoming.reverse() # parcel contract exports approach → street, this is the inbound walk
  check(await walking(incoming),"native joined path to new perimeter door "+str(site.portal_id))
  await frames(12)
  var door:Dictionary=g.nearby_building()
  var exact:Dictionary=g.building_portals.resolve(g.level,site.portal_id)
  print("CENTRE DOOR expect=",site.portal_id," chosen=",door.get("id","-")," current=",g.player.position,
   " wanted=",site.approach," actual=",exact.get("approach",Vector2.INF)," wallDoor=",site.service_door)
  check(door.get("id","")==site.portal_id and door.kind=="house","the new threshold is interactable, not behind a wall: "+str(site.portal_id))
 check(max_move<=5.,"no jumps during individually measured sectors")
 print("CENTRE ROUTE %d/%d, physical walking frames %d, max %.3f."%[passed,passed+failed,walk_frames,max_move])
 g.queue_free()
 await process_frame
 quit(1 if failed else 0)
