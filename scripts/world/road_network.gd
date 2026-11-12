extends RefCounted
# Small world-wide graph for persistent travel; rendering/physics remain streamed.
var graph=AStar2D.new()
var model
func setup(data):
 model=data
 for y in range(16):
  for x in range(16):
   var id=y*16+x
   graph.add_point(id,Vector2(x*800+400,y*800+440))
 for y in range(16):
  for x in range(16):
   for step in [Vector2i.RIGHT,Vector2i.DOWN]:
    var q=Vector2i(x,y)+step
    if q.x>=16 or q.y>=16:continue
    if y==14 and step==Vector2i.DOWN and x not in [2,7,12]:continue
    var a=graph.get_point_position(y*16+x);var b=graph.get_point_position(q.y*16+q.x)
    if clear(a,b):graph.connect_points(y*16+x,q.y*16+q.x)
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
