extends RefCounted
var graph=AStar2D.new()
var state
var points={}
var links={}
var point_cells={}
var point_zones={}
var zone_by_point={}
func setup(model,s):
 state=weakref(s)
 var roads=preload("res://scripts/world/road_network.gd").new();roads.setup(model)
 graph=roads.graph
 for id in graph.get_point_ids():
  points[id]=graph.get_point_position(id);links[id]=Array(graph.get_point_connections(id))
 build_index()
func restore(data,s):
 state=weakref(s);points=data.get("points",{});links=data.get("links",{});graph=AStar2D.new()
 for id in points:graph.add_point(id,points[id])
 for id in links:
  for other in links[id]:
   if graph.has_point(other):graph.connect_points(id,other)
 build_index()
func snapshot():return {"points":points,"links":links}
func build_index():
 point_cells.clear();point_zones.clear();zone_by_point.clear()
 var s=state.get_ref()
 for id in points:
  if links.get(id,[]).is_empty():continue
  var cell=Vector2i((points[id]/800.0).floor())
  if not point_cells.has(cell):point_cells[cell]=[]
  point_cells[cell].append(id)
  var zone=s.key(cell)
  zone_by_point[id]=zone
  if not point_zones.has(zone):point_zones[zone]=[]
  point_zones[zone].append(id)

func nearest(pos,zone:String="")->int:
 var best=-1;var distance=INF
 var cell=Vector2i((pos/800.0).floor())
 var candidates=[]
 for y in range(cell.y-1,cell.y+2):
  for x in range(cell.x-1,cell.x+2):candidates.append_array(point_cells.get(Vector2i(x,y),[]))
 if zone!="":
  candidates=candidates.filter(func(id):return zone_by_point.get(id,"")==zone)
  if candidates.is_empty():candidates=point_zones.get(zone,[])
 elif candidates.is_empty():candidates=points.keys()
 for id in candidates:
  if links.get(id,[]).is_empty():continue
  var d=pos.distance_squared_to(points[id])
  if d<distance:distance=d;best=id
 return best

func reachable(start:int,f:String,allow_target:String="",finish:int=-1,allow_origin:String="",avoid:int=-1)->Dictionary:
 if start<0:return {}
 var queue=[start];var prev={start:-1};var s=state.get_ref();var cursor=0
 while cursor<queue.size():
  var id=queue[cursor];cursor+=1
  if id==finish:break
  for other in links.get(id,[]):
   if prev.has(other) or other==avoid:continue
   var zone=zone_by_point.get(other,"frontier");var owner=s.territories[zone].owner
   if f!="" and zone not in [allow_target,allow_origin] and owner!=f and not s.access(f,owner):continue
   prev[other]=id;queue.append(other)
 return prev

func route(from:Vector2,to:Vector2,f="",allow_target="",allow_origin="",avoid:Vector2=Vector2.INF)->PackedVector2Array:
 var s=state.get_ref()
 var from_zone=s.key(Vector2i(from/800)) if f!="" else ""
 var to_zone=s.key(Vector2i(to/800)) if f!="" else ""
 var a=nearest(from,from_zone);var b=nearest(to,to_zone)
 if a<0 or b<0:return PackedVector2Array()
 var avoid_id=nearest(avoid) if avoid.is_finite() and avoid.distance_to(to)>150 else -1
 var prev=reachable(a,f,allow_target,b,allow_origin,avoid_id)
 if not prev.has(b) and avoid_id>=0:prev=reachable(a,f,allow_target,b,allow_origin)
 if not prev.has(b):return PackedVector2Array()
 var path=PackedVector2Array();var cursor=b
 while cursor!=-1:path.append(points[cursor]);cursor=prev[cursor]
 path.reverse()
 return path

func supply(s):
 for f in s.FACTIONS:
  var capital="";var strength=-1
  for t in s.territories.values():
   if t.owner==f and t.garrison+s.level(t,"workshop")*5>strength:capital=t.id;strength=t.garrison+s.level(t,"workshop")*5
  if capital=="":continue
  var network=reachable(nearest(s.territories[capital].control,capital),f)
  for t in s.territories.values():
   if t.owner!=f:continue
   t.supplied=t.id==capital or network.has(nearest(t.control,t.id))
   t.stock=clampf(t.stock+(5 if t.supplied else -8),0,100)
