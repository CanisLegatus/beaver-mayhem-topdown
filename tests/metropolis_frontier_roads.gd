extends SceneTree
# Cold bake pages can retain decorative trees; verify that the new pavement
# culls their visibility and collision together, without extending residency.
const D=preload("res://scripts/world/campaign_districts.gd")
const O=preload("res://scripts/world/obstacles.gd")
const E=preload("res://scripts/world/experiment_loader.gd")
func _initialize():
 var r=E.new().prepare_fixed(true)
 if not r.has("model"):printerr(r);quit(1);return
 var m=r.model;var pack=m.world_pack
 var blocked:=0
 var checked:=0
 for c:Vector2i in pack.frontier_roads:
  var row:Dictionary=m.chunk_at(c)
  for e:Dictionary in pack.frontier_roads[c]:
   for prop:Dictionary in row.get("props",[]):
    if D.collision_with_route(O.prop_bounds(prop),e,float(e.width)*.5):blocked+=1
  checked+=1
 var ok:bool=checked>0 and blocked==0 and pack.cache.size()<=pack.CACHE_LIMIT
 print("FRONTIER_NATIVE_ROADS checked_pages=",checked," blocked=",blocked," resident=",pack.cache.size()," result=",ok)
 quit(0 if ok else 1)
