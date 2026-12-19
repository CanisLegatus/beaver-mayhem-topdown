extends RefCounted
## Deterministic service built once per world. No globally simulated buses/trains.
const Belt=preload("res://scripts/transit/metro_belt.gd")
const Orbit=preload("res://scripts/transit/metro_orbit.gd")
const Roads=preload("res://scripts/world/road_network.gd")
const Express=preload("res://scripts/transit/metro_express_spec.gd")
const MetroNames=preload("res://scripts/transit/metro_names.gd")
const CHUNK:=800.0
const BUS_SPEED:=420.0
const METRO_SPEED:=185.0
const METRO_LEG_MIN:=34.0
const METRO_LEG_MAX:=78.0
const STATION_RADIUS:=58.0
# All metro exterior art lies within 90u of its entrance, including the
# illuminated landing and roof frame. Bus platform geometry is unchanged.
const METRO_PAVILION_RADIUS:=90.0
const METRO_SITE_HALF:=66.0
const METRO_WALKING_SEPARATION:=1800.0
const ROAD_EDGE_GAP:=4.0
var stops:Array[Dictionary]=[]
var lines:Array[Dictionary]=[]
var _index:Dictionary={}
var _neighbors:Dictionary={}
var _paths:Dictionary={}
var _buckets:Dictionary={}
var _entry_buckets:Dictionary={}
var _bus_legs:Dictionary={}
var _legacy_road_cells:Dictionary={}
var _near_pavement_cache:Dictionary={}
var _line_index:Dictionary={}
var _bus_lines:Dictionary={}
var _headings:Dictionary={}
var _model
var _graph:AStar2D

func setup(model, road_network=null)->void:
 stops.clear();lines.clear();_index.clear();_neighbors.clear();_paths.clear();_buckets.clear();_entry_buckets.clear()
 _bus_legs.clear();_line_index.clear();_bus_lines.clear();_legacy_road_cells.clear();_near_pavement_cache.clear()
 _headings.clear()
 _model=model
 if road_network is AStar2D:_graph=road_network
 elif road_network!=null:_graph=road_network.bus_graph()
 else:
  var network:=Roads.new()
  network.setup(model);_graph=network.bus_graph()
 if _graph==null or _graph.get_point_count()==0:return
 _index_legacy_roads()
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
   var preference:Dictionary={}
   for candidate:int in candidates:
    preference[candidate]=_platform_rank(candidate,center)
   candidates.sort_custom(func(a:int,b:int)->bool:
    var aa:float=preference[a];var bb:float=preference[b]
    return a<b if is_equal_approx(aa,bb) else aa<bb)
   var selected:=_station_site(candidates,zone,false)
   if not selected.is_empty():
    var id:int=selected.id
    bus_grid[Vector2i(x,y)]=_add_stop("bus",zone,selected.position,_graph.get_point_position(id),id)
 var middle:=count/2
 var metro_grid:=_planned_metro() if model.generation>=9 else {}
 var modern:bool=model.generation>=10
 var planned:=metro_grid.keys()
 var feeder:=Orbit.feeder_site(model.world_seed,middle,planned) if modern else Vector2i(-1,-1)
 for cell:Vector2i in bus_grid:
  if metro_grid.has(cell):continue
  if modern:
   if cell!=feeder and not Orbit.required(cell,middle):continue
  elif cell.x!=middle and cell.y!=middle:continue
  # The metro skips intervening provinces; the bus still serves every province.
  var along:=cell.x if cell.y==middle else cell.y
  if not modern and count>=7 and along!=0 and along!=count-1 and along!=middle and abs(along-middle)%2!=0:continue
  _survey_metro(cell,bus_grid,metro_grid,choices,count,modern)
 var bend:Dictionary={}
 if modern:
  bend=Orbit.corner(metro_grid,middle,model.owners)
  if not bend.is_empty() and bus_grid.has(bend.cell):
   _survey_metro(bend.cell,bus_grid,metro_grid,choices,count,true)
 _grid_lines(bus_grid,count,"bus")
 if modern:
  for row in Orbit.rows(metro_grid,middle,count,planned,self,bend):_link_line(row)
  if model.generation==12:Belt.connect_metro(self,metro_grid,bus_grid,choices,count)
 else:_grid_lines(metro_grid,count,"metro")
 _build_bus_legs()

func _survey_metro(cell:Vector2i,bus_grid:Dictionary,metro_grid:Dictionary,choices:Dictionary,count:int,modern:bool)->void:
 var bus:Dictionary=_index[bus_grid[cell]]
 var candidates:Array=(choices[bus.zone] as Array).duplicate()
 # A separate entrance is not forced onto the one selected bus verge.
 # The wider transport corridor may have a base, water or a lot on that side.
 candidates.erase(bus.road_id);candidates.push_front(bus.road_id)
 var aligned:=PackedVector2Array()
 if count>=7:
  for placed:Vector2i in metro_grid:
   if modern or placed.x==cell.x or placed.y==cell.y:aligned.append(_index[metro_grid[placed]].position)
 var selected:=_station_site(candidates,bus.zone,true,aligned)
 if not selected.is_empty():
  var id:int=selected.id
  metro_grid[cell]=_add_stop("metro",bus.zone,selected.position,_graph.get_point_position(id),id)

func metro_service_card(from_id:String,to_id:String,line_id:String)->Dictionary:
 var row:Dictionary=_line_index.get(line_id,{})
 if line_id.is_empty():
  for lid:String in stop(from_id).get("transfer_lines",[]):
   var card:=metro_service_card(from_id,to_id,lid)
   if not card.is_empty():return card
 if row.is_empty() or not (row.has("circular") or Express.is_express(row)):return {}
 var ids:Array=row.stop_ids
 var a:=ids.find(from_id)
 var b:=ids.find(to_id)
 if a<0 or b<0 or a==b:return {}
 if absi(a-b)!=1 and not (row.get("circular",false) and absi(a-b)==ids.size()-1):return {}
 var path:=_leg(stop(from_id),stop(to_id))
 if path.size()<2:return {}
 var length:=0.0
 for i in range(1,path.size()):length+=path[i].distance_to(path[i-1])
 return Express.leg(from_id,to_id,line_id,length)

func _planned_metro()->Dictionary:
 var result:Dictionary={}
 var districts=_model.get("district_plans")
 if not districts is Dictionary:return result
 var keys:Array=districts.keys()
 keys.sort()
 for zone:String in keys:
  var plan:Dictionary=districts[zone]
  if not _model.bases.has(zone):continue
  var bits:=zone.split("-")
  if bits.size()!=3:continue
  var cell:=Vector2i(int(bits[1]),int(bits[2]))
  var entries=plan.get("transit",[])
  if not entries is Array:continue
  for item in entries:
   if not item is Dictionary or item.get("station_id")!="metro:"+zone:continue
   if not item.get("footprint") is Rect2:continue
   var lot:Rect2=item.footprint
   if not lot.has_area():continue
   var centre:Vector2=item.get("position",lot.get_center())
   var outside:Vector2=item.get("street_entrance",Vector2.INF)
   var road:Vector2=item.get("road_join",Vector2.INF)
   if not centre.is_finite() or not outside.is_finite() or not road.is_finite():continue
   var id:int=item.get("road_id",-1)
   if not _graph.has_point(id):id=_graph.get_closest_point(road)
   var art_cell:=Vector2i((centre/CHUNK).floor())
   var meta:={"street_entrance":outside,"footprint":lot,"faction":str(plan.get("faction",_model.owner_at(art_cell)))}
   if item.get("path") is PackedVector2Array:meta.access_path=item.path
   if item.get("name","") is String and not String(item.get("name","")).is_empty():meta.name=item.name
   result[cell]=_add_stop("metro",zone,centre,road,id,meta)
   break
 return result

func _platform_rank(id:int,center:Vector2)->float:
 var here:=_graph.get_point_position(id)
 var neighbors:=_graph.get_point_connections(id)
 var bonus:=0.0
 if neighbors.size()==2:
  var left:=here.direction_to(_graph.get_point_position(neighbors[0]))
  var right:=here.direction_to(_graph.get_point_position(neighbors[1]))
  if left.dot(right)<-.89:bonus=24000.0
 return here.distance_squared_to(center)-bonus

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

func _index_legacy_roads()->void:
 if _model.generation>=3:return
 for id:int in _graph.get_point_ids():
  var a:=_graph.get_point_position(id)
  for other:int in _graph.get_point_connections(id):
   if id>=other:continue
   var b:=_graph.get_point_position(other)
   var edge:={"a":a,"b":b,"width":192.0}
   var pad:=96.0+METRO_PAVILION_RADIUS+ROAD_EDGE_GAP
   var first:=Vector2i(((a.min(b)-Vector2.ONE*pad)/CHUNK).floor())
   var last:=Vector2i(((a.max(b)+Vector2.ONE*pad)/CHUNK).floor())
   for y in range(first.y,last.y+1):
    for x in range(first.x,last.x+1):
     var bucket:=Vector2i(x,y)
     if not _legacy_road_cells.has(bucket):_legacy_road_cells[bucket]=[]
     _legacy_road_cells[bucket].append(edge)

func station_off_road(p:Vector2,footprint_radius:float=STATION_RADIUS)->bool:
 var cell:=Vector2i((p/CHUNK).floor())
 var edges:Array=[]
 if _model.generation<3:edges=_legacy_road_cells.get(cell,[])
 else:
  if not _near_pavement_cache.has(cell):_near_pavement_cache[cell]=_model.country.nearby_segments(cell)
  edges=_near_pavement_cache[cell]
 for road:Dictionary in edges:
  var nearest:=Geometry2D.get_closest_point_to_segment(p,road.a,road.b)
  var safe:=float(road.width)*.5+footprint_radius+ROAD_EDGE_GAP
  if nearest.distance_squared_to(p)<safe*safe:return false
 return true

func _station_site(candidates:Array,zone:String,metro:bool,aligned:=PackedVector2Array())->Dictionary:
 # Exhaust the established placements before considering the wider survey;
 # no already-valid stop or ordinary route is nudged to a different street.
 for extended:bool in [false,true]:
  if extended and not metro:break
  for id:int in candidates:
   var point:=_stop_position(id,zone,metro,aligned,extended)
   if point.is_finite():return {"id":id,"position":point}
 return {}

func _stop_position(id:int,zone:String,metro:bool,aligned:=PackedVector2Array(),extended:=false)->Vector2:
 var road:=_graph.get_point_position(id)
 for other:int in _graph.get_point_connections(id):
  var aim:=road.direction_to(_graph.get_point_position(other))
  if aim==Vector2.ZERO:continue
  var side:=Vector2(-aim.y,aim.x)
  # The entire footprint sits off the asphalt. Testing every local edge
  # matters at crossings where the second road is perpendicular to the first.
  var distances:Array=[181.0,204.0,230.0,266.0,310.0,354.0,400.0] if metro else [146.0,166.0,192.0,230.0,270.0]
  var along:Array=[0.0,24.0,-24.0,48.0,-48.0]
  if metro:along.append_array([76.0,-76.0,110.0,-110.0,150.0,-150.0])
  if _model.generation<7:
   # Old campaigns have fewer roadside nodes and wider lot exclusion
   # zones. Search farther along that same road for an unobstructed verge.
   if metro:
    distances=[192.0,221.0,254.0,290.0,334.0,380.0,424.0,472.0]
    along.append_array([195.0,-195.0,240.0,-240.0])
   else:
    distances=[171.0,195.0,221.0,254.0,290.0,334.0,380.0]
    along.append_array([76.0,-76.0,110.0,-110.0,150.0,-150.0,195.0,-195.0])
  if extended:
   # Search between graph samples and farther toward the same roadside
   # margin, with the exact same footprint/water/lot/spacing gates.
   distances=[176.0,190.0,213.0,249.0,284.0,324.0,372.0,419.0,478.0,526.0]
   along=[0.0,72.0,-72.0,96.0,-96.0,123.0,-123.0,158.0,-158.0,188.0,-188.0,222.0,-222.0,264.0,-264.0,306.0,-306.0]
  for distance:float in distances:
   for sign_value:float in ([-1.0,1.0] if metro else [1.0,-1.0]):
    for n:float in along:
     var offset:=side*distance*sign_value+aim*n
     var p:=road+offset
     if not station_off_road(p,METRO_PAVILION_RADIUS if metro else STATION_RADIUS):continue
     if not _safe(p,zone,metro,true):continue
     if _model.generation>=7 and not _safe(road+offset*.55,zone,false):continue
     if metro and near_stop(p,METRO_PAVILION_RADIUS+STATION_RADIUS+8.0,"bus").size()>0:continue
     var far_enough:=true
     for station:Vector2 in aligned:
      if station.distance_squared_to(p)<=METRO_WALKING_SEPARATION*METRO_WALKING_SEPARATION:
       far_enough=false;break
     if far_enough:return p
 return Vector2.INF

func _safe(p:Vector2,zone:String,metro:bool,whole_site:=false)->bool:
 var cell:=Vector2i(p/CHUNK)
 if _model.province(cell)!=zone:return false
 var clearance:float=(METRO_SITE_HALF if metro else 49.0) if whole_site else (34.0 if metro else 22.0)
 var box:=Rect2(p-Vector2.ONE*clearance,Vector2.ONE*clearance*2.0)
 if _model.flooded(box):return false
 for y in range(cell.y-1,cell.y+2):
  for x in range(cell.x-1,cell.x+2):
   var data:Dictionary=_model.chunks.get(Vector2i(x,y),{})
   for b:Dictionary in data.get("buildings",[]):
    if b.rect.grow(10).intersects(box):return false
   if _model.any_prop_near(data,p,clearance+36.0):return false
 var base:Dictionary=_model.bases.get(zone,{})
 if not base.is_empty() and (base.rect.grow(14).intersects(box) or base.parking.grow(8).intersects(box)):return false
 return true

func _add_stop(mode:String,zone:String,p:Vector2,road:Vector2,id:int,metadata:Dictionary={})->String:
 var key:=mode+":"+zone
 var bits:=zone.split("-")
 var name:=("Автобус" if mode=="bus" else "Метро")+" · %s-%s"%[int(bits[1])+1,int(bits[2])+1]
 var stop:Dictionary={"id":key,"mode":mode,"zone":zone,"name":name,"position":p,"road_position":road,"road_id":id}
 if mode=="metro":
  stop.faction=_model.owner_at(Vector2i((p/CHUNK).floor()))
  var pa_key:String=MetroNames.key(int(bits[1]),int(bits[2]),_model.province_count)
  if not pa_key.is_empty():
   stop.name=MetroNames.NAMES[pa_key]
   stop["pa_key"]=pa_key
  if _model.generation>=10:
   stop.province=zone
   stop.transfer_lines=[]
   var title:=Orbit.title(Vector2i(int(bits[1]),int(bits[2])),_model.province_count/2)
   if not title.is_empty():stop.name=title
   var towards:=p.direction_to(road)
   var front:=Vector2(signf(towards.x),0.) if absf(towards.x)>absf(towards.y) else Vector2(0.,signf(towards.y))
   stop.street_entrance=p+front*40.
   stop.footprint=Rect2(p-Vector2.ONE*METRO_SITE_HALF,Vector2.ONE*METRO_SITE_HALF*2.)
   stop.access_path=PackedVector2Array([stop.street_entrance,road])
 stop.merge(metadata,true)
 if mode=="metro" and _model.generation>=10:
  var recording:Variant=MetroNames.NAMES.find_key(stop.name)
  if recording!=null:stop.pa_key=recording
 # A named stop is never announced using an unrelated legacy recording.
 if stop.has("pa_key") and str(stop.name)!=MetroNames.NAMES[stop.pa_key]:stop.erase("pa_key")
 _index[key]=stop;stops.append(stop);_neighbors[key]=[]
 var bucket:=Vector2i(p/CHUNK)
 if not _buckets.has(bucket):_buckets[bucket]=[]
 _buckets[bucket].append(stop)
 var entrance:Vector2=stop.get("street_entrance",p)
 var access_bucket:=Vector2i((entrance/CHUNK).floor())
 if not _entry_buckets.has(access_bucket):_entry_buckets[access_bucket]=[]
 _entry_buckets[access_bucket].append(stop)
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
   var row:={"id":mode+":"+suffix,"mode":mode,"name":label,"stop_ids":ids}
   if mode=="bus" and _model.generation==12:
    var side:=Belt.bus_side(axis,fixed,count)
    if side>=0:
     row.id="bus:Д%d"%(side+1);row.name="Автобус "+Belt.CURBS[side];row.belt_side=side
   _link_line(row)

func _link_line(row:Dictionary)->void:
 var ids:Array=row.stop_ids
 lines.append(row)
 if row.mode=="metro":_line_index[row.id]=row
 if row.has("circular"):
  for id:String in ids:_index[id].transfer_lines.append(row.id)
 for i in range(ids.size() if row.get("circular",false) else ids.size()-1):
  var first:String=ids[i];var last:String=ids[(i+1)%ids.size()]
  if last not in _neighbors[first]:_neighbors[first].append(last)
  if first not in _neighbors[last]:_neighbors[last].append(first)

# Route topology and its actual road polylines are built alongside the map.
# Adjacent pieces are shared by all bookings on the same line.
func _build_bus_legs()->void:
 for line:Dictionary in lines:
  if line.mode!="bus":continue
  var ids:Array=line.stop_ids
  var road_graph:=Belt.strip_graph(_graph,_model,line.belt_side) if line.has("belt_side") else _graph
  var run_ok:=true
  for i in range(ids.size()-1):
   var a:Dictionary=_index[ids[i]];var b:Dictionary=_index[ids[i+1]]
   var key:=str(a.id)+">"+str(b.id)
   if not _bus_legs.has(key):
    var route:PackedVector2Array=road_graph.get_point_path(a.road_id,b.road_id)
    if route.is_empty():
     run_ok=false
     break
    _bus_legs[key]=route
    var reversed:=route.duplicate();reversed.reverse()
    _bus_legs[str(b.id)+">"+str(a.id)]=reversed
  if not run_ok:continue
  _line_index[line.id]=line
  for id:String in ids:
   if not _bus_lines.has(id):_bus_lines[id]=[]
   _bus_lines[id].append(line.id)

func bus_choices(from_id:String)->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 for line_id:String in _bus_lines.get(from_id,[]):
  var line:Dictionary=_line_index[line_id]
  var ids:Array=line.stop_ids
  var at:int=ids.find(from_id)
  if at<0:continue
  for dir:int in [-1,1]:
   var terminal:Dictionary=_index[ids.front() if dir<0 else ids.back()]
   var index:=at+dir
   while index>=0 and index<ids.size():
    var stop:Dictionary=_index[ids[index]].duplicate()
    stop["line_id"]=line_id
    stop["line"]=str(line.name).trim_prefix("Автобус ")
    stop["direction"]=str(terminal.name).trim_prefix("Автобус · ")
    stop["summary"]="Остановок: %d"%absi(index-at)
    result.append(stop)
    index+=dir
 return result

func bus_line_count(from_id:String)->int:
 return _bus_lines.get(from_id,[]).size()

func bus_parking_heading(s:Dictionary)->Vector2:
 if _headings.has(s.get("id","")):return _headings[s.id]
 if _graph==null or s.is_empty() or not _graph.has_point(int(s.get("road_id",-1))):return Vector2.RIGHT
 var road:Vector2=s.road_position
 var curb:=road.direction_to(Vector2(s.position))
 var nearest:=Vector2.RIGHT
 var minimum:=2.0
 for n:int in _graph.get_point_connections(s.road_id):
  var direction:=road.direction_to(_graph.get_point_position(n))
  if direction.is_zero_approx():continue
  var score:=absf(direction.dot(curb))-.08*minf(1.0,road.distance_to(_graph.get_point_position(n))/220.0)
  if score<minimum:
   minimum=score;nearest=direction
 if Vector2(-nearest.y,nearest.x).dot(curb)<0.0:nearest=-nearest
 return nearest

func _line_route(from_id:String,to_id:String,line_id:String)->Array[String]:
 var ids:Array[String]=[]
 if not _line_index.has(line_id):return ids
 var all:Array=_line_index[line_id].stop_ids
 var start:=all.find(from_id);var target:=all.find(to_id)
 if start<0 or target<0 or start==target:return ids
 if _line_index[line_id].get("circular",false):
  var forward:=posmod(target-start,all.size())
  var step:=1 if forward*2<=all.size() else -1
  for i in range(mini(forward,all.size()-forward)+1):ids.append(all[posmod(start+i*step,all.size())])
  return ids
 var direction:=signi(target-start)
 for i in range(start,target+direction,direction):ids.append(all[i])
 return ids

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

func near_entry(p:Vector2,radius:float=85.0,mode:String="")->Dictionary:
 var found:Dictionary={}
 var best:=radius*radius
 var cell:=Vector2i((p/CHUNK).floor())
 var reach:=ceili(radius/CHUNK)
 for x in range(cell.x-reach,cell.x+reach+1):
  for y in range(cell.y-reach,cell.y+reach+1):
   for s:Dictionary in _entry_buckets.get(Vector2i(x,y),[]):
    if not mode.is_empty() and s.mode!=mode:continue
    var d:=p.distance_squared_to(s.get("street_entrance",s.position))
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
  route=_bus_legs.get(key,PackedVector2Array())
  if route.is_empty():return route
 else:route=PackedVector2Array([a.position,b.position])
 if _paths.size()>=256:_paths.clear()
 _paths[key]=route
 return route

func itinerary(from_id:String,to_id:String,line_id:String="")->Dictionary:
 if from_id==to_id or not _index.has(from_id) or not _index.has(to_id):return {}
 var ids:Array[String]=[]
 if not line_id.is_empty():
  ids=_line_route(from_id,to_id,line_id)
  if ids.is_empty():return {}
 else:
  var previous:=_traverse(from_id,to_id)
  if not previous.has(to_id):return {}
  ids.append(to_id)
  while ids[0]!=from_id:ids.push_front(previous[ids[0]])
 var a:Dictionary=_index[from_id];var b:Dictionary=_index[to_id]
 var points:=PackedVector2Array()
 # A coordinate can recur later on the route; preserve chronological stop occurrences.
 var stop_point_indexes:Array[int]=[0]
 var leg_seconds:Array[float]=[]
 var service_cards:Array[Dictionary]=[]
 for i in range(ids.size()-1):
  var leg:=_leg(_index[ids[i]],_index[ids[i+1]])
  if leg.is_empty():return {}
  if a.mode=="metro":
   var card:=metro_service_card(ids[i],ids[i+1],line_id)
   if card.is_empty():leg_seconds.append(clampf(12.0+leg[0].distance_to(leg[-1])/METRO_SPEED,METRO_LEG_MIN,METRO_LEG_MAX))
   else:
    service_cards.append(card)
    leg_seconds.append(card.seconds)
  for p:Vector2 in leg:
   if points.is_empty() or points[-1]!=p:points.append(p)
  if points.size()-1<=stop_point_indexes[-1]:return {}
  stop_point_indexes.append(points.size()-1)
 var length:=0.0
 for i in range(points.size()-1):length+=points[i].distance_to(points[i+1])
 var seconds:=clampf(4.0+length/BUS_SPEED+.65*(ids.size()-2),6.0,65.0)
 if a.mode=="metro":
  seconds=0.0
  for leg_time:float in leg_seconds:seconds+=leg_time
 var trip:={"kind":a.mode,"mode":a.mode,"from":a,"to":b,"seconds":seconds,"leg_seconds":leg_seconds,"line":str(_line_index.get(line_id,{}).get("name","")).trim_prefix("Автобус "),"points":points,"stop_ids":ids,"stop_point_indexes":stop_point_indexes,"exit":b.get("street_entrance",b.position) if b.has("transfer_lines") else b.position,"distance":length}
 if not service_cards.is_empty():trip["service_cards"]=service_cards
 return trip

# Only variant data, not AStar objects or scene nodes, enters the versioned pack.
func dump_static()->Dictionary:
 var headings:={}
 for s in stops:
  if s.mode=="bus":headings[s.id]=bus_parking_heading(s)
 return {"stops":stops,"lines":lines,"legs":_bus_legs,"headings":headings,"valid":_line_index.keys()}

func restore_static(model,data:Dictionary)->void:
 _model=model;_graph=null
 stops.assign(data.stops);lines.assign(data.lines)
 _bus_legs=data.legs;_headings=data.headings
 _index.clear();_neighbors.clear();_buckets.clear();_entry_buckets.clear();_line_index.clear();_bus_lines.clear()
 _legacy_road_cells.clear();_near_pavement_cache.clear();_paths.clear()
 for s in stops:
  _index[s.id]=s;_neighbors[s.id]=[]
  var cell:=Vector2i((Vector2(s.position)/CHUNK).floor())
  if not _buckets.has(cell):_buckets[cell]=[]
  _buckets[cell].append(s)
  cell=Vector2i((Vector2(s.get("street_entrance",s.position))/CHUNK).floor())
  if not _entry_buckets.has(cell):_entry_buckets[cell]=[]
  _entry_buckets[cell].append(s)
 for row in lines:
  var ids:Array=row.stop_ids
  if row.id not in data.valid:continue
  _line_index[row.id]=row
  if row.mode=="bus":
   for id:String in ids:
    if not _bus_lines.has(id):_bus_lines[id]=[]
    _bus_lines[id].append(row.id)
  for i in range(ids.size() if row.get("circular",false) else ids.size()-1):
   var a:String=ids[i];var b:String=ids[(i+1)%ids.size()]
   if b not in _neighbors[a]:_neighbors[a].append(b)
   if a not in _neighbors[b]:_neighbors[b].append(a)
