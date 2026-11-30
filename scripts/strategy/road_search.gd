extends RefCounted

# These searches only touch the supplied topology and the caller's access policy.
static func nearest(roads:Dictionary,pos:Vector2,zone:String="")->int:
 var best=-1
 var distance=INF
 var cell=Vector2i((pos/800.0).floor())
 for y in range(cell.y-1,cell.y+2):
  for x in range(cell.x-1,cell.x+2):
   for id in roads.cells.get(Vector2i(x,y),[]):
    if zone!="" and roads.zones[id]!=zone:continue
    var d=pos.distance_squared_to(roads.points[id])
    if d<distance:distance=d;best=id
 if best>=0:return best
 var candidates=roads.by_zone.get(zone,[]) if zone!="" else roads.points.keys()
 for id in candidates:
  if roads.links.get(id,[]).is_empty():continue
  var d=pos.distance_squared_to(roads.points[id])
  if d<distance:distance=d;best=id
 return best

static func reachable(roads:Dictionary,start:int,allowed:Dictionary,finish:int=-1,avoid:int=-1)->Dictionary:
 if start<0:return {}
 var queue=[start]
 var prev={start:-1}
 var cursor=0
 while cursor<queue.size():
  var id=queue[cursor]
  cursor+=1
  if id==finish:break
  for other in roads.links.get(id,[]):
   if prev.has(other) or other==avoid:continue
   if not allowed.is_empty() and not allowed.has(roads.zones.get(other,"frontier")):continue
   prev[other]=id
   queue.append(other)
 return prev

static func route(roads:Dictionary,request:Dictionary)->PackedVector2Array:
 var path=find_path(roads,request.from,request.to,request.from_zone,request.to_zone,request.allowed,request.get("avoid",Vector2.INF))
 if path.is_empty() and request.get("local_fallback",false):
  return find_path(roads,request.from,request.to,"","",{},Vector2.INF)
 return path

static func find_path(roads:Dictionary,from:Vector2,to:Vector2,from_zone:String,to_zone:String,allowed:Dictionary,avoid:Vector2)->PackedVector2Array:
 var start=nearest(roads,from,from_zone)
 var finish=nearest(roads,to,to_zone)
 if start<0 or finish<0:return PackedVector2Array()
 var avoid_id=nearest(roads,avoid) if avoid.is_finite() and avoid.distance_to(to)>150 else -1
 var previous=reachable(roads,start,allowed,finish,avoid_id)
 if not previous.has(finish) and avoid_id>=0:previous=reachable(roads,start,allowed,finish)
 if not previous.has(finish):return PackedVector2Array()
 var path=PackedVector2Array()
 var cursor=finish
 while cursor!=-1:
  path.append(roads.points[cursor])
  cursor=previous[cursor]
 path.reverse()
 return path

static func route_batch(roads:Dictionary,queries:Array)->Array:
 var paths=[]
 for query in queries:paths.append(route(roads,query))
 return paths

static func supply_batch(roads:Dictionary,queries:Array)->Array:
 var results=[]
 for query in queries:
  var start=nearest(roads,query.position,query.capital)
  var network=reachable(roads,start,query.allowed)
  var supplied={}
  for zone in query.zones:
   supplied[zone]=zone==query.capital or network.has(nearest(roads,query.zones[zone],zone))
  results.append(supplied)
 return results
