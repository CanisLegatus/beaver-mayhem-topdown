extends SceneTree
# The fixed world uses undirected road links. Exercise tie order separately
# from the authoring of the packaged map, with exact finite policies.
const Logistics=preload("res://scripts/strategy/logistics.gd")
const Search=preload("res://scripts/strategy/road_search.gd")

func _initialize()->void:
 var rng:=RandomNumberGenerator.new()
 rng.seed=289288
 var checked:=0
 var unreachable:=0
 var reachable:=0
 for sample in 128:
  var count:=rng.randi_range(10,26)
  var roads={"points":{},"zones":{},"links":{},"cells":{},"by_zone":{}}
  for id in count:
   var p:=Vector2(id*13,sample*3)
   var z:="zone-%d"%rng.randi_range(0,4)
   roads.points[id]=p;roads.zones[id]=z;roads.links[id]=[]
   var key:=Vector2i((p/800.).floor())
   if not roads.cells.has(key):roads.cells[key]=[]
   roads.cells[key].append(id)
   if not roads.by_zone.has(z):roads.by_zone[z]=[]
   roads.by_zone[z].append(id)
  for from in count:
   for to in range(from+1,count):
    if rng.randf()<.17:
     roads.links[from].append(to);roads.links[to].append(from)
  for links:Array in roads.links.values():
   for i in links.size():
    var j:=rng.randi_range(i,links.size()-1)
    var head:int=links[i];links[i]=links[j];links[j]=head
  for i in 32:
   var first:=rng.randi_range(0,count-1)
   var last:=rng.randi_range(0,count-1)
   var allowed={"":true}
   for zone:String in roads.by_zone:
    if rng.randf()<.65:allowed[zone]=true
   var req={"from":roads.points[first],"to":roads.points[last],"from_zone":roads.zones[first],
    "to_zone":roads.zones[last],"allowed":allowed}
   var before:=Search.route(roads,req)
   var after:=Logistics.frontier_raid_path(roads,req)
   if before!=after:
    printerr("R28 tie mismatch ",sample," ",req," ",before," != ",after)
    quit(1);return
   if after.is_empty():unreachable+=1
   else:reachable+=1
   checked+=1
 print("R28_FRONTIER_TIES ",checked,"/",checked," paths=",reachable," unreachable=",unreachable)
 quit()
