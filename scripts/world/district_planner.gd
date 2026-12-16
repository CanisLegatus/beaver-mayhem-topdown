extends RefCounted
## Modern districts. Select neighboring roles, survey the real road graph,
## reserve all footprints, then commit. No partial, disconnected pilot.
const Profiles=preload("res://scripts/world/district_profiles.gd")
const Atlas=preload("res://scripts/world/district_atlas.gd")
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Layouts=preload("res://scripts/world/layouts.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
const CHUNK=800.
const DIRS=[Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]
const HALF_WALK=22.
const METRO_RADIUS=90.
const METRO_DISTANCE=1800.
const BUS_WIDTH=152.
var world
var blocked:Dictionary={}
var samples:Dictionary={}
var public_cores:Dictionary={}

func _zone(at:Vector2i)->String:return "zone-%d-%d"%[at.x,at.y]
func _coord(id:String)->Vector2i:return Vector2i(int(id.get_slice("-",1)),int(id.get_slice("-",2)))
func _cell(at:Vector2)->Vector2i:return Vector2i((at/CHUNK).floor())

func _adjacent(zone:String)->Array:
 var out=[]
 for d:Vector2i in DIRS:
  var id:=_zone(_coord(zone)+d)
  if (world.owners if world.generation>=10 else world.bases).has(id):out.append(id)
 return out

func draft(model)->Array:
 # Same faction centre/suburb, then a true cardinal border with beavers.
 world=model
 var out=[]
 # On Gen10 terrain alone gives the candidate HQ cell and its expected biome.
 var prelayout:bool=world.generation>=10
 var ids:Array=world.owners.keys() if prelayout else world.bases.keys()
 ids.sort()
 for suburb:String in ids:
  if world.owners.get(suburb)!="redneck":continue
  for clinic:String in _adjacent(suburb):
   if world.owners.get(clinic)!="beaver":continue
   for centre:String in _adjacent(suburb):
    if world.owners.get(centre)!="redneck":continue
    var cell:Vector2i=world.topology.center(Atlas.coord(centre)) if prelayout else world.bases[centre].cell
    var biome:String=world.region_at(Vector2(cell)*800.+Vector2.ONE*400.) if prelayout else world.chunks[cell].biome
    var score:=int(world.cell_seed(cell,8503)%2000)
    if biome=="town":score-=600
    out.append({"centre":centre,"suburb":suburb,"clinic":clinic,"rank":score})
 out.sort_custom(func(a,b):
  if a.rank!=b.rank:return a.rank<b.rank
  return ("%s|%s|%s"%[a.centre,a.suburb,a.clinic])<("%s|%s|%s"%[b.centre,b.suburb,b.clinic]))
 return out

func _cells(r:Rect2)->Array:
 var out=[]
 var start:=_cell(r.position);var end:=_cell(r.end)
 for y in range(start.y,end.y+1):
  for x in range(start.x,end.x+1):out.append(Vector2i(x,y))
 return out

func _block(r:Rect2)->void:
 for cell:Vector2i in _cells(r):
  if not blocked.has(cell):blocked[cell]=[]
  blocked[cell].append(r)

func _segment_box(a:Vector2,b:Vector2)->Rect2:
 return Rect2(a.min(b),a.max(b)-a.min(b))

func _hit(r:Rect2,a:Vector2,b:Vector2,pad:float)->bool:
 var box:=r.grow(pad)
 if not box.intersects(_segment_box(a,b).grow(.01)):return false
 if box.has_point(a) or box.has_point(b):return true
 var tl:=box.position;var br:=box.end
 var tr:=Vector2(br.x,tl.y);var bl:=Vector2(tl.x,br.y)
 for edge in [[tl,tr],[tr,br],[br,bl],[bl,tl]]:
  if Geometry2D.segment_intersects_segment(a,b,edge[0],edge[1])!=null:return true
 return false

func _overlaps(r:Rect2,extra:Array)->bool:
 for cell:Vector2i in _cells(r):
  for other:Rect2 in blocked.get(cell,[]):
   if r.intersects(other):return true
 return extra.any(func(other):return r.intersects(other))

func _walk_clear(a:Vector2,b:Vector2,extra:Array=[])->bool:
 var steps:=maxi(1,ceili(a.distance_to(b)/21.))
 for i in steps:
  var band:=_segment_box(a.lerp(b,float(i)/steps),a.lerp(b,float(i+1)/steps)).grow(HALF_WALK)
  if world.flooded(band) or _overlaps(band,extra):return false
 return true

func _index()->void:
 blocked.clear();samples.clear();public_cores.clear()
 for c:Vector2i in world.chunks:
  for house:Dictionary in world.chunks[c].buildings:_block(house.rect.grow(12.))
 for base:Dictionary in world.bases.values():
  for r:Rect2 in [base.rect,base.parking,base.driveway]:
   if r.has_area():_block(r.grow(16.))
  _block(Rect2(Vector2(base.fort_site)-Vector2(112,68),Vector2(224,136)))
 for p:Vector2 in [world.spawn,world.trump.position,world.tavern.position]:
  _block(Rect2(p-Vector2.ONE*86.,Vector2.ONE*172.))
 for person:Dictionary in world.investigation.people.values():
  if not str(person.get("id","")).begins_with("witness-"):continue
  var p:Vector2=person.get("position",Vector2.INF)
  if p.is_finite():_block(Rect2(p-Vector2.ONE*80.,Vector2.ONE*160.))

func _road_samples(zone:String)->Array:
 if samples.has(zone):return samples[zone]
 var centre:Vector2i=world.bases[zone].cell
 var result=[]
 var seen={}
 for y in range(-1,2):
  for x in range(-1,2):
   var cell:=centre+Vector2i(x,y)
   for road:Dictionary in world.country.nearby_segments(cell):
    var a:Vector2=road.a;var b:Vector2=road.b
    if a.distance_squared_to(b)<400.:continue
    var axis:=a.direction_to(b)
    for f:float in [0.,.5,1.]:
     var at:=a.lerp(b,f)
     if world.province(_cell(at))!=zone:continue
     var snap:=Vector2i((at*100.).round())
     var k:=Vector3i(snap.x,snap.y,int(road.width))
     if seen.has(k):continue
     seen[k]=true
     result.append({"at":at,"axis":axis,"width":road.width,"node":f!=.5,
      "rank":at.distance_squared_to(Vector2(centre)*CHUNK+Vector2.ONE*400.)})
 result.sort_custom(func(a,b):
  if a.rank!=b.rank:return a.rank<b.rank
  if a.at.y!=b.at.y:return a.at.y<b.at.y
  if a.at.x!=b.at.x:return a.at.x<b.at.x
  return a.width>b.width)
 samples[zone]=result
 return result

func _road_clear(r:Rect2,cell:Vector2i)->bool:
 for road:Dictionary in world.country.nearby_segments(cell):
  if _hit(r,road.a,road.b,float(road.width)*.5+12.):return false
 return true

func _placement(zone:String,use:String,source:Vector2,extra:Array=[],near:=Vector2.INF,spread:=INF,kind:="",wet:=false,preferred_cell:=Vector2i(-1,-1),valid_cells:Array=[],join_lanes:Array=[])->Dictionary:
 var station:=use=="station"
 var building:=kind!="" or use in ["hospital","shop","house"]
 var candidates:=_road_samples(zone).duplicate() if preferred_cell.x>=0 else _road_samples(zone)
 if preferred_cell.x>=0:
  var centre:=Vector2(preferred_cell)*CHUNK+Vector2.ONE*400.
  candidates.sort_custom(func(l,r):return Vector2(l.at).distance_squared_to(centre)<Vector2(r.at).distance_squared_to(centre))
 for row:Dictionary in candidates:
  if not join_lanes.is_empty() and not join_lanes.any(func(lane):
   return Vector2(row.at).distance_squared_to(Geometry2D.get_closest_point_to_segment(row.at,lane.a,lane.b))<=float(lane.width)*float(lane.width)*.25):continue
  if station and (not row.node or float(row.width)<BUS_WIDTH):continue
  if near.is_finite() and row.at.distance_squared_to(near)>spread*spread:continue
  for side:float in [1.,-1.]:
   var offset:Vector2=row.axis.orthogonal()*side
   var normal:=Vector2(-signf(offset.x),0.) if absf(offset.x)>absf(offset.y) else Vector2(0.,-signf(offset.y))
   var turn:=posmod(roundi((normal.angle()-PI*.5)/(PI*.5)),4)
   var size:=Orientation.size_of(source,turn) if building else source
   for gap:float in [50.,78.,116.,160.,220.]:
    var edge_depth:=size.x if normal.x!=0. else size.y
    var center:Vector2=row.at+offset*(row.width*.5+edge_depth*.5+gap)
    var cell:=_cell(center)
    if not world.chunks.has(cell) or world.province(cell)!=zone or not valid_cells.is_empty() and cell not in valid_cells:continue
    var rect:=Rect2(center-size*.5,size)
    var apron:=8. if station else 14.
    if not Rect2(Vector2(cell)*CHUNK+Vector2.ONE*16.,Vector2.ONE*(CHUNK-32.)).encloses(rect.grow(apron)):continue
    if wet and not world.flooded(rect.grow(270.)):continue
    if world.flooded(rect.grow(apron)) or _overlaps(rect.grow(apron),extra) or not _road_clear(rect,cell):continue
    var door:=Vector2.INF
    var landing:=center+normal*(edge_depth*.5+29.)
    if building:
     var portal:Dictionary={"rect":rect,"cells":Layouts.make(size,"rectangle")}
     Orientation.configure(portal,source,turn,false)
     door=rect.position+portal.entrance_local
     landing=door+normal*34.
    if not _walk_clear(landing,row.at,extra):continue
    var id:int=world.country.graph.get_closest_point(row.at)
    if id<0:continue
    if station and row.at.distance_squared_to(world.country.graph.get_point_position(id))>.01:continue
    return {"id":"district:%s:%s"%[zone,use],"zone":zone,"use":use,"cell":cell,
     "footprint":rect,"position":center,"building_kind":kind if kind!="" else use if building else "",
     "service_door":door,"approach":landing,"normal":normal,"road_join":row.at,
     "road_id":id,"road_width":row.width,"source_size":source,"turn":turn,
     "path":PackedVector2Array([landing,row.at])}
 return {}

func _reserve(site:Dictionary,after:Array)->void:
 after.append(site.footprint.grow(14.))
 after.append(_segment_box(site.approach,site.road_join).grow(HALF_WALK))

func _line(a:Dictionary,b:Dictionary)->PackedVector2Array:
 var route:PackedVector2Array=world.country.graph.get_point_path(a.road_id,b.road_id)
 if route.is_empty():return route
 var out:=PackedVector2Array([a.approach,a.road_join])
 for p:Vector2 in route:
  if not out[-1].is_equal_approx(p):out.append(p)
 if not out[-1].is_equal_approx(b.road_join):out.append(b.road_join)
 out.append(b.approach)
 return out

func _public_market(run:Dictionary)->Dictionary:
 if world.generation<10:return {}
 # Lazy load avoids a preload cycle: district_centre uses the ordinary lot fitter.
 var centre_plan=load("res://scripts/world/district_centre.gd")
 var zone:String=run.centre
 if not public_cores.has(zone):public_cores[zone]=centre_plan.draft_options(world,zone)
 for option:Dictionary in public_cores[zone]:
  var lot:=_placement(zone,"plaza",Vector2(216,158),[],Vector2.INF,INF,"",false,option.cell,[option.cell],option.roads)
  if not centre_plan.draft_square(world,lot,option):continue
  var held:Array=[]
  _reserve(lot,held)
  var shop:=_placement(zone,"shop",Vector2(120,120),held,lot.position,420.)
  if not shop.is_empty():return {"plaza":lot,"shop":shop}
 return {}

func _layout(run:Dictionary)->Dictionary:
 var reserved=[]
 var market:=_public_market(run)
 var plaza:Dictionary=market.plaza if market.has("plaza") else _placement(run.centre,"plaza",Vector2(216,158))
 if plaza.is_empty():return {"rejected":"no_dry_off_road_plaza"}
 _reserve(plaza,reserved)
 var tangent:Vector2=Vector2(plaza.normal).orthogonal()
 var far:Vector2=plaza.position-plaza.normal*39.
 plaza["stalls"]=[far+tangent*54.,far-tangent*54.]
 plaza["workpoint"]=plaza.position+plaza.normal*6.
 var shop:Dictionary=market.shop if market.has("shop") else _placement(run.centre,"shop",Vector2(120,120),reserved,plaza.position,420.)
 if shop.is_empty():return {"rejected":"no_market_shop_near_plaza"}
 _reserve(shop,reserved)
 shop["district_stall_workpoint"]=plaza.workpoint
 var station:=_placement(run.suburb,"station",Vector2.ONE*METRO_RADIUS*2.,reserved)
 if station.is_empty():return {"rejected":"no_suburb_station_on_arterial"}
 _reserve(station,reserved)
 var clinic_station:=_placement(run.clinic,"station",Vector2.ONE*METRO_RADIUS*2.,reserved)
 if clinic_station.is_empty() or clinic_station.position.distance_squared_to(station.position)<METRO_DISTANCE*METRO_DISTANCE:return {"rejected":"no_separated_beaver_station"}
 _reserve(clinic_station,reserved)
 var hospital:=_placement(run.clinic,"hospital",Vector2(200,160),reserved,clinic_station.position,600.)
 if hospital.is_empty():return {"rejected":"no_hospital_frontage_near_station"}

 var home:=_placement(run.suburb,"house",Vector2(160,120),reserved,station.position,600.)
 if home.is_empty():return {"rejected":"no_housing_near_suburb_station"}
 _reserve(home,reserved)
 var foot:=_line(plaza,station);var clinic_foot:=_line(clinic_station,hospital)
 var local:=_line(plaza,shop)
 var intercity:=_line(station,clinic_station)
 if foot.is_empty() or clinic_foot.is_empty() or local.is_empty() or intercity.is_empty():return {"rejected":"disconnected_road_graph"}
 return {"plaza":plaza,"shop":shop,"origin_station":station,"destination_station":clinic_station,"hospital":hospital,"home":home,
  "centre_to_suburb":foot,"market_walk":local,"market_stall_walk":PackedVector2Array([plaza.approach,plaza.workpoint]),
  "hospital_walk":clinic_foot,"intercity_road":intercity}

func _plan(zone:String,faction:String,template:String,parcels:Array,stops:Array,edges:Array,why:String)->Dictionary:
 var p:=Profiles.get_profile(faction,template)
 return {"id":zone,"faction":faction,"role":p.role,"template_id":template,"profile":p,
  "cell":parcels[0].cell,"adjacent":_adjacent(zone),"required_edges":edges,
  "parcels":parcels,"transit":stops,"reason":why}

func _stop(s:Dictionary)->Dictionary:
 return {"station_id":"metro:"+s.zone,"zone":s.zone,"footprint":s.footprint,
  "position":s.position,"street_entrance":s.approach,"road_join":s.road_join,"road_id":s.road_id,"path":s.path}

func install(model,options:Array)->Dictionary:
 world=model
 _index()
 var rejected={}
 var attempt:=0
 for run:Dictionary in options:
  attempt+=1
  var map:=_layout(run)
  if map.has("rejected"):
   rejected[map.rejected]=int(rejected.get(map.rejected,0))+1
   continue
  var plans={}
  plans[run.centre]=_plan(run.centre,"redneck","timber_centre",[map.plaza,map.shop],[],
   [{"to":run.suburb,"mode":"walk"}],"Redneck centre borders its own suburbs; plaza and shop share an actual connected road.")
  plans[run.suburb]=_plan(run.suburb,"redneck","pine_suburb",[map.origin_station,map.home],[_stop(map.origin_station)],
   [{"to":run.centre,"mode":"walk"},{"to":run.clinic,"mode":"road"}],"The residential buffer has both a same-faction centre and a beaver county neighbor.")
  plans[run.clinic]=_plan(run.clinic,"beaver","reed_clinic",[map.destination_station,map.hospital],[_stop(map.destination_station)],
   [{"to":run.suburb,"mode":"road"}],"Beaver border has a metro-to-hospital path, with its own curb access.")
  for site:Dictionary in [map.plaza,map.shop,map.origin_station,map.destination_station,map.hospital,map.home]:
   _commit(site)
  world.district_pilot=map
  world.district_diagnostics={"candidate_count":options.size(),"selected_rank":attempt,"rejected":rejected}
  return plans
 world.district_diagnostics={"candidate_count":options.size(),"selected_rank":0,"rejected":rejected}
 return {}

func _commit(site:Dictionary)->void:
 var data:Dictionary=world.chunks[site.cell]
 if not data.has("planned_parcels"):data["planned_parcels"]=[]
 data.planned_parcels.append(site)
 if not str(site.building_kind).is_empty() and site.use!="hospital":
  site["portal_id"]="building-%d-%d-%d"%[site.cell.x,site.cell.y,data.buildings.size()]
  var shape:Rect2=site.footprint
  var b:Dictionary=world.building(shape.position,site.building_kind,world.cell_seed(site.cell,3391+int(site.use=="house")))
  b.rect=shape;b.form="rectangle";b.cells=Layouts.make(shape.size,"rectangle")
  Orientation.configure(b,site.source_size,site.turn,false)
  b["id"]=site.portal_id;b["visible_entrance"]=true;b["district_use"]=site.use
  if site.has("district_stall_workpoint"):b["district_stall_workpoint"]=site.district_stall_workpoint
  data.buildings.append(b)
 var pad:Rect2=site.footprint.grow(14.)
 var access:=_segment_box(site.approach,site.road_join).grow(HALF_WALK)
 for cell:Vector2i in _cells(pad.merge(access)):
  if not world.chunks.has(cell):continue
  var parcel:Dictionary=world.chunks[cell]
  parcel.props=parcel.props.filter(func(p):
   if not Obstacles.solid_prop(p.type):return not pad.has_point(p.position)
   var box:=Obstacles.prop_bounds(p)
   return not pad.intersects(box) and not access.intersects(box))
 if site.has("stalls"):
  for at:Vector2 in site.stalls:data.props.append({"position":at,"type":"cart","scale":.9,"angle":0.,"district_market_stall":true})

func extend_atlas(model,intents:Dictionary,pilot_plans:Dictionary,streets:Dictionary)->Dictionary:
 world=model
 _index()
 for plan:Dictionary in pilot_plans.values():
  for site:Dictionary in plan.parcels:
   _block(site.footprint.grow(14.))
   _block(_segment_box(site.approach,site.road_join).grow(HALF_WALK))
  plan["occupation_policy"]="retain_district"
 var actual:=pilot_plans
 var rejected={}
 var keys:=intents.keys()
 keys.sort()
 for zone:String in keys:
  if actual.has(zone):continue
  var spec:Dictionary=intents[zone]
  var recipe:Array=Atlas.RECIPES[spec.template_id]
  var street:Dictionary=streets.get(zone,{})
  var aim:Vector2i=street.get("cell",Vector2i(-1,-1))
  var water:bool=spec.profile.requires=="water"
  var shape:Vector2=recipe[2]
  if recipe[1]!="":shape=(shape/40.).round().max(Vector2(3,2))*40.
  var site:=_placement(zone,recipe[0],shape,[],Vector2.INF,INF,recipe[1],water,aim)
  if site.is_empty():
   var compact:Vector2=(shape*.77/8.).floor()*8.
   if recipe[1]!="":compact=(shape*.77/40.).round().max(Vector2(3,2))*40.
   site=_placement(zone,recipe[0],compact,[],Vector2.INF,INF,recipe[1],water,aim)
  if site.is_empty():
   rejected[zone]={"profile":spec.template_id,"reason":"no_safe_waterside_lot" if water else "no_safe_role_footprint"}
   continue
  site["render_variant"]=recipe[3]
  site["template_id"]=spec.template_id
  site["natural_water"]=water
  var properties:Dictionary=spec.duplicate(true)
  properties["cell"]=site.cell
  properties["parcels"]=[site]
  properties["transit"]=[]
  properties["role_street"]=street
  properties["occupation_policy"]="retain_district"
  properties["road_fraction"]=world.country.district_road_fraction(site.cell)
  var data:Dictionary=world.chunks[site.cell]
  var building_area:=0.
  for existing:Dictionary in data.buildings:building_area+=existing.rect.get_area()
  properties["building_fraction"]=(building_area+(site.footprint.get_area() if not recipe[1].is_empty() else 0.))/(CHUNK*CHUNK)
  _commit(site)
  _block(site.footprint.grow(14.))
  _block(_segment_box(site.approach,site.road_join).grow(HALF_WALK))
  data["district_activity_density"]=Vector2(spec.density_range)
  actual[zone]=properties
 # Four neutral sites already have generated local streets/walks. Actual
 # parcels are taken from those sites, without granting a neutral HQ.
 for id:String in world.campaign_districts:
  if not id.begins_with("frontier-"):continue
  var cell:Vector2i=world.campaign_districts[id].cell
  var data:Dictionary=world.chunks[cell]
  var neutral_id:="frontier_trade" if data.buildings.any(func(b):return b.get("campaign_role","")=="shop") else "frontier_hamlet"
  var neutral_profile:=Profiles.get_profile("neutral",neutral_id)
  var lots=[]
  for b:Dictionary in data.buildings:
   if not b.has("campaign_role"):continue
   var door:Vector2=b.rect.position+Orientation.local_door(b)
   var access:=door+Orientation.facing(b)*27.
   var path:=PackedVector2Array([access])
   for walk:Dictionary in data.get("campaign_walks",[]):
    if Vector2(walk.path[0]).distance_squared_to(access)<18.*18.:path=walk.path;break
   lots.append({"id":"district:"+id+":"+str(lots.size()),"use":b.campaign_role,"building_kind":b.type,
    "footprint":b.rect,"service_door":door,"approach":access,"road_join":path[-1],"path":path})
  if lots.is_empty():continue
  actual[id]={"id":id,"faction":"neutral","role":neutral_profile.role,"template_id":neutral_id,
   "profile":neutral_profile,"cell":cell,"adjacent":[],"required_edges":[],"parcels":lots,"transit":[],
   "occupation_policy":"retain_district","reason":"independent frontier, no initial faction HQ"}
 world.district_diagnostics["atlas_fit"]={"requested":intents.size(),"baked":actual.size(),"rejected":rejected,
  "local_streets":streets.size()}
 return actual
