extends SceneTree
const Loader=preload("res://scripts/world/experiment_loader.gd")
const Ash=preload("res://scripts/world/ash_street_pack.gd")
const Site=preload("res://tests/ash_street_data.gd")
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var r=Loader.new().prepare_fixed(true)
 if not r.has("model"):printerr(r);quit(1);return
 var m=r.model
 var ok:bool=m.chunks[Site.Page].has("street_access_pilot")
 var n:int=m.country.segments.size()
 var p:int=m.country.graph.get_point_count()
 var stamp:int=m.world_pack.root_stamp
 var layout:String=m.world_pack.layout_id
 m.world_pack.root_stamp=stamp+1
 ok=ok and not Ash.install(m)
 m.world_pack.root_stamp=stamp
 m.world_pack.layout_id="wrong-layout"
 ok=ok and not Ash.install(m)
 m.world_pack.layout_id=layout
 ok=ok and not Ash.install(m) and n==m.country.segments.size() and p==m.country.graph.get_point_count()
 var portal=preload("res://scripts/interiors/portals.gd").new()
 portal.setup(m)
 var doors:=0
 for row:Array in Site.DOORS:
  var target:=portal.at(row[0])
  if not target.is_empty() and Vector2(target.approach).distance_to(row[1])<1.0:doors+=1
 var lanes:=0
 for lane:Dictionary in Site.prototypes():
  var k:=Vector2i(m.country.preview_point_ids.get(m.country._preview_key(lane.a),Site.Trunk),m.country.preview_point_ids.get(m.country._preview_key(lane.b),Site.Trunk))
  if m.country.graph.are_points_connected(k.x,k.y) and Site._model_clear(m,lane,56.):lanes+=1
 ok=ok and doors==7 and lanes==16
 print("ASH_PRODUCTION_ADDRESSES ",doors,"/7 roads=",lanes,"/16")
 print("ASH_PRODUCTION_LOADER ",ok," nodes=",p," edges=",n," stamp=",stamp," layout=",layout)
 m.investigation.model=null
 quit(int(not ok))
