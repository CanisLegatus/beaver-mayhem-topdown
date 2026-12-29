extends SceneTree
# Cold/rebuilt raster microprofile using obstacles from an actual loaded city.
const G=preload("res://scripts/game.gd")
const Grid=preload("res://scripts/world/local_grid.gd")
func _initialize():call_deferred("run")
func run():
 var g=G.new();root.add_child(g);g.start_level(42,1);g.resume()
 var level=g.level
 var at:Vector2=g.strategy.state.territories["zone-2-0"].base.road_entry
 g.player.position=at;level.stream_at(at,true);level.planner.rebuild(level,true)
 var buckets:Dictionary=level.planner.buckets
 var n=0
 for key in buckets:n+=buckets[key].size()
 var timings=[]
 var checksum=0
 for i in range(41):
  var start=Time.get_ticks_usec()
  var grid:AStarGrid2D=Grid.update_raster(null,{},buckets).grid
  var took=Time.get_ticks_usec()-start
  if i>0:timings.append(took)
  if i==0:
   for y in range(grid.region.position.y,grid.region.end.y):
    for x in range(grid.region.position.x,grid.region.end.x):
     checksum=((checksum*31)+int(grid.is_point_solid(Vector2i(x,y)))) & 0x7fffffff
 timings.sort()
 print("R27WORLDNAV keys=",buckets.size()," rects=",n," checksum=",checksum," p50/p95/p99/max(us)=",timings[19],"/",timings[37],"/",timings[39],"/",timings[-1])
 g.queue_free();await process_frame;await process_frame;quit(0)
