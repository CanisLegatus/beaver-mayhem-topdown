extends RefCounted
var graph=AStar2D.new()
var state
var points={}
var links={}
func setup(model,s):
 state=weakref(s)
 var roads=preload("res://scripts/world/road_network.gd").new();roads.setup(model)
 graph=roads.graph
 for id in graph.get_point_ids():
  points[id]=graph.get_point_position(id);links[id]=Array(graph.get_point_connections(id))
func restore(data,s):
 state=weakref(s);points=data.get("points",{});links=data.get("links",{});graph=AStar2D.new()
 for id in points:graph.add_point(id,points[id])
 for id in links:
  for other in links[id]:
   if graph.has_point(other):graph.connect_points(id,other)
func snapshot():return {"points":points,"links":links}
func nearest(pos)->int:
 var best=-1;var distance=INF
 for id in points:
  if links.get(id,[]).is_empty():continue
  var d=pos.distance_squared_to(points[id])
  if d<distance:distance=d;best=id
 return best
func route(from:Vector2,to:Vector2,f="",allow_target="")->PackedVector2Array:
 var a=nearest(from);var b=nearest(to)
 if a<0 or b<0:return PackedVector2Array()
 var queue=[a];var prev={a:-1};var s=state.get_ref()
 while not queue.is_empty():
  var id=queue.pop_front()
  if id==b:break
  for other in links.get(id,[]):
   if prev.has(other):continue
   var zid=s.key(Vector2i(points[other]/800));var t=s.territories[zid]
   if f!="" and zid!=allow_target and t.owner!=f and not s.access(f,t.owner):continue
   prev[other]=id;queue.append(other)
 if not prev.has(b):return PackedVector2Array()
 var path=PackedVector2Array();var cursor=b
 while cursor!=-1:path.insert(0,points[cursor]);cursor=prev[cursor]
 return path
func supply(s):
 for f in s.FACTIONS:
  var capital="";var strength=-1
  for t in s.territories.values():
   if t.owner==f and t.garrison+s.level(t,"workshop")*5>strength:capital=t.id;strength=t.garrison+s.level(t,"workshop")*5
  for t in s.territories.values():
   if t.owner==f:t.supplied=capital!="" and (t.id==capital or not route(s.territories[capital].control,t.control,f).is_empty());t.stock=clampf(t.stock+(5 if t.supplied else -8),0,100)
