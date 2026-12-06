extends SceneTree

const Grid=preload("res://scripts/world/local_grid.gd")
const Planner=preload("res://scripts/world/route_planner.gd")
const Route=preload("res://scripts/world/agent_route.gd")
var errors=0

class TestGame extends Node:
 var strategy=null
 var level
 var rays=0
 var obstructed=false
 func line_clear(_a:Vector2,_b:Vector2)->bool:
  rays+=1
  return not obstructed

class TestLevel extends Node:
 var game
 var planner
 var loaded={}
 var nav_revision=3
 func blocked(_point:Vector2,_padding:float)->bool:return false

func _initialize():call_deferred("run")
func check(ok:bool,description:String):
 if ok:print("PASS ",description)
 else:
  errors+=1
  push_error("FAIL "+description)

func run():
 var keys=[Vector2i(0,0),Vector2i(1,0),Vector2i(2,0),Vector2i(3,0)]
 var fixed=Rect2(300,350,55,80)
 var truck=Rect2(1555,320,85,110)
 var original=Grid.bucket_rects(keys,[fixed])
 var changed=Grid.bucket_rects(keys,[fixed,truck])
 var before=Grid.update_raster(null,{},original)
 var applied=Grid.update_raster(before.grid,original,changed)
 check(applied.grid==before.grid and not applied.rebuilt and applied.patched==2,"a border obstacle patches only its two clearance chunks in place")
 check(applied.grid.is_point_solid(Vector2i(78,17)) and applied.grid.is_point_solid(Vector2i(80,17)),"clearance across the chunk boundary is rasterized")
 var fresh=Grid.build(keys,[fixed,truck])
 var equal=true
 for x in range(160):
  for y in range(40):
   var cell=Vector2i(x,y)
   if fresh.is_point_solid(cell)!=applied.grid.is_point_solid(cell):equal=false
 check(equal,"incremental raster matches full raster occupancy")
 var restored=Grid.update_raster(applied.grid,changed,original)
 check(restored.patched==2 and not restored.grid.is_point_solid(Vector2i(78,17)) and restored.grid.is_point_solid(Vector2i(15,18)),"removing a truck restores only its footprint and leaves fixed obstacles")
 var sparse=Grid.bucket_rects([keys[0],keys[2],keys[3]],[fixed])
 var unloaded=Grid.update_raster(restored.grid,original,sparse)
 check(unloaded.patched==1 and unloaded.grid.is_point_solid(Vector2i(59,12)),"an unloaded interior chunk becomes solid without tearing down the raster")
 var p=Planner.new()
 p.publish(Planner.prepare_grid(null,{},original),1)
 var from=Vector2(70,70)
 var to=Vector2(190,70)
 var src=p.cell_at(from);var dst=p.cell_at(to)
 var path=Grid.search(p.grid,src,dst,to)
 var midpoint=path[2]
 p.cache_route(path,dst,1)
 var game=TestGame.new();root.add_child(game)
 var level=TestLevel.new();game.add_child(level)
 level.planner=p;level.game=game;game.level=level
 level.loaded=original
 var suffix=p.cached_route(level,midpoint,to,p.cell_at(midpoint),dst)
 check(not suffix.is_empty() and suffix[-1]==path[-1],"another walker joins a cached corridor at a matching cell")
 var nearby=Grid.bucket_rects(keys,[fixed,truck,Rect2(120,390,40,50)])
 p.publish(Planner.prepare_grid(null,{},nearby),2)
 check(not p.cached_route(level,from,to,src,dst).is_empty(),"remote and unrelated same-chunk geometry changes do not flush a usable cached route")
 var route=Route.new();route.revision=1;route.target=to;route.points=path;route.clock=10
 p.query_frame=Engine.get_process_frames();p.queries=0
 var direction=route.route_direction(game,from,to,.02)
 check(direction.x>0 and route.revision==2 and p.queries==0,"an installed path keeps moving after an unrelated revision without claiming a replanning slot")
 game.obstructed=true
 check(p.cached_route(level,from,to,src,dst).is_empty(),"live clearance can reject a shared path despite a matching raster")
 game.obstructed=false
 var blocked=Grid.bucket_rects(keys,[fixed,truck,Rect2(120,390,40,50),Rect2(110,40,25,60)])
 p.publish(Planner.prepare_grid(null,{},blocked),3)
 check(p.route_changed(from,to,path,0,2),"an obstacle on the remaining route forces local invalidation")
 check(p.cached_route(level,from,to,src,dst).is_empty(),"an intersected cached route is not reused")
 check(not p.route_changed(Vector2(400,200),Vector2(500,200),PackedVector2Array(),0,3),"unchanged revision requires no route scan")
 level.set_process(true)
 var worker_from=Vector2(70,170)
 var worker_target=Vector2(250,170)
 var first=p.request_paths(level,"agent:test-a",worker_from,[worker_target])
 var simultaneous=p.request_paths(level,"agent:test-b",worker_from,[worker_target])
 check(first==null and simultaneous==null and p.local_jobs.tasks.size()==1,"simultaneous actors requesting identical A* cells use one worker search")
 var deadline=Time.get_ticks_msec()+3000
 while not p.local_jobs.tasks.is_empty() and Time.get_ticks_msec()<deadline:
  p.pump_paths(level)
  await process_frame
 var jobs=p.local_jobs.completed
 var worker_path=p.request_paths(level,"agent:test-a",worker_from,[worker_target])
 var shared_path=p.request_paths(level,"agent:test-b",worker_from,[worker_target])
 check(worker_path!=null and shared_path==worker_path and not shared_path[0].is_empty() and jobs==1 and p.local_jobs.tasks.is_empty(),"worker paths serve both actors without submitting a duplicate job")
 var stale_from=Vector2(70,230)
 var stale_target=Vector2(250,230)
 var stale=p.request_paths(level,"agent:test-unrelated",stale_from,[stale_target])
 var next=Grid.bucket_rects(keys,[fixed,truck,Rect2(120,390,40,50),Rect2(110,40,25,60),Rect2(1150,400,40,40)])
 p.publish(Planner.prepare_grid(null,{},next),4)
 level.nav_revision=4
 deadline=Time.get_ticks_msec()+3000
 while not p.local_jobs.tasks.is_empty() and Time.get_ticks_msec()<deadline:
  p.pump_paths(level)
  await process_frame
 var replay=p.request_paths(level,"agent:test-unrelated",stale_from,[stale_target])
 check(stale==null and not p.local_results.has("agent:test-unrelated") and replay!=null and not replay[0].is_empty() and p.local_jobs.tasks.is_empty(),"an in-flight result survives unrelated changes only via validated shared-cache reuse")
 p.stop()
 game.queue_free()
 print("LOCAL_NAV_REUSE errors=",errors)
 quit(errors)
