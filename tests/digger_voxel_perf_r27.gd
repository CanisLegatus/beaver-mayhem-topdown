extends SceneTree
# Deterministic gameplay digging and render/physics parity microbenchmark.
const Terrain = preload("res://scripts/jobs/mining/voxel_quarry.gd")
func _initialize()->void:_test.call_deferred()
func stats(samples:Array)->Array:
 var a=samples.duplicate();a.sort()
 if a.is_empty():return []
 var out: Array=[]
 for p:float in [.5,.95,.99,.999,1.]:out.append(a[clampi(ceili(p*a.size())-1,0,a.size()-1)])
 return out
func thresholds(samples:Array)->Array:
 var counts:=[0,0,0]
 for us:int in samples:
  for i in 3:
   if us>[16667,33333,50000][i]:counts[i]+=1
 return counts
func signature(t)->int:
 var sig:Array=[]
 for k:Vector3i in t.nodes:
  var r:Dictionary=t.nodes[k]
  var mesh:ArrayMesh=r.mesh.mesh
  if mesh==null:continue
  var a=mesh.surface_get_arrays(0)
  var shape:ConcavePolygonShape3D=r.shape.shape
  sig.append([k,hash(a[Mesh.ARRAY_VERTEX]),hash(a[Mesh.ARRAY_INDEX]),hash(a[Mesh.ARRAY_COLOR]),hash(a[Mesh.ARRAY_NORMAL]),hash(shape.get_faces()) if shape else 0])
 return hash(sig)
func _test()->void:
 var t=Terrain.new();root.add_child(t)
 var mem_before:=OS.get_static_memory_usage()
 t.setup(103)
 await process_frame;await physics_frame;await process_frame
 var mem_after:=OS.get_static_memory_usage()
 var boot_signature:=signature(t)
 var times:Array=[[],[],[]]
 var all_times:Array=[]
 var results:Array=[]
 var y:int;var c:Vector3i
 for i in 96:
  # Three neighbouring stations include a chunk boundary, a strip mine & deeper bore.
  var tool:=i%3;var group_index:=i/3
  var x:int=[40,50,45][tool]+(group_index/8)%4
  var z:int=[40,52,36][tool]+group_index%2
  for top in range(Terrain.DIM.y-1,1,-1):
   if t.get_cell(Vector3i(x,top,z)) in [1,2,3]:
    y=top;break
  c=Vector3i(x,y,z)
  var tick:=Time.get_ticks_usec()
  var d:Dictionary=t.dig(t.center(c)+Vector3.UP*.205,Vector3.UP,Vector3(-100.,0.,0.),true,true,tool==1,Vector3.DOWN if tool==2 else Vector3.ZERO)
  var delta:=Time.get_ticks_usec()-tick
  if int(d.get("count",0))>0:
   times[tool].append(delta);all_times.append(delta)
  results.append([d.get("cells",[]),d.get("work",0),d.get("ore",0),d.get("chunks",0)])
  # In-engine collision resource must have been assigned before next stroke.
  await process_frame
 await physics_frame;await process_frame
 var geometry_sig:=signature(t)
 print("VOXEL_R27 setup_us=",t.initial_build_us," setup_delta_bytes=",mem_after-mem_before," signatures=",[boot_signature,geometry_sig,hash(results),hash(t.occupancy),hash(t.field),hash(t.ore),t.generated_triangles,t.removed_total])
 for tool in 3:print("VOXEL_R27 tool=",tool," N=",times[tool].size()," p50/p95/p99/p999/max_us=",stats(times[tool]))
 print("VOXEL_R27 all_N=",all_times.size()," CPU_dig_us=",stats(all_times)," counts_GT_16/33/50ms=",thresholds(all_times))
 var parity:=true
 # Independent cold reconstruction of every mesh and every physics shape,
 # without reusing any of the values cached before the final dig.
 if "cold-check" in OS.get_cmdline_user_args() and t.has_method("_clear_surface_cache"):
  t._clear_surface_cache()
  var touched:=0
  for k:Vector3i in t.nodes.keys():
   t._rebuild(k);touched+=1
  await process_frame;await physics_frame;await process_frame
  parity=signature(t)==geometry_sig
  print("VOXEL_R27 cold-rebuild geometry+collider parity=",parity," chunks=",touched)
 quit(0 if parity and times[0].size()==32 and times[1].size()==32 and times[2].size()==32 else 1)
