extends RefCounted
## Pure civic-site placement on the final generated world. A civic sector is
## an inhabited 3×3 province; streamed chunks and frontier are not authorities.
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Layouts=preload("res://scripts/world/layouts.gd")
const Roads=preload("res://scripts/world/road_network.gd")
const District=preload("res://scripts/world/campaign_districts.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
const KINDS:=["police","hospital","civil_admin"]
const SIZES:={"police":Vector2(184,150),"hospital":Vector2(214,168),"civil_admin":Vector2(202,160)}
const LABELS:={"police":"Полицейское управление","hospital":"Больница","civil_admin":"Гражданская администрация"}
const CHUNK:=800.
const ROAD_PAD:=12.
const WALK_HALF:=24.
const POLICE_HALF:=36.
var _model
var _roads:Dictionary={}
var _blocked:Dictionary={}
var _sites:Dictionary={}

func populate(model,transit=null)->Dictionary:
 _model=model
 _roads.clear();_blocked.clear();_sites={}
 if transit!=null:
  for stop:Dictionary in transit.stops:
   var p:Vector2=stop.position
   _index_box(Rect2(p-Vector2.ONE*94.,Vector2.ONE*188.))
 _index_roads()
 for cell:Vector2i in _model.chunks:
  for b:Dictionary in _model.chunks[cell].buildings:_index_box(b.rect.grow(12.0))
 for base:Dictionary in _model.bases.values():
  _index_box(base.rect.grow(22.0))
  _index_box(base.parking.grow(12.0))
  _index_box(base.driveway.grow(12.0))
  _index_box(Rect2(Vector2(base.fort_site)-Vector2(112,68),Vector2(224,136)))
 for p:Vector2 in [_model.spawn,_model.trump.position,_model.tavern.position]:
  _index_box(Rect2(p-Vector2.ONE*92.,Vector2.ONE*184.))
 for row:Dictionary in _model.investigation.people.values():
  if not str(row.get("id","")).begins_with("witness-"):continue
  var p:Vector2=row.get("position",Vector2.INF)
  if p.is_finite():_index_box(Rect2(p-Vector2.ONE*80.,Vector2.ONE*160.))
 _index_district_parcels()
 for zone:String in _model.bases:
  var placed:Dictionary=_sites.get(zone,{})
  var samples:=_street_samples(zone)
  for kind:String in KINDS:
   if placed.has(kind):continue
   var site:=_place(zone,kind,samples)
   if site.is_empty() and kind=="civil_admin":site=_administration_in_hq(zone)
   if not site.is_empty():placed[kind]=site
  _sites[zone]=placed
 return _sites

func _index_district_parcels()->void:
 if _model.generation<9:return
 for plan:Dictionary in _model.district_plans.values():
  for parcel:Dictionary in plan.parcels:
   if parcel.use=="hospital":continue
   # Neither a civic fallback nor its driveway can erase the market,
   # station apron or reserved pedestrian approach.
   _index_box(parcel.footprint.grow(12.))
   _index_box(Rect2(parcel.approach.min(parcel.road_join),parcel.approach.max(parcel.road_join)-parcel.approach.min(parcel.road_join)).grow(WALK_HALF))
 var p:Dictionary=_model.district_pilot.get("hospital",{})
 if p.is_empty():return
 var band:=Rect2(Vector2(p.approach).min(p.road_join),Vector2(p.approach).max(p.road_join)-Vector2(p.approach).min(p.road_join)).grow(WALK_HALF)
 var actual={
  "id":"civic-hospital-"+str(p.zone),"kind":"hospital","province":p.zone,"cell":p.cell,
  "rect":p.footprint,"door":p.service_door,"approach":p.approach,"normal":p.normal,
  "road_entry":p.road_join,"road_width":p.road_width,"parking":Rect2(),"foot_access":p.path,
  "vehicle_access":PackedVector2Array(),"turn":p.turn,"source_size":p.source_size,"frontage":band}
 p["portal_id"]=actual.id
 _sites[p.zone]={"hospital":_install(actual)}

func _index_roads()->void:
 if _model.generation>=3:return
 var network:=Roads.new()
 network.setup(_model)
 var graph:AStar2D=network.graph
 for id:int in graph.get_point_ids():
  var a:=graph.get_point_position(id)
  for other:int in graph.get_point_connections(id):
   if other<=id:continue
   var b:=graph.get_point_position(other)
   var edge:={"a":a,"b":b,"width":192.0}
   var look:=Rect2(a.min(b),a.max(b)-a.min(b)).grow(180.0)
   for cell:Vector2i in _cells(look):
    if not _roads.has(cell):_roads[cell]=[]
    _roads[cell].append(edge)

func _cell(at:Vector2)->Vector2i:return Vector2i((at/CHUNK).floor())

func _cells(r:Rect2)->Array[Vector2i]:
 var start:=_cell(r.position)
 var end:=_cell(r.end)
 var out:Array[Vector2i]=[]
 for y in range(start.y,end.y+1):
  for x in range(start.x,end.x+1):out.append(Vector2i(x,y))
 return out

func _index_box(r:Rect2)->void:
 for cell:Vector2i in _cells(r):
  if not _blocked.has(cell):_blocked[cell]=[]
  _blocked[cell].append(r)

func _edges(cell:Vector2i)->Array:
 if _roads.has(cell):return _roads[cell]
 if _model.generation<3:return []
 var selected:Array=_model.country.nearby_segments(cell)
 _roads[cell]=selected
 return selected

func _overlaps(r:Rect2)->bool:
 for cell:Vector2i in _cells(r):
  for obstacle:Rect2 in _blocked.get(cell,[]):
   if r.intersects(obstacle):return true
 return false

func _zone_cells(center:Vector2i)->Array[Vector2i]:
 var out:Array[Vector2i]=[]
 for y in range(-1,2):
  for x in range(-1,2):out.append(center+Vector2i(x,y))
 return out

func _street_samples(zone:String)->Array[Dictionary]:
 var base:Dictionary=_model.bases[zone]
 var center:Vector2=base.rect.get_center()
 var samples:Array[Dictionary]=[]
 var seen:Dictionary={}
 for cell in _zone_cells(base.cell):
  for road:Dictionary in _edges(cell):
   var a:Vector2=road.a
   var b:Vector2=road.b
   var width:=float(road.get("width",88.))
   if width<42.0:continue
   if a.distance_to(b)<18.0:continue
   var fractions:=[.50,.22,.80,.15,.86,.32,.68]
   if a.distance_to(b)>260.0:fractions.append_array([.29,.34,.37,.63,.66,.71])
   for fraction:float in fractions:
    var at:=a.lerp(b,fraction)
    if _model.province(_cell(at))!=zone:continue
    var key:=Vector2i((at/12.).round())
    if seen.has(key):continue
    seen[key]=true
    samples.append({"at":at,"axis":a.direction_to(b),"width":width,
     "rank":at.distance_squared_to(center)-(16000.0 if width>=150.0 else 0.0)})
 samples.sort_custom(func(a,b):
  if not is_equal_approx(a.rank,b.rank):return a.rank<b.rank
  return a.at.x<b.at.x if is_equal_approx(a.at.y,b.at.y) else a.at.y<b.at.y)
 return samples

func _place(zone:String,kind:String,samples:Array[Dictionary])->Dictionary:
 var size:Vector2=SIZES[kind]
 for pass_index in range(4):
  var scale:float=[1.,.86,.75,.66][pass_index]
  # Search an actual free street lot before using a more compact equivalent.
  for sample:Dictionary in samples:
   if kind=="police" and sample.width<66.0:continue
   for which:float in [1.0,-1.0]:
    for setback:float in [0.0,24.0,49.0,-25.0,72.0]:
     var snapped:=((size*scale/40.0).floor()*40.0).max(Vector2(120,80))
     var site:=_candidate(zone,kind,sample,which,snapped,setback)
     if not site.is_empty():return _install(site)
 return {}

func _administration_in_hq(zone:String)->Dictionary:
 return _hq_administration(zone,_model.bases[zone])

static func _hq_administration(zone:String,base:Dictionary)->Dictionary:
 var rect:Rect2=base.rect
 var entrance:Vector2=base.entrance
 var road:Vector2=base.road_entry
 return {"id":"hq-"+zone,"kind":"civil_admin","province":zone,"cell":base.cell,"rect":rect,
  "door":Vector2(rect.get_center().x,rect.end.y),"approach":entrance,"normal":Vector2.DOWN,
  "road_entry":road,"parking":Rect2(),"foot_access":base.get("foot_access",PackedVector2Array([entrance,road])),
  "vehicle_access":PackedVector2Array(),"shared_hq":true}

## Called on the newly opened Metropolis V2 model, before any stream, portal
## index, physics collider or renderer can see the retired trailer.
static func consolidate_hq(model)->bool:
 var replacements:Dictionary={}
 for zone:String in model.bases:
  var zone_sites:Dictionary=model.civic_sites.get(zone,{})
  var old:Dictionary=zone_sites.get("civil_admin",{})
  var next:=_hq_administration(zone,model.bases[zone])
  next["consolidated_hq"]=true
  if old.get("shared_hq",false):
   old["consolidated_hq"]=true
   continue
  if old.is_empty():
   replacements[zone]={"site":next};continue
  var cell:Vector2i=old.cell
  var chunk:Dictionary=model.chunks.get(cell,{})
  var lots:Array=chunk.get("buildings",[])
  var found:=-1
  for i in lots.size():
   var lot:Dictionary=lots[i]
   if lot.get("civic_kind")!="civil_admin" or lot.get("id")!=old.id:continue
   if found>=0:return false
   found=i
  if found<0:return false
  next["previous_site"]={"id":old.id,"door":old.door,"cell":cell,"rect":old.rect}
  replacements[zone]={"site":next,"index":found}
 for zone:String in replacements:
  var row:Dictionary=replacements[zone]
  var site:Dictionary=row.site
  if row.has("index"):
   var cell:Vector2i=site.previous_site.cell
   var chunk:Dictionary=model.chunks[cell]
   var lots:Array=chunk.buildings.duplicate()
   for i in range(int(row.index)+1,lots.size()):
    # Retain exact IDs for neighboring lots even though the removed trailer
    # changes their index in the live drawing/collision array.
    var lot:Dictionary=lots[i]
    if not lot.has("civic_kind"):
     lot["portal_original_index"]=lot.get("portal_original_index",i)
   lots.remove_at(row.index)
   chunk.buildings=lots
  if not model.civic_sites.has(zone):model.civic_sites[zone]={}
  model.civic_sites[zone]["civil_admin"]=site
 return true

static func relocate_saved_administration(model,case_data:Dictionary,jobs:Variant)->void:
 var vitals:Variant=case_data.get("room_vitals")
 for zone:Dictionary in model.civic_sites.values():
  var site:Dictionary=zone.get("civil_admin",{})
  var previous:Dictionary=site.get("previous_site",{})
  if previous.is_empty():continue
  if vitals is Dictionary:
   var old_duty:="duty-"+String(previous.id)
   var new_duty:="duty-"+String(site.id)
   # Migrate the secretary's known vitals once, never overwrite a later
   # injury recorded after the administration was already consolidated.
   if vitals.has(old_duty) and not vitals.has(new_duty):
    vitals[new_duty]=vitals[old_duty]
    vitals.erase(old_duty)
  if not jobs is Dictionary or jobs.get("schema")!=1:continue
  if jobs.get("route")==previous.id:jobs.route=site.id
  var active:Variant=jobs.get("active")
  if not active is Dictionary or active.get("site")!=previous.id:continue
  # Only translate a valid authored address, not anonymous/invalid data.
  if active.get("address")!=["civil_admin","civil_admin",previous.door,previous.cell]:continue
  active.site=site.id
  active.address=["civil_admin","hq",site.door,site.cell]

func _candidate(zone:String,kind:String,sample:Dictionary,which:float,source:Vector2,setback:float)->Dictionary:
 var point:Vector2=sample.at
 var axis:Vector2=sample.axis
 var side:=axis.orthogonal()*which
 var normal:=Vector2(-signf(side.x),0.0) if absf(side.x)>absf(side.y) else Vector2(0.0,-signf(side.y))
 if normal.is_zero_approx():return {}
 var turn:=posmod(roundi((normal.angle()-PI*.5)/(PI*.5)),4)
 var world_size:=Orientation.size_of(source,turn)
 var wall_depth:=world_size.x if normal.x!=0.0 else world_size.y
 var street_half:float=sample.width*.5
 var road_gap:=100.0 if kind=="police" else 65.0
 var center:=point+side*(street_half+wall_depth*.5+road_gap+setback)
 var bounds:=Rect2(center-world_size*.5,world_size)
 var cell:=_cell(center)
 if not _model.chunks.has(cell) or _model.province(cell)!=zone:return {}
 if not Rect2(Vector2(cell)*CHUNK+Vector2.ONE*16.,Vector2.ONE*(CHUNK-32.)).encloses(bounds):return {}
 if _overlaps(bounds) or _model.flooded(bounds.grow(14.0)):return {}
 var portal_geometry:Dictionary={"rect":bounds,"cells":Layouts.make(world_size,"rectangle")}
 Orientation.configure(portal_geometry,source,turn,false)
 var door:Vector2=bounds.position+portal_geometry.entrance_local
 var approach:=door+normal*32.0
 # The start of vehicle/foot access is measured from the exact game door.
 # Only the access strip can touch asphalt; the building cannot.
 var half:=POLICE_HALF if kind=="police" else WALK_HALF
 var throat:=Rect2(approach.min(point),approach.max(point)-approach.min(point)).grow(half)
 # Straight frontage is required: rectangles never cut across a nearby lot.
 if _model.flooded(throat) or not _access_clear(approach,point,half):return {}
 for r:Dictionary in _edges(cell):
  if District.collision_with_route(bounds,r,float(r.get("width",88.))*.5+ROAD_PAD):return {}
 var parking:=Rect2()
 if kind=="police":
  var bay:=door+normal*68.0
  var park_size:=Vector2(72,58) if normal.x==0.0 else Vector2(58,72)
  parking=Rect2(bay-park_size*.5,park_size)
  if _overlaps(parking) or _model.flooded(parking):return {}
  for r:Dictionary in _edges(cell):
   if District.collision_with_route(parking,r,float(r.get("width",88.))*.5+6.0):return {}
 return {"id":"civic-%s-%s"%[kind,zone],"kind":kind,"province":zone,"cell":cell,"rect":bounds,
  "door":door,"approach":approach,"normal":normal,"road_entry":point,"road_width":sample.width,"parking":parking,
  "foot_access":PackedVector2Array([approach,point]),
  "vehicle_access":PackedVector2Array([parking.get_center(),point]) if kind=="police" else PackedVector2Array(),
  "turn":turn,"source_size":source,"frontage":throat}

func _access_clear(a:Vector2,b:Vector2,half:float)->bool:
 var steps:=maxi(1,ceili(a.distance_to(b)/27.0))
 for i in range(steps):
  var start:=a.lerp(b,float(i)/steps)
  var finish:=a.lerp(b,float(i+1)/steps)
  var band:=Rect2(start.min(finish),start.max(finish)-start.min(finish)).grow(half)
  if _overlaps(band):return false
 return true

func _install(site:Dictionary)->Dictionary:
 var cell:Vector2i=site.cell
 var kind:=str(site.kind)
 var salt:=17101+KINDS.find(kind)*7919
 var b:Dictionary=_model.building(site.rect.position,kind,_model.cell_seed(cell,salt))
 b.rect=site.rect;b.form="rectangle";b.cells=Layouts.make(site.rect.size,"rectangle")
 Orientation.configure(b,site.source_size,site.turn,false)
 b["id"]=site.id
 b["civic_kind"]=kind
 b["civic_name"]=LABELS[kind]
 b["visible_entrance"]=true
 b["regional_style"]=_model.owner_at(cell)
 b["civic_site"]=site
 _model.chunks[cell].buildings.append(b)
 _index_box(site.rect.grow(16.0))
 _index_box(site.frontage)
 if site.parking.has_area():_index_box(site.parking)
 var clear:Array[Rect2]=[site.rect.grow(22.),site.frontage]
 if site.parking.has_area():clear.append(site.parking.grow(14.))
 var affected:Dictionary={}
 for region:Rect2 in clear:
  for affected_cell in _cells(region):affected[affected_cell]=true
 for affected_cell:Vector2i in affected:
  if not _model.chunks.has(affected_cell):continue
  _model.filter_props(_model.chunks[affected_cell],func(prop):
   if not Obstacles.solid_prop(prop.type):return not site.rect.has_point(prop.position)
   var footprint:=Obstacles.prop_bounds(prop)
   return not clear.any(func(zone_rect):return zone_rect.intersects(footprint)))
 return site
