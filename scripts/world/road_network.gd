extends RefCounted
# Small world-wide graph for persistent travel; rendering/physics remain streamed.
var graph=AStar2D.new()
const BUS_MIN_WIDTH:=152.0
const BUS_LANE_OFFSET:=38.0
var model
func setup(data):
 model=data
 if model.generation>=3:
  graph=model.country.graph
  return
 var count=model.chunk_count
 for y in range(count):
  for x in range(count):graph.add_point(y*count+x,Vector2(x*800+400,y*800+440))
 var next_id=count*count
 for y in range(count):
  for x in range(count):
   var cell=Vector2i(x,y)
   for step in [Vector2i.RIGHT,Vector2i.DOWN]:
    var q=cell+step
    if q.x>=count or q.y>=count:continue
    if model.generation==1 and y==14 and step==Vector2i.DOWN and x not in [2,7,12]:continue
    var path=model.road_curve(cell,q)
    var open=true
    for i in range(path.size()-1):
     if not clear(path[i],path[i+1]):open=false;break
    if not open:continue
    var previous=y*count+x
    for i in range(1,path.size()-1):
     graph.add_point(next_id,path[i]);graph.connect_points(previous,next_id)
     previous=next_id;next_id+=1
    graph.connect_points(previous,q.y*count+q.x)
# Bus services use the generated through corridors only. The existing public
# road graph remains unchanged for actors, props and local traffic.
func bus_graph()->AStar2D:
 if model==null or model.generation<3:return graph
 var result:=AStar2D.new()
 for id:int in graph.get_point_ids():
  var a:Vector2=graph.get_point_position(id)
  for other:int in graph.get_point_connections(id):
   if other<id:continue
   var b:Vector2=graph.get_point_position(other)
   if float(model.country.segments.get(Vector2i(id,other),{}).get("width",0.0))<BUS_MIN_WIDTH:continue
   if not result.has_point(id):result.add_point(id,a)
   if not result.has_point(other):result.add_point(other,b)
   result.connect_points(id,other)
 return result

func clear(a:Vector2,b:Vector2)->bool:
 for i in range(21):
  var p=a.lerp(b,i/20.0)
  var cell=Vector2i(p/800)
  if not model.chunks.has(cell):return false
  for building in model.chunks[cell].buildings:
   if building.rect.grow(35).has_point(p):return false
 return true
func nearest(p:Vector2)->int:
 var best=-1;var dist=INF
 for id in graph.get_point_ids():
  if graph.get_point_connections(id).is_empty():continue
  var d=graph.get_point_position(id).distance_squared_to(p)
  if d<dist:dist=d;best=id
 return best
func route(a:Vector2,b:Vector2)->PackedVector2Array:
 var first=nearest(a);var last=nearest(b)
 if first<0 or last<0:return PackedVector2Array()
 return graph.get_point_path(first,last)
