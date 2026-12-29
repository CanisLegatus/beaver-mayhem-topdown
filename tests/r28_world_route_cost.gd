extends SceneTree
# Opt-in actual V7 entry. Supply three pristine scripts individually as
# --reference-road=/absolute/path, --reference-planner, --reference-vehicle.
const Game=preload("res://scripts/game.gd")
const Road=preload("res://scripts/strategy/road_search.gd")
const Planner=preload("res://scripts/world/route_planner.gd")
const Vehicle=preload("res://scripts/strategy/vehicle_navigation.gd")
var checks:=0
var failures:=0
func _initialize():run.call_deferred()

func verify(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL R28 routes ",msg)

func example_arg(name:String,fallback:Script)->Script:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--reference-"+name+"="):return load(arg.get_slice("=",1))
 return fallback

func quantiles(v:Array)->Array:
 v.sort()
 return [v[roundi((v.size()-1)*.5)],v[ceili((v.size()-1)*.95)],v[ceili((v.size()-1)*.99)],v[-1]]

func run():
 var road_before:=example_arg("road",Road)
 var planner_before:=example_arg("planner",Planner)
 var vehicle_before:=example_arg("vehicle",Vehicle)
 if road_before==null or planner_before==null or vehicle_before==null:quit(2);return
 if "--collision-only" in OS.get_cmdline_user_args():
  await compare_live_vehicle(vehicle_before)
  print("R28_VEHICLE_PHYSICS ",checks-failures,"/",checks)
  quit(int(failures>0));return
 if "--district-identity-v7" not in OS.get_cmdline_user_args():push_error("Pass -- --district-identity-v7");quit(2);return
 var g=Game.new();root.add_child(g)
 var deadline:=Time.get_ticks_msec()+120000
 while not is_instance_valid(g.player) and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.player):push_error("V7 entry did not complete");quit(1);return
 var level=g.level
 if not level.model.world_pack or level.model.world_pack.layout_id!=g.metropolis_expected_layout():push_error("Wrong packaged layout");quit(1);return
 var s=g.strategy.state
 var roads:Dictionary=s.logistics.roads
 var cases=[
  ["local","zone-2-2","zone-2-2",false,false],
  ["regional","zone-2-2","zone-3-3",false,false],
  ["crossmap","zone-0-0","zone-6-6",false,false],
  ["restricted blocked","zone-3-3","zone-6-0",true,false],
  ["restricted blocked","zone-0-0","zone-6-6",true,false],
  ["restricted blocked","zone-2-2","zone-3-3",true,false],
  ["restricted allowed","zone-2-2","zone-3-3",true,true],
  ["regional","zone-3-3","zone-6-0",false,false]]
 var groups:Dictionary={}
 for row:Array in cases:
  var a:Dictionary=s.territories[row[1]]
  var b:Dictionary=s.territories[row[2]]
  var from:Vector2=a.base.road_entry
  var to:Vector2=b.base.road_entry+Vector2(250.,10.) if row[0]=="local" else b.base.road_entry
  var request:Dictionary=s.logistics.request(from,to,a.owner if row[3] else "",b.id if row[4] else "")
  if row[0]=="regional" and row[1]=="zone-3-3":
   request.avoid=s.territories["zone-4-2"].base.road_entry
  groups.get_or_add(row[0],[]).append(request)
 for group:String in groups:
  var times=[[],[]]
  var hashcode:=0
  var lengths:Array=[]
  for i in 12:
   for q:Dictionary in groups[group]:
    var results:Array=[PackedVector2Array(),PackedVector2Array()]
    for j in 2:
     var k:=(i+j)%2
     var script:Script=[road_before,Road][k]
     var started:=Time.get_ticks_usec()
     results[k]=script.route(roads,q)
     times[k].append(Time.get_ticks_usec()-started)
    verify(results[0]==results[1],"route path coordinates changed: "+group)
    hashcode=hash([hashcode,results[0]])
    if i==0:lengths.append(results[0].size())
  print("R28ROADS ",group," n=",times[0].size()," p50/p95/p99/max(us)=",quantiles(times[0])," -> ",quantiles(times[1])," hash=",hashcode," lengths=",lengths)
 # Original code may do a fallback after policy rejection. Reaching the
 # origin itself is legal even when its own zone is excluded.
 var q:Dictionary=groups["restricted blocked"][0].duplicate()
 q.local_fallback=true
 verify(not Road.route(roads,q).is_empty() and Road.route(roads,q)==road_before.route(roads,q),"policy-rejected route still takes allowed local fallback")
 q.to=q.from;q.to_zone=q.from_zone;q.allowed={"unknown":true}
 verify(Road.route(roads,q).size()==1 and Road.route(roads,q)==road_before.route(roads,q),"same start/finish retains seeded origin")
 # Same production supply input and FIFO predecessor order (not just reachability).
 var queries:Array=s.logistics.supply_queries(s)
 verify(Road.supply_batch(roads,queries)==road_before.supply_batch(roads,queries),"strategic supply connectivity")
 var start:int=Road.nearest(roads,s.territories["zone-2-2"].control)
 var previous:Dictionary=road_before.reachable(roads,start,{})
 var next:Dictionary=Road.reachable(roads,start,{})
 verify(previous==next and previous.keys()==next.keys(),"full graph exact FIFO predecessors and insertion order")
 await compare_local(g,planner_before,vehicle_before)
 print("R28_ROUTE_COST ",checks-failures,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failures>0))

func compare_local(g,planner_before:Script,vehicle_before:Script):
 var level=g.level
 level.planner.rebuild(level,true)
 var origin:Vector2=g.player.position
 var keys:Array=level.loaded.keys()
 var collider_rects:Dictionary={}
 for chunk:Dictionary in level.planner.buckets.values():
  for rect:Rect2 in chunk:collider_rects[rect]=true
 var samples:=[[],[]]
 var results:Array=[]
 var count:=0
 for i in 80:
  var theta:=float(i)*.83
  var target:=origin+Vector2.from_angle(theta)*(60.0+25.0*(i%20))
  var paths:Array=[[],[]]
  for j in 2:
   var idx:=(i+j)%2
   var script:Script=[vehicle_before,Vehicle][idx]
   var start:=Time.get_ticks_usec()
   paths[idx]=script.solve(keys,collider_rects.keys(),38.0,origin,target)
   samples[idx].append(Time.get_ticks_usec()-start)
  verify(paths[0]==paths[1],"vehicle route raster exact path "+str(i))
  results.append(paths[0])
  if not paths[0][0].is_empty():count+=1
 verify(count>0,"at least one drivable vehicle path")
 print("R28VEHICLE ",samples[0].size()," paths ",count," p50/p95/p99/max(us)=",quantiles(samples[0])," -> ",quantiles(samples[1])," hash=",hash(results))
 var grids=[planner_before.new(),Planner.new()]
 for p in grids:p.grid=level.planner.grid
 var region:Rect2i=level.planner.grid.region
 var source_timings=[[],[]]
 var dest_timings=[[],[]]
 var skipped:=0
 var hashcode:=0
 for x in range(region.position.x,region.end.x,2):
  for y in range(region.position.y,region.end.y,2):
   var at:=Vector2i(x,y)
   if not level.planner.grid.is_point_solid(at):continue
   var center_at:Vector2=grids[0].center(at)
   var dist:float=center_at.distance_to(origin)
   if dist>720.0:continue
   var before_source:Vector2i
   var before_destination:Vector2i
   var after_source:Vector2i
   var after_destination:Vector2i
   for j in 2:
    var idx:=(skipped+j)%2
    var started:=Time.get_ticks_usec()
    var d:Vector2i=grids[idx].free_cell(at)
    dest_timings[idx].append(Time.get_ticks_usec()-started)
    started=Time.get_ticks_usec()
    var v:Vector2i=grids[idx].source_cell(level,center_at)
    source_timings[idx].append(Time.get_ticks_usec()-started)
    if idx==0:before_source=v;before_destination=d
    else:after_source=v;after_destination=d
   verify(before_source==after_source and before_destination==after_destination,"blocked source/destination pair "+str(at))
   skipped+=1
   hashcode=hash([hashcode,before_source,before_destination])
 if skipped>0:
  print("R28LOCAL blocked cells ",skipped," source p50/p95/p99/max(us)=",quantiles(source_timings[0])," -> ",quantiles(source_timings[1])," dest ",quantiles(dest_timings[0])," -> ",quantiles(dest_timings[1])," hash=",hashcode)
 else:verify(false,"blocked raster fixtures sampled")


class FixtureFleet:
 var vehicles={"test":{"size":Vector2(45,76)}}
 func model(v):return v
class FixtureCar extends CharacterBody2D:
 var runtime={"state":{"fleet":FixtureFleet.new()}}
 var vehicle_id="test"

func fixture_rect(parent:Node2D,size:Vector2):
 var body:=CollisionShape2D.new();body.shape=RectangleShape2D.new()
 body.shape.size=size;parent.add_child(body)

func compare_live_vehicle(vehicle_before:Script):
 # No fake physics responder: these are actual Godot collision bodies.
 var car:=FixtureCar.new()
 fixture_rect(car,Vector2(45,76));root.add_child(car)
 for i in 11:
  var obstacle:=StaticBody2D.new()
  obstacle.position=Vector2.from_angle(.43+float(i)*.27)*(175+float(i%3)*26)
  fixture_rect(obstacle,Vector2(37,61));root.add_child(obstacle)
 await physics_frame;await physics_frame
 var instances:Array=[vehicle_before.new(),Vehicle.new()]
 var clear_times=[[],[]]
 var turn_times=[[],[]]
 var blocked:=0
 var hashcode:=0
 for i in 800:
  var goal:=Vector2.from_angle(float(i)*.67)*(70+float(i%9)*29)
  var result:Array=[false,false]
  var turn:Array=[false,false]
  for j in 2:
   var idx:=(i+j)%2
   var nav=instances[idx]
   var start:=Time.get_ticks_usec()
   result[idx]=nav.clear(car,Vector2.ZERO,goal)
   clear_times[idx].append(Time.get_ticks_usec()-start)
   start=Time.get_ticks_usec()
   turn[idx]=nav.orientation_clear(car,goal.angle())
   turn_times[idx].append(Time.get_ticks_usec()-start)
  if not result[0]:blocked+=1
  verify(result[0]==result[1] and turn[0]==turn[1],"unchanged live vehicle collider decision "+str(i))
  hashcode=hash([hashcode,result[0],turn[0]])
 verify(blocked>0 and blocked<800,"real vehicle probes include open and blocked motion")
 verify(instances[0].extra_rects==instances[1].extra_rects,"same obstacle contact rectangles in encounter order")
 print("R28_VEHICLE_PHYSICS n=800 clear p50/p95/p99/max(us)=",quantiles(clear_times[0])," -> ",quantiles(clear_times[1])," turn ",quantiles(turn_times[0])," -> ",quantiles(turn_times[1])," blocked=",blocked," hash=",hashcode)
