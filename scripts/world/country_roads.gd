extends RefCounted

const GRID=100
const CHUNK=800
const MAIN=126.0
const LOCAL=88.0
const LANE=68.0
var graph=AStar2D.new()
var cells={}
var segments={}
var grid:AStarGrid2D
var columns=0
var junctions={}
var preview_point_ids={}
var preview_next_id=0

func build(model):
 graph.clear();cells.clear();segments.clear();junctions.clear()
 preview_point_ids.clear()
 columns=model.world_size()/GRID
 grid=AStarGrid2D.new()
 grid.region=Rect2i(0,0,columns,columns)
 grid.cell_size=Vector2.ONE*GRID
 grid.offset=Vector2.ONE*GRID*.5
 grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
 grid.update()
 for chunk in model.chunks.values():
  for building in chunk.buildings:avoid(building.rect.grow(68))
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
  if connect_sites(origin,target,MAIN if step%3!=1 else LOCAL):anchors.append(target)
 for crossing in crossings:connect_sites(crossing[0],crossing[1],MAIN)
 if model.generation>=4:connect_provinces(model,base_sites)
 # Several settled areas get a second through road instead of a tree of dead ends.
 for i in range(anchors.size()):
  if posmod(i+model.world_seed,4)!=0:continue
  var neighbor=find_neighbor(anchors,anchors[i],9.0,34.0)
  if neighbor!=anchors[i]:connect_sites(anchors[i],neighbor,LOCAL)
 for chunk in model.chunks.values():
  for building in chunk.buildings:
   if building.type not in ["tavern","shop","workshop"]:continue
   var entry=snap(Vector2(building.rect.get_center().x,building.rect.end.y+78))
   var near=find_neighbor(anchors,entry,0,500)
   if connect_sites(near,entry,LANE):anchors.append(entry)
 for chunk in model.chunks.values():
  for building in chunk.buildings:
   if building.type not in ["cabin","barn","farmhouse","house"] or posmod(building.seed,5)!=0:continue
   var entry=snap(Vector2(building.rect.get_center().x,building.rect.end.y+80))
   var neighbor=find_neighbor(anchors,entry,0,7.0)
   if entry!=neighbor:connect_sites(neighbor,entry,LANE)
 _build_district_preview(model)
 grid=null

func connect_provinces(model,base_sites:Dictionary):
 var span=24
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
    var local=AStarGrid2D.new()
    local.region=Rect2i(origin,size)
    var suburb=model.owners[id]=="redneck" and model.owners[neighbor]=="redneck"
    local.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER if suburb else AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    local.update()
    for row in range(origin.y,origin.y+size.y):
     for column in range(origin.x,origin.x+size.x):
      var point=Vector2i(column,row)
      if grid.is_point_solid(point):local.set_point_solid(point,true)
    var path=local.get_id_path(base_sites[id],base_sites[neighbor])
    for i in range(path.size()-1):connect_step(path[i],path[i+1],MAIN)

func avoid(rect:Rect2):
 var first=Vector2i((rect.position/GRID).floor()).max(Vector2i.ZERO)
 var last=Vector2i((rect.end/GRID).floor()).min(Vector2i.ONE*(columns-1))
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):
   var point=Vector2i(x,y)
   if rect.has_point(grid.get_point_position(point)):grid.set_point_solid(point,true)

func snap(pos:Vector2)->Vector2i:
 var center=Vector2i((pos/GRID).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*(columns-1))
 if not grid.is_point_solid(center):return center
 for radius in range(1,12):
  var best=INF;var chosen=center
  for y in range(maxi(0,center.y-radius),mini(columns,center.y+radius+1)):
   for x in range(maxi(0,center.x-radius),mini(columns,center.x+radius+1)):
    var point=Vector2i(x,y)
    if grid.is_point_solid(point):continue
    var distance=pos.distance_squared_to(grid.get_point_position(point))
    if distance<best:chosen=point;best=distance
  if best<INF:return chosen
 return center

func find_neighbor(anchors:Array[Vector2i],origin:Vector2i,minimum:float,maximum:float)->Vector2i:
 var answer=origin
 var best=maximum*maximum
 for point in anchors:
  var distance=point.distance_squared_to(origin)
  if distance<minimum*minimum or distance>=best:continue
  answer=point;best=distance
 return answer

func connect_sites(a:Vector2i,b:Vector2i,width:float)->bool:
 var path=grid.get_id_path(a,b)
 if path.is_empty():return false
 for i in range(path.size()-1):connect_step(path[i],path[i+1],width)
 return true

func connect_step(a:Vector2i,b:Vector2i,width:float):
 var first=a.y*columns+a.x
 var second=b.y*columns+b.x
 if not graph.has_point(first):graph.add_point(first,grid.get_point_position(a))
 if not graph.has_point(second):graph.add_point(second,grid.get_point_position(b))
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
   var start_pos=grid.get_point_position(start)
   if not _preview_clear_approach(model,entry,start_pos):continue
   var targets=Array(graph.get_point_ids()).filter(func(id):return id<columns*columns and entry.distance_squared_to(graph.get_point_position(id))<1800.0*1800.0)
   targets.sort_custom(func(a,b):return entry.distance_squared_to(graph.get_point_position(a))<entry.distance_squared_to(graph.get_point_position(b)))
   for id in targets:
    if graph.get_id_path(live,id).is_empty():continue
    var path=grid.get_point_path(start,Vector2i(id%columns,id/columns))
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
