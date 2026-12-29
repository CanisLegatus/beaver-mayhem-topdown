extends RefCounted
const BATCH_LIMIT=2
const Search=preload("res://scripts/strategy/road_search.gd")
var roads:Dictionary
var batch_jobs=preload("res://scripts/world/background_jobs.gd").new()
var supply_job_topology:Dictionary
var supply_job_queries=[]
var prepared_supply:Dictionary
# At most a pair of route pages for the camp count, with a hard memory cap
# even on very large graphs. Never serialize or serve a stale road policy.
const FRONTIER_ROUTE_SLOTS:=24
const FRONTIER_ROUTE_WAYPOINT_LIMIT:=2048
var frontier_routes:Dictionary[Vector2,Dictionary]={}
var graph=AStar2D.new()
var state
var points={}
var links={}
var point_cells={}
var point_zones={}
var zone_by_point={}
func setup(model,s):
 # Allocate a fresh immutable topology on replacement; in-flight workers keep the old one.
 points={};links={}
 state=weakref(s)
 var network=preload("res://scripts/world/road_network.gd").new();network.setup(model)
 graph=network.graph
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
 frontier_routes.clear()
 point_cells={};point_zones={};zone_by_point={}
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

 # Keep an immutable topology per generation/restore. Existing work can finish
 # against the old object even if the main thread installs another road graph.
 if s.generation==12:
  # No mutable copy of a fixed campaign's 47k-point rail/road skeleton.
  # Capture and jobs mutate strategy/dynamic access, never these five maps.
  roads={"points":points,"links":links,"cells":point_cells,"by_zone":point_zones,"zones":zone_by_point}
 else:
  roads={"points":points.duplicate(),"links":links.duplicate(true),"cells":point_cells.duplicate(true),
   "by_zone":point_zones.duplicate(true),"zones":zone_by_point.duplicate()}
 for table in [roads.links,roads.cells,roads.by_zone]:
  for neighbors in table.values():neighbors.make_read_only()
 for table in roads.values():table.make_read_only()
 roads.make_read_only()

func nearest(pos,zone:String="")->int:return Search.nearest(roads,pos,zone)

# Physical province adjacency only needs connectivity, not a stored path.
# Compute once for the startup topology; policies and real routes still use Search.
func province_components(territories:Dictionary)->Dictionary:
 var components:Dictionary={}
 for id:int in points:
  if components.has(id):continue
  var pending:Array[int]=[id]
  components[id]=id
  var i:=0
  while i<pending.size():
   var at:=pending[i]
   i+=1
   for next:int in links.get(at,[]):
    if components.has(next):continue
    components[next]=id
    pending.append(next)
 var result:Dictionary={}
 for zone:String in territories:
  if zone=="frontier":continue
  var at:int=nearest(territories[zone].control)
  if components.has(at):result[zone]=components[at]
 return result

func allowed_zones(faction:String,allow_target:String="",allow_origin:String="")->Dictionary:
 var allowed={}
 if faction=="":
  allowed.make_read_only()
  return allowed
 var s=state.get_ref()
 # Treaty lookup depends only on the owner (same faction and neutral remain
 # automatic). Read each owner's current permission once per query; there is
 # no cross-tick cache to invalidate on capture, treaty expiry or reload.
 var by_owner:Dictionary[String,bool]={}
 for zone:String in s.territories:
  if zone==allow_target or zone==allow_origin:
   allowed[zone]=true
   continue
  var owner:String=s.territories[zone].owner
  if not by_owner.has(owner):by_owner[owner]=s.access(faction,owner)
  if by_owner[owner]:allowed[zone]=true
 # A restricted policy with no allowed zones still blocks all zone IDs.
 if allowed.is_empty():allowed[""]=true
 allowed.make_read_only()
 return allowed

func reachable(start:int,f:String,allow_target:String="",finish:int=-1,allow_origin:String="",avoid:int=-1)->Dictionary:
 return Search.reachable(roads,start,allowed_zones(f,allow_target,allow_origin),finish,avoid)

func request(from:Vector2,to:Vector2,f:String,allow_target:String="",allow_origin:String="",avoid:Vector2=Vector2.INF)->Dictionary:
 var s=state.get_ref()
 return {"from":from,"to":to,"from_zone":s.key(Vector2i(from/800)) if f!="" else "",
  "to_zone":s.key(Vector2i(to/800)) if f!="" else "","allowed":allowed_zones(f,allow_target,allow_origin),"avoid":avoid}

func route(from:Vector2,to:Vector2,f="",allow_target="",allow_origin="",avoid:Vector2=Vector2.INF)->PackedVector2Array:
 return Search.route(roads,request(from,to,f,allow_target,allow_origin,avoid))

# The fixed world road pack installs every link bidirectionally. A raid HQ
# is much narrower than the wilderness at its camp end: walk hop distances
# from the HQ, then choose the first downhill edge in the original forward
# list. This is the same earliest shortest path a forward FIFO would select.
# Other generations, arbitrary avoid/fallback policies and normal requests
# continue through the canonical search.
func frontier_raid_route(from:Vector2,to:Vector2,faction:String,target:String)->PackedVector2Array:
 var req:=request(from,to,faction,target)
 if state.get_ref().generation!=12 or req.allowed.is_empty():return Search.route(roads,req)
 var cached:Dictionary=frontier_routes.get(from,{})
 if not cached.is_empty() and cached.request==req:return cached.path.duplicate()
 var path:=frontier_raid_path(roads,req)
 if path.size()<=FRONTIER_ROUTE_WAYPOINT_LIMIT:
  if not frontier_routes.has(from) and frontier_routes.size()>=FRONTIER_ROUTE_SLOTS:
   frontier_routes.erase(frontier_routes.keys()[0])
  frontier_routes[from]={"request":req,"path":path.duplicate()}
 return path

static func frontier_raid_path(topology:Dictionary,req:Dictionary)->PackedVector2Array:
 var start:int=Search.nearest(topology,req.from,req.from_zone)
 var finish:int=Search.nearest(topology,req.to,req.to_zone)
 if start<0 or finish<0:return PackedVector2Array()
 var positions:Dictionary=topology.points
 if start==finish:return PackedVector2Array([positions[start]])
 var allowed:Dictionary=req.allowed
 var zones:Dictionary=topology.zones
 if not allowed.has(zones.get(finish,"frontier")):return PackedVector2Array()
 var links_by_node:Dictionary=topology.links
 var distance:Dictionary[int,int]={finish:0}
 var queue:Array[int]=[finish]
 var cursor:=0
 while cursor<queue.size():
  var at:int=queue[cursor]
  cursor+=1
  var depth:int=distance[at]+1
  for neighbor:int in links_by_node[at]:
   if distance.has(neighbor):continue
   # The forward search can leave a forbidden origin, not enter one.
   if neighbor!=start and not allowed.has(zones.get(neighbor,"frontier")):continue
   distance[neighbor]=depth
   if neighbor==start:break
   queue.append(neighbor)
  if distance.has(start):break
 if not distance.has(start):return PackedVector2Array()
 var node:=start
 var remaining:int=distance[node]
 var path:=PackedVector2Array([positions[node]])
 while node!=finish:
  remaining-=1
  var previous_node:=node
  for neighbor:int in links_by_node[node]:
   if distance.get(neighbor,-1)!=remaining:continue
   node=neighbor;path.append(positions[node]);break
  if node==previous_node:return Search.route(topology,req) # Defensive topology fallback.
 return path

func batch_available()->bool:return batch_jobs.tasks.size()<BATCH_LIMIT

func start_routes(key:String,queries:Array)->bool:
 if batch_jobs.tasks.has(key) or not batch_available():return false
 batch_jobs.submit(key,Search.route_batch.bind(roads,queries),true)
 return true

func supply_queries(s)->Array:
 var queries=[]
 var capitals:Dictionary[String,String]={}
 var strength:Dictionary={}
 var owner_zones:Dictionary[String,Dictionary]={}
 for t:Dictionary in s.territories.values():
  var owner:String=t.owner
  if owner not in s.FACTIONS:continue
  if not owner_zones.has(owner):owner_zones[owner]={}
  owner_zones[owner][t.id]=t.control
  var score=t.garrison+s.level(t,"workshop")*5
  if score>strength.get(owner,-1):capitals[owner]=t.id;strength[owner]=score
 # Preserve faction order, and first territory in canonical order on ties.
 for faction:String in s.FACTIONS:
  if not capitals.has(faction):continue
  var capital:String=capitals[faction]
  var zones:Dictionary=owner_zones[faction]
  queries.append({"capital":capital,"position":zones[capital],"zones":zones,"allowed":allowed_zones(faction)})
 return queries

func pump_supply(s,prepare=true,deadline:int=9223372036854775807)->bool:
 if batch_jobs.ready("supply"):
  var supplied=batch_jobs.take("supply")
  if is_same(supply_job_topology,roads):
   prepared_supply={"roads":roads,"queries":supply_job_queries,"supplied":supplied}
 if not prepare or s.accumulator<maxf(0.0,s.tick_interval-2.0) or batch_jobs.tasks.has("supply"):return true
 if Time.get_ticks_usec()>=deadline or not batch_available():return false
 var queries=supply_queries(s)
 if is_same(prepared_supply.get("roads",{}),roads) and prepared_supply.get("queries",[])==queries:return true
 _request_supply(queries)
 return true

func supply_ready(s)->bool:
 # Product simulation must not wait on a worker or fall back to a
 # whole-graph search. Revalidate after strategic movement/ownership.
 pump_supply(s,false)
 var queries:Array=supply_queries(s)
 if is_same(prepared_supply.get("roads",{}),roads) and prepared_supply.get("queries",[])==queries:return true
 _request_supply(queries)
 return false

func _request_supply(queries:Array)->void:
 if batch_jobs.tasks.has("supply") or not batch_available():return
 supply_job_topology=roads
 supply_job_queries=queries
 batch_jobs.submit("supply",Search.supply_batch.bind(roads,queries))

func supply(s):
 var queries=supply_queries(s)
 var values=prepared_supply.supplied if is_same(prepared_supply.get("roads",{}),roads) and prepared_supply.get("queries",[])==queries else Search.supply_batch(roads,queries)
 # Cached topology and query set are immutable; serving a stock tick does
 # not mutate the connectivity result. The next tick still applies its
 # own stock increase/loss and replaces the cache for changed borders.
 prepared_supply={"roads":roads,"queries":queries,"supplied":values}
 for group in values:
  for zone in group:
   var t=s.territories[zone]
   t.supplied=group[zone]
   t.stock=clampf(t.stock+(5 if t.supplied else -8),0,100)

func stop():
 batch_jobs.drain()
 frontier_routes.clear()
 supply_job_topology={}
 supply_job_queries=[]
 prepared_supply.clear()
