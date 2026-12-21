extends RefCounted
## Isolated design, not enabled by the game. Authored points are in real
## seed-60 coordinates. No buildings/entities/routes are moved or rebuilt.
const Page=Vector2i(41,158)
const Trunk=2607382
const TrunkPoint=Vector2(37450,126850)
const Seed=60
const Stamp=4138190575
const District=preload("res://scripts/world/campaign_districts.gd")
const DoorIndex=preload("res://scripts/interiors/portals.gd")
const ROUTES=[
 [[Vector2(37450,126850),Vector2(37325,126850),Vector2(37212,126827),Vector2(37070,126808)],76.,"rural_collector"],
 [[Vector2(37070,126808),Vector2(36620,126808),Vector2(36165,126805),Vector2(35790,126803),Vector2(35340,126805),Vector2(34880,126808),Vector2(34400,126808),Vector2(33920,126808),Vector2(33400,126808),Vector2(33115,126808),Vector2(32855,126808)],72.,"rural_frontage"],
 [[Vector2(33115,126808),Vector2(33115,126777),Vector2(33127,126748),Vector2(33158,126736)],62.,"parking_access"],
]
const WALK_ROWS=[
 [Vector2(32895,126757),Vector2(33088,126757),22.],
 [Vector2(33310,126757),Vector2(33773,126757),22.],
 [Vector2(32935,126735),Vector2(32935,126773),18.],
 [Vector2(33400,126735),Vector2(33400,126773),18.],
 [Vector2(33735,126735),Vector2(33735,126773),18.],
 [Vector2(34575,126695),Vector2(34575,126772),18.],
 [Vector2(35335,126735),Vector2(35335,126770),18.],
 [Vector2(35800,126695),Vector2(35800,126768),18.],
 [Vector2(36935,126735),Vector2(36935,126770),18.],
]
const PARK=Rect2(33123,126702,157,65)
const DOORS=[
 ["building-41-158-0",Vector2(32935,126745)],
 ["building-41-158-1",Vector2(33400,126745)],
 ["building-42-158-0",Vector2(33735,126745)],
 ["building-43-158-0",Vector2(34575,126705)],
 ["building-44-158-0",Vector2(35335,126745)],
 ["building-44-158-1",Vector2(35800,126705)],
 ["building-46-158-0",Vector2(36935,126745)],
]
const PAGES=[Vector2i(41,158),Vector2i(42,158),Vector2i(43,158),Vector2i(44,158),Vector2i(45,158),Vector2i(46,158)]

static func _model_clear(m,edge:Dictionary,width:float)->bool:
 var a:Vector2=edge.a
 var b:Vector2=edge.b
 var search:=Rect2(a,Vector2.ZERO).expand(b).grow(width*.5+22.)
 if m.flooded(search):return false
 var min_cell:=Vector2i((search.position/800.).floor())
 var max_cell:=Vector2i((search.end/800.).floor())
 for y in range(min_cell.y,max_cell.y+1):
  for x in range(min_cell.x,max_cell.x+1):
   for lot:Dictionary in m.chunks.get(Vector2i(x,y),{}).get("buildings",[]):
    if District.collision_with_route(lot.rect,edge,width*.5+6.):return false
 return true

static func prototypes()->Array:
 var result:=[]
 for route:Array in ROUTES:
  for i in range(1,route[0].size()):
   result.append({"a":route[0][i-1],"b":route[0][i],"width":route[1],"street_kind":route[2]})
 return result

static func footing_bank()->Array:
 var result:=[]
 for row:Array in WALK_ROWS:
  result.append({"a":row[0],"b":row[1],"width":row[2]})
 return result

static func _ground_area(m,port:Rect2)->bool:
 if m.flooded(port):return false
 for e:Dictionary in m.country.nearby_segments(Page):
  if District.collision_with_route(port,e,float(e.width)*.5):return false
 var nearby:=Rect2i(Page-Vector2i.ONE,Vector2i(3,3))
 for y in range(nearby.position.y,nearby.end.y):
  for x in range(nearby.position.x,nearby.end.x):
   for lot:Dictionary in m.chunks.get(Vector2i(x,y),{}).get("buildings",[]):
    if port.intersects(lot.rect.grow(8.)):return false
 return true

static func _index_clearance(pack,edge:Dictionary)->void:
 var area:=Rect2(edge.a,Vector2.ZERO).expand(edge.b).grow(float(edge.width)*.5+24.)
 for y in range(floori(area.position.y/800.),floori(area.end.y/800.)+1):
  for x in range(floori(area.position.x/800.),floori(area.end.x/800.)+1):
   var cell:=Vector2i(x,y)
   if not pack.frontier_roads.has(cell):pack.frontier_roads[cell]=[]
   pack.frontier_roads[cell].append(edge)

static func install(m)->bool:
 var pack=m.world_pack
 if m.world_seed!=Seed or pack.root_stamp!=Stamp or pack.layout_id!=pack.CityOverlay.FRONTAGE_ID:return false
 var c=m.country
 if not c.graph.has_point(Trunk) or c.graph.get_point_position(Trunk)!=TrunkPoint or c.graph.get_point_connections(Trunk).size()<2:return false
 var roads:=prototypes()
 var paths:=footing_bank()
 var original:=[]
 for cell:Vector2i in PAGES:original.append_array(c.nearby_segments(cell))
 if not _ground_area(m,PARK):push_error("east pilot parking site is not empty/off-road");return false
 for cell:Vector2i in PAGES:
  if not m.chunks.has(cell):return false
  var base:Dictionary=m.chunks[cell]
  if base.get("street_access_pilot",{})!={}:return false
 var p:=DoorIndex.new();p.setup(m)
 for row:Array in DOORS:
  var live:=p.at(row[0])
  if live.is_empty() or live.approach!=row[1]:return false
 for e:Dictionary in roads:
  if not _model_clear(m,e,e.width):push_error("east pilot vehicle footprint meets lot/water "+str(e));return false
  for old:Dictionary in original:
   var intersection:Variant=Geometry2D.segment_intersects_segment(e.a,e.b,old.a,old.b)
   if intersection!=null and Vector2(intersection).distance_to(TrunkPoint)>.1:
    push_error("east pilot unexpected grade crossing "+str(intersection));return false
 for e:Dictionary in paths:
  if not _model_clear(m,e,e.width):push_error("east pilot sidewalk crosses lot/water "+str(e));return false
 for cell:Vector2i in PAGES:
  var local:Dictionary=m.chunk_at(cell)
  for yard:Dictionary in local.get("regional_yards",[]):
   for lane:Dictionary in roads:
    if District.collision_with_route(yard.rect,lane,float(lane.width)*.5+3.):
     push_error("ash rural lane crosses an existing crop plot "+str(yard.rect));return false
 for e:Dictionary in roads:
  var left:int=c._preview_point(e.a);var right:int=c._preview_point(e.b)
  c._preview_add_edge(left,right,float(e.width),true)
  var item:Dictionary=c.segments[Vector2i(mini(left,right),maxi(left,right))]
  item["street_kind"]=e.street_kind
  item["street_access_pilot"]=true
  _index_clearance(pack,e)
 for e:Dictionary in paths:_index_clearance(pack,e)
 _index_clearance(pack,{"a":Vector2(PARK.get_center().x,PARK.position.y),"b":Vector2(PARK.get_center().x,PARK.end.y),"width":PARK.size.x})
 c._preview_reindex()
 for cell:Vector2i in PAGES:
  var row:Dictionary=m.chunks[cell].duplicate()
  row["street_access_pilot"]={"walks":paths,"bay":PARK,"parking_lines":[3.,62.],"crossing":PackedVector2Array()}
  m.chunks[cell]=row;pack.cache.erase(cell)
 return true
