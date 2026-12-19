extends RefCounted
## Physical parking, scoped to the current city's known block geometry. Restore the
## same fleet slots, doors, addresses and road joins in both new and saved games.
const District=preload("res://scripts/world/campaign_districts.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
const ZONE:="zone-3-3"
const YARD:=Rect2(102960.,102984.,284.,208.)
const BAY:=Rect2(102815.,102516.,78.,168.)
const POLICE_MOUTH:=Rect2(102815.,102684.,78.,58.)
const MERGE:=Vector2(102850.,102850.)
# Longest/widest existing fleet body (Tesla Semi), regardless of political owner.
const TRUCK:=Vector2(68.,176.)
const SHERIFF:=Vector2(68.,142.)
const PILOT_CELL:=Vector2i(128,128)

static func apply(model,pages:Dictionary)->bool:
 var base:Dictionary=model.bases.get(ZONE,{})
 var site:Dictionary=model.civic_sites.get(ZONE,{}).get("police",{})
 if base.get("cell")!=PILOT_CELL or site.get("id","")!="civic-police-zone-3-3":return false
 var road:Vector2=base.road_entry
 var slots:=[Vector2(103006.,103084.),Vector2(103098.,103084.),Vector2(103190.,103084.)]
 var strips:Array[Rect2]=[]
 var routes=[]
 var reserve:Array[Rect2]=[YARD,BAY,POLICE_MOUTH]
 if not _yard_clear(model,YARD) or not _yard_clear(model,BAY) or not _join_exists(model,MERGE) or not _join_exists(model,road):return false
 for p:Vector2 in slots:
  if not YARD.encloses(Rect2(p-TRUCK*.5,TRUCK)):return false
  var throat:=Rect2(p.x-38.,102938.,76.,YARD.position.y-102938.)
  strips.append(throat);reserve.append(throat)
  var entry:=Vector2(p.x,road.y+10.)
  routes.append(PackedVector2Array([p,entry,Vector2(road.x,entry.y),road]))
 var police_route:=PackedVector2Array([BAY.get_center(),Vector2(BAY.get_center().x,MERGE.y),MERGE])
 if not BAY.encloses(Rect2(BAY.get_center()-SHERIFF*.5,SHERIFF)):return false
 if not _path_clear(model,police_route,SHERIFF.x*.5+3.):return false
 reserve.append(Rect2(BAY.position,Vector2(BAY.size.x,MERGE.y-BAY.position.y)))
 for path:PackedVector2Array in routes:
  if not _path_clear(model,path,TRUCK.x*.5+3.):return false
 # Contents of older city atlases stay immutable on disk; clear physical
 # foliage only within the new verified bays/throats in their in-memory pages.
 for a:Rect2 in reserve:
  var first:=Vector2i((a.position/800.).floor())
  var last:=Vector2i((a.end/800.).floor())
  for y in range(first.y,last.y+1):
   for x in range(first.x,last.x+1):
    var c:=Vector2i(x,y)
    if not pages.has(c):return false
    var page:Dictionary=pages[c]
    page.props=page.props.filter(func(prop):
     return not Obstacles.solid_prop(prop.type) or not a.intersects(Obstacles.prop_bounds(prop).grow(4.)))
 base.parking=YARD;base.slots=slots;base.vehicle_access=routes
 base["metropolis_driveways"]=strips
 base.driveway=strips[1]
 site.parking=BAY;site["metropolis_mouth"]=POLICE_MOUTH;site.vehicle_access=police_route
 # Global index and streamed building records can be independent copies.
 for building:Dictionary in model.chunks[site.cell].buildings:
  if building.get("id","")==site.id:building["civic_site"]=site
 return true

static func _join_exists(model,p:Vector2)->bool:
 var graph:AStar2D=model.country.graph
 if graph.get_point_count()==0:return false
 var id:=graph.get_closest_point(p)
 return graph.get_point_position(id).distance_to(p)<.2 and not graph.get_point_connections(id).is_empty()

static func _yard_clear(model,box:Rect2)->bool:
 if model.flooded(box) or not _building_clear(model,box):return false
 var cell:=Vector2i((box.get_center()/800.).floor())
 for edge:Dictionary in model.country.nearby_segments(cell):
  if District.collision_with_route(box,edge,float(edge.width)*.5+4.):return false
 return true

static func _building_clear(model,box:Rect2)->bool:
 var first:=Vector2i((box.position/800.).floor())-Vector2i.ONE
 var last:=Vector2i((box.end/800.).floor())+Vector2i.ONE
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):
   for b:Dictionary in model.chunks.get(Vector2i(x,y),{}).get("buildings",[]):
    if b.rect.grow(3.).intersects(box):return false
 return true

static func _path_clear(model,path:PackedVector2Array,margin:float)->bool:
 for i in range(1,path.size()):
  var box:=Rect2(path[i-1],Vector2.ZERO).expand(path[i]).grow(margin)
  if model.flooded(box) or not _building_clear(model,box):return false
 return true
