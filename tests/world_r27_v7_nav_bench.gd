extends SceneTree
# Opt-in; enter the real packaged metropolis V7 route with --district-identity-v7.
# A reference implementation may be supplied as an absolute .gd path to compare
# the same live geometry and allocations without switching the runtime on disk.
const G=preload("res://scripts/game.gd")
const Grid=preload("res://scripts/world/local_grid.gd")
func _initialize():run.call_deferred()
func run():
 if "--district-identity-v7" not in OS.get_cmdline_user_args():push_error("Pass -- --district-identity-v7");quit(2);return
 var g=G.new();root.add_child(g)
 var deadline=Time.get_ticks_msec()+120000
 while not is_instance_valid(g.player) and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.player):push_error("V7 entry did not complete");quit(1);return
 var level=g.level
 if not level.model.world_pack or level.model.world_pack.layout_id!=g.metropolis_expected_layout():push_error("Not the packaged V7 layout");quit(1);return
 level.planner.rebuild(level,true)
 var buckets:Dictionary=level.planner.buckets
 var n=0
 for key in buckets:n+=buckets[key].size()
 var reference:Script=Grid
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--reference="):reference=load(arg.trim_prefix("--reference="))
 if not reference:quit(1);return
 var samples=[[],[]]
 var hashes=[0,0]
 for i in 64:
  for j in 2:
   var idx=(i+j)%2;var implementation:Script=[reference,Grid][idx]
   var start=Time.get_ticks_usec()
   var raster:AStarGrid2D=implementation.update_raster(null,{},buckets).grid
   samples[idx].append(Time.get_ticks_usec()-start)
   if i==0:
    for y in range(raster.region.position.y,raster.region.end.y):
     for x in range(raster.region.position.x,raster.region.end.x):
      hashes[idx]=((int(hashes[idx])*31)+int(raster.is_point_solid(Vector2i(x,y)))) & 0x7fffffff
 for v in samples:v.sort()
 print("R27V7NAV layout=",level.model.world_pack.layout_id," chunks=",buckets.size()," footprints=",n," samples=",samples[0].size(),"/variant; P50/P95/P99/max(us) prior=",[samples[0][31],samples[0][60],samples[0][63],samples[0][-1]]," candidate=",[samples[1][31],samples[1][60],samples[1][63],samples[1][-1]]," hashes=",hashes)
 var rt=g.strategy
 rt.update_simulation_locality()
 var data=level.model.investigation
 var ids:Array=rt.resident_candidates(data)
 var roster_timings=[[],[]]
 var expected:Array=[]
 for i in 200:
  for j in 2:
   var idx=(i+j)%2
   var start=Time.get_ticks_usec()
   if idx==0:
    var roster:Dictionary={}
    for zone in rt.state.local_simulation_zones:
     for id in rt.resident_home_buckets.get(zone,[]):roster[id]=true
     for id in rt.resident_guests.get(zone,{}):roster[id]=true
    for id in rt.state.living.displaced:
     if rt.state.local_simulation_zones.has(rt.state.living.displaced[id].destination):roster[id]=true
    expected=roster.keys()
   else:ids=rt.resident_candidates(data)
   roster_timings[idx].append(Time.get_ticks_usec()-start)
   if i>0 and ids!=expected:printerr("Live presentation roster changed");quit(1);return
 for v in roster_timings:v.sort()
 print("R27V7CANDIDATES people=",data.people.size()," local_zones=",rt.state.local_simulation_zones.size()," local_candidates=",ids.size()," p50/p95/p99/max(us) prior=",[roster_timings[0][99],roster_timings[0][189],roster_timings[0][197],roster_timings[0][-1]]," candidate=",[roster_timings[1][99],roster_timings[1][189],roster_timings[1][197],roster_timings[1][-1]])
 g.queue_free();await process_frame;await process_frame;quit(0 if hashes[0]==hashes[1] else 1)
