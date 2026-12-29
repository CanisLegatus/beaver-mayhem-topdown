extends RefCounted

# These searches only touch the supplied topology and the caller's access policy.
static func nearest(roads:Dictionary,pos:Vector2,zone:String="")->int:
 var best:=-1
 var distance:=INF
 var points:Dictionary=roads.points
 var cells:Dictionary=roads.cells
 var zone_ids:Dictionary=roads.zones
 var filter:=not zone.is_empty()
 var cell:=Vector2i((pos/800.0).floor())
 for y in range(cell.y-1,cell.y+2):
  for x in range(cell.x-1,cell.x+2):
   var key:=Vector2i(x,y)
   if not cells.has(key):continue
   for id:int in cells[key]:
    if filter and zone_ids[id]!=zone:continue
    var d:=pos.distance_squared_to(points[id])
    if d<distance:distance=d;best=id
 if best>=0:return best
 # The zone index contains only linked points, already in the canonical
 # insertion order. An unrestricted fallback uses the original point map
 # order directly (no O(N) array copy solely for iterating its keys).
 if filter:
  for id:int in roads.by_zone.get(zone,[]):
   var d:=pos.distance_squared_to(points[id])
   if d<distance:distance=d;best=id
 else:
  var links:Dictionary=roads.links
  for id:int in points:
   var neighbors=links.get(id)
   if neighbors==null or neighbors.is_empty():continue
   var d:=pos.distance_squared_to(points[id])
   if d<distance:distance=d;best=id
 return best

static func reachable(roads:Dictionary,start:int,allowed:Dictionary,finish:int=-1,avoid:int=-1)->Dictionary:
 if start<0:return {}
 # Keep one FIFO and the original neighbor ordering. Bind the read-only
 # tables once per search, rather than looking them up at every edge.
 var links:Dictionary=roads.links
 var zones:Dictionary=roads.zones
 var restricted:=not allowed.is_empty()
 var queue:Array[int]=[start]
 var prev:Dictionary[int,int]={start:-1}
 var cursor:=0
 while cursor<queue.size():
  var id:int=queue[cursor]
  cursor+=1
  if id==finish:break
  if not links.has(id):continue
  var neighbors:Array=links[id]
  for other:int in neighbors:
   if other==avoid or prev.has(other):continue
   if restricted and not allowed.has(zones.get(other,"frontier")):continue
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
 # The origin itself is seeded even if it is in hostile territory. A
 # different forbidden finish can never be enqueued by the search.
 if start!=finish and not allowed.is_empty() and not allowed.has(roads.zones.get(finish,"frontier")):return PackedVector2Array()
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
