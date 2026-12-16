extends RefCounted

const GRID=100
const CHUNK=800
const MAIN=160.0
const BUS_THROUGH=160.0
const LOCAL=88.0
const LANE=68.0
var graph=AStar2D.new()
var cells={}
var segments={}
var grid:AStarGrid2D
var columns=0
var sparse:=false
var solid_mask:=PackedByteArray()
var junctions={}
var preview_point_ids={}
var preview_next_id=0
var main_width=MAIN

func build(model):
 graph.clear();cells.clear();segments.clear();junctions.clear()
 preview_point_ids.clear()
 main_width=176.0 if model.generation>=7 else MAIN
 columns=model.world_size()/GRID
 sparse=model.generation>=11
 if sparse:
  solid_mask.resize(columns*columns)
  solid_mask.fill(0)
 else:
  grid=AStarGrid2D.new()
  grid.region=Rect2i(0,0,columns,columns)
  grid.cell_size=Vector2.ONE*GRID
  grid.offset=Vector2.ONE*GRID*.5
  grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
  grid.update()
 for chunk in model.chunks.values():
  for building in chunk.buildings:avoid(building.rect.grow(98 if model.generation>=7 else 72))
  if chunk.get("district_preview",false):
   for parcel in chunk.get("district_preview_road_exclusion",[]):avoid(parcel)
 for base in model.bases.values():
  avoid(base.rect.grow(45));avoid(base.parking.grow(25))
 for i in range(model.river_points.size()-1):
  if i in model.bridge_segments:continue
  var a=model.river_points[i];var b=model.river_points[i+1]
  avoid(Rect2(a.x,minf(a.y,b.y)-91,205,182+absf(a.y-b.y)))
 var anchors:Array[Vector2i]=[]
 var initial=snap(model.spawn)
 anchors.append(initial)
 var sites:Array[Vector2i]=[]
 var crossings=[]
 var base_sites={}
 for base in model.bases.values():
  var center=snap(base.road_entry)
  sites.append(center);base_sites[base.id]=center
 for point in model.hamlets:sites.append(snap(point))
 if model.generation>=model.WIDE_FRONTIER_GENERATION:
  for point in model.frontier_sites():sites.append(snap(point))
 for i in model.bridge_segments:
  var center=(model.river_points[i]+model.river_points[i+1])*.5
  var north=snap(center-Vector2(0,170));var south=snap(center+Vector2(0,170))
  sites.append(north);sites.append(south);crossings.append([north,south])
 for step in range(sites.size()):
  var best=INF;var site_index=0;var origin=initial
  for i in range(sites.size()):
   var point=sites[i]
   for known in anchors:
    var distance=point.distance_squared_to(known)
    if distance>=best:continue
    best=distance;site_index=i;origin=known
  var target=sites.pop_at(site_index)
  if connect_sites(origin,target,main_width if step%3!=1 else BUS_THROUGH):anchors.append(target)
 for crossing in crossings:connect_sites(crossing[0],crossing[1],main_width)
 if model.generation>=4:connect_provinces(model,base_sites)
 # Several settled areas get a second through road instead of a tree of dead ends.
 for i in range(anchors.size()):
  if posmod(i+model.world_seed,4)!=0:continue
  var neighbor=find_neighbor(anchors,anchors[i],9.0,34.0)
  if neighbor!=anchors[i]:connect_sites(anchors[i],neighbor,LOCAL)
 var anchor_tiles:Dictionary={}
 if sparse:
  for i in anchors.size():_anchor_insert(anchor_tiles,anchors[i],i)
 for chunk in model.chunks.values():
  for building in chunk.buildings:
   if building.type not in ["tavern","shop","workshop"]:continue
   var entry=snap(Vector2(building.rect.get_center().x,building.rect.end.y+78))
   var near:=_nearest_anchor(anchor_tiles,entry,500) if sparse else find_neighbor(anchors,entry,0,500)
   if connect_sites(near,entry,LANE):
    if sparse:_anchor_insert(anchor_tiles,entry,anchors.size())
    anchors.append(entry)
 for chunk in model.chunks.values():
  for building in chunk.buildings:
   if building.type not in ["cabin","barn","farmhouse","house"] or posmod(building.seed,5)!=0:continue
   var entry=snap(Vector2(building.rect.get_center().x,building.rect.end.y+80))
   var neighbor:=_nearest_anchor(anchor_tiles,entry,7.) if sparse else find_neighbor(anchors,entry,0,7.0)
   if entry!=neighbor:connect_sites(neighbor,entry,LANE)
 if model.generation>=7:ensure_campaign_hubs(model,base_sites,initial)
 _build_district_preview(model)
 grid=null;solid_mask.clear()

func connect_provinces(model,base_sites:Dictionary):
 var span:int=model.province_span/GRID
 var fringe=model.province_offset*CHUNK/GRID
 for y in range(model.province_count):
  for x in range(model.province_count):
   var id="zone-%d-%d"%[x,y]
   for direction in [Vector2i.RIGHT,Vector2i.DOWN]:
    var key=Vector2i(x,y)+direction
    var neighbor="zone-%d-%d"%[key.x,key.y]
    if not base_sites.has(neighbor):continue
    var origin=Vector2i(x*span+fringe,y*span+fringe)
    var size=Vector2i.ONE*span+direction*span
    var suburb=model.owners[id]=="redneck" and model.owners[neighbor]=="redneck"
    if sparse:
     var path:=_window_path(base_sites[id],base_sites[neighbor],Rect2i(origin,size),suburb)
     for i in range(path.size()-1):connect_step(path[i],path[i+1],main_width)
     continue
    var local=AStarGrid2D.new()
    local.region=Rect2i(origin,size)
    local.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER if suburb else AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    local.update()
    for row in range(origin.y,origin.y+size.y):
     for column in range(origin.x,origin.x+size.x):
      var point=Vector2i(column,row)
      if _grid_solid(point):local.set_point_solid(point,true)
    var path=local.get_id_path(base_sites[id],base_sites[neighbor])
    for i in range(path.size()-1):connect_step(path[i],path[i+1],main_width)

func _grid_position(point:Vector2i)->Vector2:
 return Vector2(point)*GRID+Vector2.ONE*GRID*.5

func _grid_solid(point:Vector2i)->bool:
 return solid_mask[point.y*columns+point.x]!=0 if sparse else grid.is_point_solid(point)

func _set_grid_solid(point:Vector2i)->void:
 if sparse:solid_mask[point.y*columns+point.x]=1
 else:grid.set_point_solid(point,true)

func _window_path(a:Vector2i,b:Vector2i,limit:Rect2i,orthogonal:=false)->Array[Vector2i]:
 if not limit.has_point(a) or not limit.has_point(b):return []
 var bounds:=Rect2i(a.min(b),(a-b).abs()+Vector2i.ONE)
 for padding in [12,28,64,128,256]:
  var window:=bounds.grow(padding).intersection(limit)
  var local:=AStarGrid2D.new()
  local.region=window
  local.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER if orthogonal else AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
  local.update()
  for y in range(window.position.y,window.end.y):
   for x in range(window.position.x,window.end.x):
    if solid_mask[y*columns+x]!=0:local.set_point_solid(Vector2i(x,y),true)
  var path:=local.get_id_path(a,b)
  if not path.is_empty():return path
  if window==limit:break
 return []

func _route_path(a:Vector2i,b:Vector2i)->Array[Vector2i]:
 if not sparse:return grid.get_id_path(a,b)
 return _window_path(a,b,Rect2i(Vector2i.ZERO,Vector2i.ONE*columns))

func avoid(rect:Rect2):
 var first=Vector2i((rect.position/GRID).floor()).max(Vector2i.ZERO)
 var last=Vector2i((rect.end/GRID).floor()).min(Vector2i.ONE*(columns-1))
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):
   var point=Vector2i(x,y)
   if rect.has_point(_grid_position(point)):_set_grid_solid(point)

func snap(pos:Vector2)->Vector2i:
 var center=Vector2i((pos/GRID).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*(columns-1))
 if not _grid_solid(center):return center
 for radius in range(1,12):
  var best=INF;var chosen=center
  for y in range(maxi(0,center.y-radius),mini(columns,center.y+radius+1)):
   for x in range(maxi(0,center.x-radius),mini(columns,center.x+radius+1)):
    var point=Vector2i(x,y)
    if _grid_solid(point):continue
    var distance=pos.distance_squared_to(_grid_position(point))
    if distance<best:chosen=point;best=distance
  if best<INF:return chosen
 return center

const ANCHOR_TILE:=32

func _anchor_insert(buckets:Dictionary,point:Vector2i,order:int)->void:
 var key:=point/ANCHOR_TILE
 if not buckets.has(key):buckets[key]=[]
 buckets[key].append([point,order])

func _nearest_anchor(buckets:Dictionary,point:Vector2i,maximum:int)->Vector2i:
 var key:=point/ANCHOR_TILE
 var stop:=ceili(float(maximum)/ANCHOR_TILE)+1
 var best:=maximum*maximum
 var order:=2147483647
 var answer:=point
 for layer in range(stop+1):
  for y in range(-layer,layer+1):
   for x in range(-layer,layer+1):
    if maxi(absi(x),absi(y))!=layer:continue
    for anchor in buckets.get(key+Vector2i(x,y),[]):
     var distance:=int(point.distance_squared_to(anchor[0]))
     if distance<best or (distance==best and distance<maximum*maximum and int(anchor[1])<order):
      best=distance;order=anchor[1];answer=anchor[0]
  # Any point outside the scanned square is at least this far away.
  var low:Vector2i=(key-Vector2i.ONE*layer)*ANCHOR_TILE
  var high:Vector2i=(key+Vector2i.ONE*(layer+1))*ANCHOR_TILE
  var unseen:=mini(mini(point.x-low.x+1,point.y-low.y+1),mini(high.x-point.x,high.y-point.y))
  if unseen*unseen>best:break
 return answer

func find_neighbor(anchors:Array[Vector2i],origin:Vector2i,minimum:float,maximum:float)->Vector2i:
 var answer=origin
 var best=maximum*maximum
 for point in anchors:
  var distance=point.distance_squared_to(origin)
  if distance<minimum*minimum or distance>=best:continue
  answer=point;best=distance
 return answer

func connect_sites(a:Vector2i,b:Vector2i,width:float)->bool:
 var path=_route_path(a,b)
 if path.is_empty():return false
 for i in range(path.size()-1):connect_step(path[i],path[i+1],width)
 return true

func connect_step(a:Vector2i,b:Vector2i,width:float):
 var first=a.y*columns+a.x
 var second=b.y*columns+b.x
 if not graph.has_point(first):graph.add_point(first,_grid_position(a))
 if not graph.has_point(second):graph.add_point(second,_grid_position(b))
 if main_width>MAIN:
  preview_point_ids[_preview_key(graph.get_point_position(first))]=first
  preview_point_ids[_preview_key(graph.get_point_position(second))]=second
 var key=Vector2i(mini(first,second),maxi(first,second))
 for id in [first,second]:
  var pos=graph.get_point_position(id)
  var cell=Vector2i((pos/CHUNK).floor())
  if not junctions.has(cell):junctions[cell]={}
  junctions[cell][pos]=maxf(width,junctions[cell].get(pos,0.0))
 if segments.has(key):
  segments[key].width=maxf(width,segments[key].width)
  return
 graph.connect_points(first,second)
 var segment={"a":graph.get_point_position(first),"b":graph.get_point_position(second),"width":width}
 segments[key]=segment
 var center:Vector2=(segment.a+segment.b)*.5
 var chunk=Vector2i((center/CHUNK).floor())
 if not cells.has(chunk):cells[chunk]=[]
 cells[chunk].append(segment)

func nearby_segments(chunk:Vector2i)->Array:
 var result=[]
 for y in range(chunk.y-1,chunk.y+2):
  for x in range(chunk.x-1,chunk.x+2):result.append_array(cells.get(Vector2i(x,y),[]))
 return result

func blocks_prop(pos:Vector2,roads:Array)->bool:
 for road in roads:
  var nearest=Geometry2D.get_closest_point_to_segment(pos,road.a,road.b)
  var radius:float=maxf(85.0,road.width*.5+30)
  if nearest.distance_squared_to(pos)<radius*radius:return true
 return false

# A local opt-in adapter. Existing IDs and decisions outside the showcase
# stay untouched; exact driveway entries and intersections get new point IDs.
func _build_district_preview(model):
 var active={}
 for cell in model.chunks:
  if model.chunks[cell].get("district_preview",false):active[cell]=true
 if active.is_empty():return
 preview_next_id=columns*columns
 for id in graph.get_point_ids():
  preview_point_ids[_preview_key(graph.get_point_position(id))]=id
 for cell in active:
  for route in model.chunks[cell].get("district_preview_roads",[]):
   var points=route.points
   for i in range(points.size()-1):
    var start:Vector2=points[i]
    var finish:Vector2=points[i+1]
    var steps=maxi(1,ceili(start.distance_to(finish)/180.0))
    for step in range(steps):
     _preview_add_edge(_preview_point(start.lerp(finish,float(step)/steps)),_preview_point(start.lerp(finish,float(step+1)/steps)),route.get("width",LOCAL),true)
 for base in model.bases.values():
  if not base.get("district_preview",false):continue
  var entry:Vector2=base.road_entry
  var nearest=INF
  var approach=Vector2.INF
  var bridge_to=Vector2.INF
  for candidate in nearby_segments(base.cell):
   var point=Geometry2D.get_closest_point_to_segment(entry,candidate.a,candidate.b)
   var distance=point.distance_squared_to(entry)
   if distance<nearest and _preview_clear_approach(model,entry,point):
    nearest=distance;approach=point;bridge_to=candidate.a
  if approach.is_finite():
   _preview_add_edge(_preview_point(entry),_preview_point(approach if nearest>0.0001 else bridge_to),MAIN,true)
 _preview_planarize(active)
 var live=graph.get_closest_point(model.spawn)
 for cell in active:
  if model.chunks[cell].get("district_theme","") not in ["beaver","neutral","outcast"]:continue
  var origin=Vector2(cell)*CHUNK
  var ports:Array=model.chunks[cell].get("district_join_ports",[Vector2(800,386),Vector2(0,456),Vector2(515,800),Vector2(475,0),Vector2(385,425)])
  for port in ports:
   var entry=origin+port
   var entry_id=_preview_point(entry)
   if not graph.get_id_path(live,entry_id).is_empty():break
   var start=snap(entry)
   var start_pos=_grid_position(start)
   if not _preview_clear_approach(model,entry,start_pos):continue
   var targets=Array(graph.get_point_ids()).filter(func(id):return id<columns*columns and entry.distance_squared_to(graph.get_point_position(id))<1800.0*1800.0)
   targets.sort_custom(func(a,b):return entry.distance_squared_to(graph.get_point_position(a))<entry.distance_squared_to(graph.get_point_position(b)))
   for id in targets:
    if graph.get_id_path(live,id).is_empty():continue
    var path:=PackedVector2Array()
    for id_point:Vector2i in _route_path(start,Vector2i(id%columns,id/columns)):path.append(_grid_position(id_point))
    if path.is_empty():continue
    var prior=entry_id
    for point in path:
     var next=_preview_point(point)
     _preview_add_edge(prior,next,LANE,true)
     prior=next
    break
   if not graph.get_id_path(live,entry_id).is_empty():break
 _preview_planarize(active)
 _preview_reindex()

func _preview_clear_approach(model,a:Vector2,b:Vector2)->bool:
 # Check clearance along the short exact join, rather than snapping vehicles
 # to an arbitrary point on the grid (which may be behind a building).
 var reach=Rect2(a,Vector2.ZERO).expand(b).grow(43)
 if model.flooded(reach):return false
 var first=Vector2i((reach.position/CHUNK).floor())
 var last=Vector2i((reach.end/CHUNK).floor())
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):
   var chunk=model.chunks.get(Vector2i(x,y),{})
   for building in chunk.get("buildings",[]):
    if reach.intersects(building.rect.grow(12)):return false
 return true

func _preview_key(point:Vector2)->Vector2i:return Vector2i((point*100.0).round())
func _preview_point(point:Vector2)->int:
 var key=_preview_key(point)
 if preview_point_ids.has(key):return preview_point_ids[key]
 var id=preview_next_id
 preview_next_id+=1
 graph.add_point(id,Vector2(key)/100.0)
 preview_point_ids[key]=id
 return id

func _preview_add_edge(first:int,second:int,width:float,custom=false):
 if first==second:return
 var key=Vector2i(mini(first,second),maxi(first,second))
 if segments.has(key):
  segments[key].width=maxf(width,segments[key].width)
  if custom:segments[key]["preview_edge"]=true
  return
 graph.connect_points(first,second)
 var edge={"a":graph.get_point_position(first),"b":graph.get_point_position(second),"width":width}
 if custom:edge["preview_edge"]=true
 segments[key]=edge
 var center:Vector2=(edge.a+edge.b)*.5
 var cell=Vector2i((center/CHUNK).floor())
 if not cells.has(cell):cells[cell]=[]
 cells[cell].append(edge)

func _preview_planarize(active:Dictionary):
 var buckets={}
 var nearby={}
 for cell in active:
  for y in range(cell.y-1,cell.y+2):
   for x in range(cell.x-1,cell.x+2):nearby[Vector2i(x,y)]=true
 for key in segments:
  var edge=segments[key]
  var cell=Vector2i((((edge.a+edge.b)*.5)/CHUNK).floor())
  if not nearby.has(cell):continue
  if not buckets.has(cell):buckets[cell]=[]
  buckets[cell].append(key)
 var cuts={}
 for cell in buckets:
  for key in buckets[cell]:
   var first=segments[key]
   if not active.has(cell) and not first.get("preview_edge",false) and not active.has(Vector2i((first.a/CHUNK).floor())) and not active.has(Vector2i((first.b/CHUNK).floor())):continue
   var bounds=Rect2(first.a,Vector2.ZERO).expand(first.b).grow(.05)
   for y in range(cell.y-1,cell.y+2):
    for x in range(cell.x-1,cell.x+2):
     for other in buckets.get(Vector2i(x,y),[]):
      if other==key:continue
      var second=segments[other]
      if not bounds.intersects(Rect2(second.a,Vector2.ZERO).expand(second.b).grow(.05)):continue
      var crossing=Geometry2D.segment_intersects_segment(first.a,first.b,second.a,second.b)
      if crossing!=null:
       if active.has(Vector2i((crossing/CHUNK).floor())) or first.get("preview_edge",false) or second.get("preview_edge",false):
        _preview_cut(cuts,key,first,crossing)
        _preview_cut(cuts,other,second,crossing)
      # Godot does not return collinear intersections; split overlaps and
      # endpoint touches by projecting each end on the other centerline.
      for p in [first.a,first.b]:
       if bounds.has_point(p) and _preview_on_edge(second,p):_preview_cut(cuts,other,second,p)
      for p in [second.a,second.b]:
       if bounds.has_point(p) and _preview_on_edge(first,p):_preview_cut(cuts,key,first,p)
 for key in cuts:
  var edge=segments[key]
  var joins=cuts[key].values()
  joins.append_array([edge.a,edge.b])
  joins.sort_custom(func(a,b):return edge.a.distance_squared_to(a)<edge.a.distance_squared_to(b))
  graph.disconnect_points(key.x,key.y)
  segments.erase(key)
  for i in range(joins.size()-1):
   _preview_add_edge(_preview_point(joins[i]),_preview_point(joins[i+1]),edge.width,edge.get("preview_edge",false))

func _preview_on_edge(edge:Dictionary,point:Vector2)->bool:
 return Geometry2D.get_closest_point_to_segment(point,edge.a,edge.b).distance_squared_to(point)<.0001

func _preview_cut(cuts:Dictionary,key:Vector2i,edge:Dictionary,point:Vector2):
 if _preview_key(point)==_preview_key(edge.a) or _preview_key(point)==_preview_key(edge.b):return
 if not cuts.has(key):cuts[key]={}
 cuts[key][_preview_key(point)]=point

func _preview_reindex():
 cells.clear();junctions.clear()
 for edge in segments.values():
  var cell=Vector2i((((edge.a+edge.b)*.5)/CHUNK).floor())
  if not cells.has(cell):cells[cell]=[]
  cells[cell].append(edge)
  for point in [edge.a,edge.b]:
   var corner=Vector2i((point/CHUNK).floor())
   if not junctions.has(corner):junctions[corner]={}
   junctions[corner][point]=maxf(edge.width,junctions[corner].get(point,0.0))

func ensure_campaign_hubs(model,base_sites:Dictionary,initial:Vector2i):
 var root_id=initial.y*columns+initial.x
 if not graph.has_point(root_id):graph.add_point(root_id,_grid_position(initial))
 preview_next_id=columns*columns
 for id in graph.get_point_ids():preview_point_ids[_preview_key(graph.get_point_position(id))]=id
 for key in base_sites:
  var target:Vector2i=base_sites[key]
  var id=target.y*columns+target.x
  if not graph.has_point(id) or graph.get_id_path(root_id,id).is_empty():
   connect_sites(initial,target,main_width)
  var base:Dictionary=model.bases[key]
  var entry:Vector2=base.road_entry
  if graph.has_point(id) and not graph.get_id_path(root_id,id).is_empty() and _preview_clear_approach(model,entry,graph.get_point_position(id)):
   preview_point_ids[_preview_key(graph.get_point_position(id))]=id
   _preview_add_edge(_preview_point(entry),id,LOCAL,true)
  else:repair_campaign_driveway(model,entry,root_id)

func repair_campaign_driveway(model,entry:Vector2,root_id:int):
 # The 100-unit backbone grid can miss driveways bracketed by buildings.
 # Fill in the approach with a finer, clearance-aware local path instead
 # of moving the HQ or drawing a decorative connecting line.
 var step=40.0
 var radius=1180.0
 var bound=Rect2(entry-Vector2.ONE*radius,Vector2.ONE*radius*2.0)
 var first=Vector2i((bound.position/step).floor()).max(Vector2i.ZERO)
 var last=Vector2i((bound.end/step).ceil()).min(Vector2i.ONE*int(model.world_size()/step)-Vector2i.ONE)
 var fine=AStarGrid2D.new()
 fine.region=Rect2i(first,last-first+Vector2i.ONE)
 fine.cell_size=Vector2.ONE*step;fine.offset=Vector2.ONE*step*.5
 fine.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
 fine.update()
 var boxes=[]
 var from_cell=Vector2i((bound.position/CHUNK).floor()).max(Vector2i.ZERO)
 var to_cell=Vector2i((bound.end/CHUNK).floor()).min(Vector2i.ONE*(model.chunk_count-1))
 for y in range(from_cell.y,to_cell.y+1):
  for x in range(from_cell.x,to_cell.x+1):
   var cell=Vector2i(x,y)
   for b in model.chunks[cell].buildings:boxes.append(b.rect.grow(47))
 for other in model.bases.values():
  if bound.intersects(other.rect):boxes.append(other.rect.grow(48))
 for i in range(model.river_points.size()-1):
  if i in model.bridge_segments:continue
  var a=model.river_points[i];var b=model.river_points[i+1]
  var wet=Rect2(a.x,minf(a.y,b.y)-55,205,110+absf(a.y-b.y)).grow(43)
  if bound.intersects(wet):boxes.append(wet)
 for box in boxes:
  var left=Vector2i((box.position/step-Vector2.ONE*.5).ceil()).max(first)
  var right=Vector2i((box.end/step-Vector2.ONE*.5).floor()).min(last)
  if left.x<=right.x and left.y<=right.y:fine.fill_solid_region(Rect2i(left,right-left+Vector2i.ONE),true)
 var entrance=Vector2i((entry/step).floor())
 var sources=[]
 for dy in range(-2,3):
  for dx in range(-2,3):
   var key=entrance+Vector2i(dx,dy)
   if not fine.is_in_boundsv(key) or fine.is_point_solid(key):continue
   var point=fine.get_point_position(key)
   if _preview_clear_approach(model,entry,point):sources.append(key)
 sources.sort_custom(func(a,b):return fine.get_point_position(a).distance_squared_to(entry)<fine.get_point_position(b).distance_squared_to(entry))
 if sources.is_empty():return
 var targets=[]
 for id in graph.get_point_ids():
  var node=graph.get_point_position(id)
  if bound.has_point(node):targets.append(id)
 targets.sort_custom(func(a,b):return graph.get_point_position(a).distance_squared_to(entry)<graph.get_point_position(b).distance_squared_to(entry))
 for id in targets.slice(0,120):
  if graph.get_id_path(root_id,id).is_empty():continue
  var node=graph.get_point_position(id)
  var key=Vector2i((node/step).floor())
  if not fine.is_in_boundsv(key) or fine.is_point_solid(key):continue
  if not _preview_clear_approach(model,node,fine.get_point_position(key)):continue
  for source in sources.slice(0,6):
   var path=fine.get_point_path(source,key)
   if path.is_empty():continue
   path.insert(0,entry);path.append(node)
   var cursor=0
   while cursor<path.size()-1:
    var far=cursor+1
    for j in range(cursor+2,mini(path.size(),cursor+6)):
     if not _preview_clear_approach(model,path[cursor],path[j]):break
     far=j
    _preview_add_edge(_preview_point(path[cursor]),_preview_point(path[far]),LOCAL,true)
    cursor=far
   return

func road_width_for(a:Vector2,b:Vector2)->float:
 var first:int=preview_point_ids.get(_preview_key(a),-1)
 var next:int=preview_point_ids.get(_preview_key(b),-1)
 if first<0 or next<0:return 0.0
 var key=Vector2i(mini(first,next),maxi(first,next))
 return segments.get(key,{}).get("width",0.0)

func sculpt_campaign_streets(model):
 # Round actual turns, not arbitrary 100-unit straight segments. Remove
 # the right-angle vertex only at a degree-two road junction; all other
 # graph attachments and traffic lane widths stay intact.
 var visited={}
 for spec in model.campaign_districts.values():
  var cell:Vector2i=spec.cell
  var rng=RandomNumberGenerator.new()
  rng.seed=model.cell_seed(cell,876)
  var local=[]
  var inset=Rect2(Vector2(cell)*CHUNK+Vector2.ONE*55,Vector2.ONE*(CHUNK-110))
  for edge in cells.get(cell,[]):
   for corner in [edge.a,edge.b]:
    if inset.has_point(corner) and corner not in local:local.append(corner)
  var changed=0
  while not local.is_empty() and changed<5:
   var p:Vector2=local.pop_at(rng.randi_range(0,local.size()-1))
   var turn:int=preview_point_ids.get(_preview_key(p),-1)
   if turn<0 or visited.has(turn) or not graph.has_point(turn):continue
   var links=graph.get_point_connections(turn)
   if links.size()!=2 or visited.has(links[0]) or visited.has(links[1]):continue
   var start=graph.get_point_position(links[0])
   var finish=graph.get_point_position(links[1])
   if not inset.grow(50).has_point(start) or not inset.grow(50).has_point(finish):continue
   var in_dir=(p-start).normalized()
   var out_dir=(finish-p).normalized()
   var angle=in_dir.dot(out_dir)
   if angle<-.12 or angle>.94 or start.distance_to(p)<65 or finish.distance_to(p)<65:continue
   var ka=Vector2i(mini(turn,links[0]),maxi(turn,links[0]))
   var kb=Vector2i(mini(turn,links[1]),maxi(turn,links[1]))
   if not segments.has(ka) or not segments.has(kb):continue
   var ea=segments[ka];var eb=segments[kb]
   if absf(ea.width-eb.width)>18 or ea.get("preview_edge",false) or eb.get("preview_edge",false):continue
   var width=minf(ea.width,eb.width)
   var trim=minf(51.0,minf(start.distance_to(p),finish.distance_to(p))*.62)
   var enter=p-in_dir*trim
   var leave=p+out_dir*trim
   var nodes=PackedVector2Array([start,enter])
   for j in range(1,6):
    var t=float(j)/6.0
    nodes.append(enter.lerp(p,t).lerp(p.lerp(leave,t),t))
   nodes.append(leave);nodes.append(finish)
   if not campaign_curve_clear(model,cell,nodes,ea,eb,width):continue
   graph.remove_point(turn);preview_point_ids.erase(_preview_key(p))
   segments.erase(ka);segments.erase(kb)
   for j in range(1,nodes.size()):
    var u=_preview_point(nodes[j-1]);var v=_preview_point(nodes[j])
    _preview_add_edge(u,v,width,true)
    segments[Vector2i(mini(u,v),maxi(u,v))]["district_curve"]=true
   for id in links:visited[id]=true
   changed+=1
 _preview_reindex()

func campaign_curve_clear(model,cell:Vector2i,points:PackedVector2Array,ea:Dictionary,eb:Dictionary,width:float)->bool:
 var chooser=preload("res://scripts/world/campaign_districts.gd")
 var roads=nearby_segments(cell)
 for i in range(2,points.size()-1):
  var a=points[i-1]
  var b=points[i]
  var box=Rect2(a,Vector2.ZERO).expand(b).grow(width*.5+14)
  if model.flooded(box):return false
  for building in model.chunks[cell].buildings:
   if chooser.collision_with_route(building.rect,{"a":a,"b":b},width*.5+14):return false
  for edge in roads:
   if is_same(edge,ea) or is_same(edge,eb):continue
   var crossing=Geometry2D.segment_intersects_segment(a,b,edge.a,edge.b)
   if crossing!=null and crossing.distance_squared_to(points[0])>1.0 and crossing.distance_squared_to(points[-1])>1.0:return false
 return true

func grow_neighborhood_network(model):
 var planned={}
 for spec in model.campaign_districts.values():planned[spec.cell]=true
 var selected=planned.keys()
 # Rural shortcuts are considerably rarer than residential side streets.
 for cell in model.chunks:
  if planned.has(cell) or cells.get(cell,[]).size()<5:continue
  if posmod(model.cell_seed(cell,930),13 if model.chunks[cell].biome=="forest" else 9)==0:selected.append(cell)
 for cell in selected:
  var rng=RandomNumberGenerator.new()
  rng.seed=model.cell_seed(cell,2981)
  var limit=2 if planned.has(cell) else 1
  var added=0
  var o=Vector2(cell)*800
  var inner=Rect2(o+Vector2.ONE*57,Vector2.ONE*686)
  var nodes=[]
  var existing=nearby_segments(cell)
  for edge in existing:
   for point in [edge.a,edge.b]:
    if not inner.grow(34).has_point(point) or point in nodes:continue
    nodes.append(point)
  if nodes.size()<2:continue
  var want_loop=planned.has(cell) and rng.randf()<.82
  var attempts=45 if planned.has(cell) else 22
  for i in attempts:
   if added>=limit:break
   var yard=o+Vector2(rng.randf_range(92,708),rng.randf_range(92,708))
   var near=nearest_road(yard,existing)
   if near<111 or near>381:continue
   var anchors=nodes.duplicate()
   anchors.sort_custom(func(a,b):return yard.distance_squared_to(a)<yard.distance_squared_to(b))
   var width=88.0 if planned.has(cell) else 76.0
   var settled=false
   for entry in anchors.slice(0,5):
    if entry.distance_to(yard)>430:continue
    var turns=[]
    if want_loop:
     for dest in anchors.slice(0,15):
      if entry.distance_to(dest)<188 or yard.distance_to(dest)>460:continue
      if (entry-yard).normalized().dot((dest-yard).normalized())>.35:continue
      turns.append(dest)
    # First try two entries; if land is tight, a few end as driveable courts.
    if not want_loop or i>27:turns.append(Vector2.INF)
    for endpoint in turns:
     var pivots:Array=[entry,yard]
     if endpoint.is_finite():pivots.append(endpoint)
     else:
      var side=(yard-entry).normalized().orthogonal()
      pivots.insert(1,entry.lerp(yard,.57)+side*rng.randf_range(-32.0,32.0))
     var route=preload("res://scripts/world/beaver_dam_preview.gd").lane(Vector2.ZERO,pivots,width).points
     if not valid_neighborhood_road(model,cell,route,width,existing):continue
     place_neighborhood_road(route,width,"loop" if endpoint.is_finite() else "court" if planned.has(cell) else "trail")
     added+=1;settled=true
     existing=nearby_segments(cell);want_loop=false
     break
    if settled:break
 _preview_reindex()

func nearest_road(at:Vector2,roads:Array)->float:
 var distance=INF
 for edge in roads:distance=minf(distance,Geometry2D.get_closest_point_to_segment(at,edge.a,edge.b).distance_to(at))
 return distance

func valid_neighborhood_road(model,cell:Vector2i,route:PackedVector2Array,width:float,existing:Array)->bool:
 var place=preload("res://scripts/world/campaign_districts.gd")
 var o=Vector2(cell)*800
 var local=Rect2(o+Vector2.ONE*25,Vector2.ONE*750)
 var buildings:Array=model.chunks[cell].buildings
 var base:Dictionary=model.bases.get(model.province(cell),{})
 for i in range(1,route.size()):
  var a=route[i-1]
  var b=route[i]
  var bounds=Rect2(a,Vector2.ZERO).expand(b).grow(width*.5+8.0)
  if not local.encloses(bounds) or model.flooded(bounds):return false
  if not base.is_empty() and base.cell==cell and (bounds.intersects(base.parking.grow(20)) or bounds.intersects(base.rect.grow(16)) or bounds.intersects(base.driveway.grow(16))):return false
  for building in buildings:
   if place.collision_with_route(building.rect,{"a":a,"b":b},width*.5+17.0):return false
   if bounds.intersects(place.entrance_apron(building).grow(-7)):return false
  for edge in existing:
   var crossing=Geometry2D.segment_intersects_segment(a,b,edge.a,edge.b)
   if crossing!=null and crossing.distance_squared_to(route[0])>1 and crossing.distance_squared_to(route[-1])>1:return false
   # By the time the new road leaves its junction, it must be visibly
   # separate, not a second nearly parallel centerline under the same paint.
   var mid=a.lerp(b,.5)
   if mid.distance_to(route[0])>112 and mid.distance_to(route[-1])>69:
    if Geometry2D.get_closest_point_to_segment(mid,edge.a,edge.b).distance_to(mid)<width*.5+edge.width*.5-6:return false
 return true

func place_neighborhood_road(route:PackedVector2Array,width:float,kind:String):
 for i in range(1,route.size()):
  var u=_preview_point(route[i-1]);var v=_preview_point(route[i])
  _preview_add_edge(u,v,width,true)
  var id=Vector2i(mini(u,v),maxi(u,v))
  if segments.has(id):segments[id]["street_kind"]=kind

func district_road_fraction(cell:Vector2i,extra:=PackedVector2Array(),width:=0.)->float:
 # Coarse union, not length*width: junctions are not counted two times.
 var origin:=Vector2(cell)*CHUNK
 var local:=Rect2(origin,Vector2.ONE*CHUNK)
 var roads=nearby_segments(cell).filter(func(r):return Rect2(Vector2(r.a).min(r.b),Vector2(r.a).max(r.b)-Vector2(r.a).min(r.b)).grow(r.width*.5).intersects(local))
 var owned:=0
 for row in 16:
  for col in 16:
   var sample:=origin+Vector2(25.+col*50.,25.+row*50.)
   var found:=false
   for r:Dictionary in roads:
    if Geometry2D.get_closest_point_to_segment(sample,r.a,r.b).distance_squared_to(sample)<=pow(r.width*.5,2.):
     found=true;break
   if not found:
    for j in range(1,extra.size()):
     if Geometry2D.get_closest_point_to_segment(sample,extra[j-1],extra[j]).distance_squared_to(sample)<=pow(width*.5,2.):
      found=true;break
   owned+=int(found)
 return float(owned)/256.

func add_profile_streets(model,plans:Dictionary,protected:Dictionary)->Dictionary:
 var applied={}
 var ordered:=plans.keys()
 ordered.sort()
 for zone:String in ordered:
  if protected.has(zone):continue
  var p:Dictionary=plans[zone]
  var width:float=p.street_width
  var core:Vector2i=model.bases[zone].cell
  var center:Vector2=Vector2(core)*CHUNK+Vector2.ONE*400.
  var allowed=[]
  for offset in [Vector2i.ZERO,Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]:
   var cell:Vector2i=core+offset
   if model.chunks.has(cell) and model.province(cell)==zone:allowed.append(cell)
  allowed.sort_custom(func(a,b):return model.cell_seed(a,p.template_id.hash()%271)<model.cell_seed(b,p.template_id.hash()%271))
  var result={}
  for cell:Vector2i in allowed:
   var local=nearby_segments(cell)
   var o:=Vector2(cell)*CHUNK
   var inner:=Rect2(o+Vector2.ONE*105.,Vector2.ONE*590.)
   var sources=[]
   var seen={}
   for edge:Dictionary in local:
    if edge.width<68. or Vector2(edge.a).distance_to(edge.b)<18.:continue
    for a:Vector2 in [edge.a,edge.b]:
     if not inner.has_point(a) or seen.has(a):continue
     seen[a]=true
     sources.append({"at":a,"axis":Vector2(edge.a).direction_to(edge.b)})
   if sources.is_empty():continue
   sources.sort_custom(func(a,b):return Vector2(a.at).distance_squared_to(center)<Vector2(b.at).distance_squared_to(center))
   var existing:=district_road_fraction(cell)
   if existing>p.road_fraction_range.y:continue
   for row:Dictionary in sources.slice(0,8):
    var axis:Vector2=row.axis
    var length:=148.+width*.72
    for side:float in [1.,-1.]:
     var normal:=axis.orthogonal()*side
     var end:Vector2=row.at+normal*length
     var points:=PackedVector2Array([row.at,row.at+normal*length*.53,end])
     if p.role in ["suburb","workers","research"]:points.set(2,end+axis*54.)
     elif p.role in ["waterworks","woodland","food"]:points.set(1,row.at+normal*length*.47-axis*31.)
     if not valid_neighborhood_road(model,cell,points,width,local):continue
     var ratio:=district_road_fraction(cell,points,width)
     if ratio>p.road_fraction_range.y:continue
     place_neighborhood_road(points,width,"district_"+str(p.role))
     result={"cell":cell,"path":points,"width":width,"before":existing,"after":ratio,"kind":"district_"+str(p.role)}
     break
    if not result.is_empty():break
   if not result.is_empty():break
  if not result.is_empty():applied[zone]=result
 _preview_reindex()
 return applied
