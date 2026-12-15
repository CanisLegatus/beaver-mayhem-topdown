extends RefCounted
## Deterministic service built once per world. No globally simulated buses/trains.
const Roads=preload("res://scripts/world/road_network.gd")
const CHUNK:=800.0
const BUS_SPEED:=420.0
const METRO_SPEED:=730.0
var stops:Array[Dictionary]=[]
var lines:Array[Dictionary]=[]
var _index:Dictionary={}
var _neighbors:Dictionary={}
var _paths:Dictionary={}
var _buckets:Dictionary={}
var _model
var _graph:AStar2D

func setup(model, road_network=null)->void:
 stops.clear();lines.clear();_index.clear();_neighbors.clear();_paths.clear();_buckets.clear()
 _model=model
 if road_network is AStar2D:_graph=road_network
 elif road_network!=null:_graph=road_network.graph
 else:
  var network:=Roads.new()
  network.setup(model);_graph=network.graph
 if _graph==null or _graph.get_point_count()==0:return
 var component:Dictionary=_road_component()
 var choices:Dictionary={}
 var largest:=0
 for id:int in component:
  var info:int=component[id]
  if info<largest:continue
  if info>largest:choices.clear();largest=info
  var p:=_graph.get_point_position(id)
  var zone:String=model.province(Vector2i(p/CHUNK))
  if not model.bases.has(zone):continue
  if not choices.has(zone):choices[zone]=[]
  choices[zone].append(id)
 var count:int=model.province_count
 var bus_grid:Dictionary={}
 for y in range(count):
  for x in range(count):
   var zone:="zone-%d-%d"%[x,y]
   if not choices.has(zone):continue
   var candidates:Array=choices[zone]
   var center:Vector2=model.bases[zone].road_entry
   candidates.sort_custom(func(a:int,b:int)->bool:
    var aa:=_graph.get_point_position(a).distance_squared_to(center)
    var bb:=_graph.get_point_position(b).distance_squared_to(center)
    return a<b if is_equal_approx(aa,bb) else aa<bb)
   for id:int in candidates:
    var road:=_graph.get_point_position(id)
    var point:=_stop_position(id,zone,false)
    if not point.is_finite():continue
    bus_grid[Vector2i(x,y)]=_add_stop("bus",zone,point,road,id)
    break
 var middle:=count/2
 var metro_grid:Dictionary={}
 for cell:Vector2i in bus_grid:
  if cell.x!=middle and cell.y!=middle:continue
  var bus:Dictionary=_index[bus_grid[cell]]
  var point:=_stop_position(bus.road_id,bus.zone,true)
  if not point.is_finite():continue
  metro_grid[cell]=_add_stop("metro",bus.zone,point,bus.road_position,bus.road_id)
 _grid_lines(bus_grid,count,"bus")
 _grid_lines(metro_grid,count,"metro")

func _road_component()->Dictionary:
 var visited:Dictionary={}
 var result:Dictionary={}
 for id:int in _graph.get_point_ids():
  if visited.has(id) or _graph.get_point_connections(id).is_empty():continue
  var queue:Array[int]=[id];var cursor:=0
  visited[id]=true
  while cursor<queue.size():
   var at:=queue[cursor];cursor+=1
   for other:int in _graph.get_point_connections(at):
    if visited.has(other):continue
    queue.append(other);visited[other]=true
  if queue.size()<=result.size():continue
  result.clear()
  for point:int in queue:result[point]=queue.size()
 return result

func _stop_position(id:int,zone:String,metro:bool)->Vector2:
 var road:=_graph.get_point_position(id)
 for other:int in _graph.get_point_connections(id):
  var aim:=road.direction_to(_graph.get_point_position(other))
  if aim==Vector2.ZERO:continue
  var side:=Vector2(-aim.y,aim.x)
  var distance:=166.0 if metro else 103.0
  for sign_value:float in ([-1.0,1.0] if metro else [1.0,-1.0]):
   for n:float in [0.0,24.0,-24.0,48.0,-48.0]:
    var offset:=side*distance*sign_value+aim*n
    var p:=road+offset
    if not _safe(p,zone,metro):continue
    if not _safe(road+offset*.55,zone,false):continue
    if metro and near_stop(p,128.0,"bus").size()>0:continue
    return p
 return road if not metro and _safe(road,zone,false) else Vector2.INF

func _safe(p:Vector2,zone:String,metro:bool)->bool:
 var cell:=Vector2i(p/CHUNK)
 if _model.province(cell)!=zone:return false
 var clearance:=34.0 if metro else 22.0
 var box:=Rect2(p-Vector2.ONE*clearance,Vector2.ONE*clearance*2.0)
 if _model.flooded(box):return false
 for y in range(cell.y-1,cell.y+2):
  for x in range(cell.x-1,cell.x+2):
   var data:Dictionary=_model.chunks.get(Vector2i(x,y),{})
   for b:Dictionary in data.get("buildings",[]):
    if b.rect.grow(10).intersects(box):return false
   for prop:Dictionary in data.get("props",[]):
    var at:Vector2=prop.position
    if at.distance_squared_to(p)<pow(clearance+36.0,2.0):return false
 var base:Dictionary=_model.bases.get(zone,{})
 if not base.is_empty() and (base.rect.grow(14).intersects(box) or base.parking.grow(8).intersects(box)):return false
 return true

func _add_stop(mode:String,zone:String,p:Vector2,road:Vector2,id:int)->String:
 var key:=mode+":"+zone
 var bits:=zone.split("-")
 var name:=("Автобус" if mode=="bus" else "Метро")+" · %s-%s"%[int(bits[1])+1,int(bits[2])+1]
 var stop:Dictionary={"id":key,"mode":mode,"zone":zone,"name":name,"position":p,"road_position":road,"road_id":id}
 _index[key]=stop;stops.append(stop);_neighbors[key]=[]
 var bucket:=Vector2i(p/CHUNK)
 if not _buckets.has(bucket):_buckets[bucket]=[]
 _buckets[bucket].append(stop)
 return key

func _grid_lines(grid:Dictionary,count:int,mode:String)->void:
 for axis:int in [0,1]:
  for fixed in range(count):
   var ids:Array[String]=[]
   for run in range(count):
    var cell:=Vector2i(run,fixed) if axis==0 else Vector2i(fixed,run)
    if grid.has(cell):ids.append(grid[cell])
   if ids.size()<2:continue
   var suffix:=("Г" if axis==0 else "В")+str(fixed+1)
   var label:=("Автобус " if mode=="bus" else "Метро ")+suffix
   lines.append({"id":mode+":"+suffix,"mode":mode,"name":label,"stop_ids":ids})
   for i in range(ids.size()-1):
    var first:=ids[i];var last:=ids[i+1]
    if last not in _neighbors[first]:_neighbors[first].append(last)
    if first not in _neighbors[last]:_neighbors[last].append(first)

func near_stop(p:Vector2,radius:float=85.0,mode:String="")->Dictionary:
 var found:Dictionary={}
 var best:=radius*radius
 var cell:=Vector2i(p/CHUNK)
 var reach:=ceili(radius/CHUNK)
 for x in range(cell.x-reach,cell.x+reach+1):
  for y in range(cell.y-reach,cell.y+reach+1):
   for s:Dictionary in _buckets.get(Vector2i(x,y),[]):
    if not mode.is_empty() and s.mode!=mode:continue
    var d:=p.distance_squared_to(s.position)
    if d>best or (is_equal_approx(d,best) and not found.is_empty() and str(found.id)<str(s.id)):continue
    best=d;found=s
 return found

func stop(id:String)->Dictionary:return _index.get(id,{})

func _traverse(from_id:String,to_id:String="")->Dictionary:
 if not _index.has(from_id):return {}
 var queue:Array[String]=[from_id];var previous:Dictionary={from_id:""};var n:=0
 while n<queue.size():
  var id:=queue[n];n+=1
  if id==to_id:return previous
  for neighbor:String in _neighbors[id]:
   if previous.has(neighbor):continue
   previous[neighbor]=id;queue.append(neighbor)
 return previous

func destinations(from_id:String)->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 for id:String in _traverse(from_id):
  if id!=from_id:result.append(_index[id])
 return result

func _leg(a:Dictionary,b:Dictionary)->PackedVector2Array:
 var key:=str(a.id)+">"+str(b.id)
 if _paths.has(key):return _paths[key]
 var route:=PackedVector2Array()
 if a.mode=="bus":
  route=_graph.get_point_path(a.road_id,b.road_id)
  if route.is_empty():return route
 else:route=PackedVector2Array([a.position,b.position])
 if _paths.size()>=256:_paths.clear()
 _paths[key]=route
 return route

func itinerary(from_id:String,to_id:String)->Dictionary:
 if from_id==to_id or not _index.has(from_id) or not _index.has(to_id):return {}
 var previous:=_traverse(from_id,to_id)
 if not previous.has(to_id):return {}
 var ids:Array[String]=[to_id]
 while ids[0]!=from_id:ids.push_front(previous[ids[0]])
 var a:Dictionary=_index[from_id];var b:Dictionary=_index[to_id]
 var points:=PackedVector2Array()
 for i in range(ids.size()-1):
  var leg:=_leg(_index[ids[i]],_index[ids[i+1]])
  if leg.is_empty():return {}
  for p:Vector2 in leg:
   if points.is_empty() or points[-1]!=p:points.append(p)
 var length:=0.0
 for i in range(points.size()-1):length+=points[i].distance_to(points[i+1])
 var seconds:=clampf(4.0+length/(BUS_SPEED if a.mode=="bus" else METRO_SPEED)+.65*(ids.size()-2),6.0,65.0)
 return {"kind":a.mode,"mode":a.mode,"from":a,"to":b,"seconds":seconds,"points":points,"stop_ids":ids,"exit":b.position,"distance":length}
