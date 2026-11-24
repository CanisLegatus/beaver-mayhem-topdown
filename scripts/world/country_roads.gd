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

func build(model):
 graph.clear();cells.clear();segments.clear();junctions.clear()
 columns=model.world_size()/GRID
 grid=AStarGrid2D.new()
 grid.region=Rect2i(0,0,columns,columns)
 grid.cell_size=Vector2.ONE*GRID
 grid.offset=Vector2.ONE*GRID*.5
 grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
 grid.update()
 for chunk in model.chunks.values():
  for building in chunk.buildings:avoid(building.rect.grow(68))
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
