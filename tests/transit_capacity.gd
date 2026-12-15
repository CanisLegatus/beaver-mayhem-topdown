extends SceneTree
const World=preload("res://scripts/world/world_data.gd")
const Roads=preload("res://scripts/world/road_network.gd")
const Transit=preload("res://scripts/transit/network.gd")
func _initialize()->void:
 var failures:=0
 for sample in [[42,1],[42,3],[42,6],[42,8],[77,8],[149,8],[18,8]]:
  var world:=World.new()
  world.generate(sample[0],sample[1])
  var road:=Roads.new()
  road.setup(world)
  var graph:=road.bus_graph()
  var transit:=Transit.new()
  transit.setup(world,graph)
  var buses:=transit.stops.filter(func(a):return a.mode=="bus")
  var minimum:=192.0
  var narrow:=0
  if world.generation>=3:
   for id:int in graph.get_point_ids():
    for other:int in graph.get_point_connections(id):
     if other<id:continue
     var w:float=float(world.country.segments.get(Vector2i(id,other),{}).get("width",0.0))
     minimum=minf(w,minimum)
     if w<road.BUS_MIN_WIDTH:narrow+=1
  print("ROAD ",sample," stops ",buses.size(),"/",world.bases.size()," nodes ",graph.get_point_count()," min width ",minimum," invalid edges ",narrow)
  # Two full-width buses opposing one another in this road section.
  var bus_width:=68.0
  var clearance:=minimum*.5-road.BUS_LANE_OFFSET-bus_width*.5
  var gap:=road.BUS_LANE_OFFSET*2.0-bus_width
  if buses.size()!=world.bases.size() or narrow!=0 or clearance<4.0 or gap<8.0:failures+=1
 print("ROAD CAPACITY failures=",failures)
 quit(1 if failures>0 else 0)
