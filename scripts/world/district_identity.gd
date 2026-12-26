extends RefCounted
## Compact, seed-bound neighbourhood identity overlay. V6 remains the immutable
## road and lot authority; only explicitly registered V7 programs may differ.
const Inner=preload("res://scripts/world/inner_district_pack.gd")
const Street=preload("res://scripts/world/district_roads.gd")
const District=preload("res://scripts/world/campaign_districts.gd")
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
const PATH="res://assets/world30/district-identity-v7.bmi"
const ID="world30-s60-g12-district-identity-v7"
const MAGIC=0x37494d42
const LIMIT=2097152
const RESIDENTIAL=["centre","suburb","workers"]
const PRODUCTION=["industry","works","research"]
const RURAL=["food","hamlet","woodland"]
const ART={
 "freight":["sx_cargo","sx_vents","sx_panels"],
 "sawmill":["farm_timber","farm_tractor","farm_timber"],
 "smallholding":["ham_rows","farm_crop","farm_crop"],
 "orchard":["ham_rows","ham_birches","farm_crop"],
 "green":["farm_maples","dam_willow","ham_birches"],
 "solar":["sx_panels","sx_panels","sx_dishes"],
 "wetland":["dam_reeds","dam_willow","dam_reeds"],
 "trade":["ham_fence","ham_well","farm_timber"],
 "watch":["ham_birches","sx_dishes","dam_reeds"]
}
const FIELD=["smallholding","orchard"]
const YARDS=["freight","sawmill","civic","trade","solar"]
const MAX_AT_HOME=6
static func kind(role:String,template:String,faction:String)->String:
 if role in PRODUCTION:return "freight" if faction=="spacex" else "sawmill"
 if role in RURAL:return "smallholding" if role=="food" else "orchard"
 if role in RESIDENTIAL:return "green"
 if role=="waterworks":return "wetland"
 if role=="utility":return "solar"
 if role=="frontier":return "watch"
 return "trade" if role=="exchange" else "civic"

static func read()->Dictionary:
 var f:=FileAccess.open(PATH,FileAccess.READ)
 if f==null or f.get_length()<13 or f.get_length()>LIMIT or f.get_32()!=MAGIC:return {}
 var size:=f.get_32();var check:=f.get_32()
 if size<=0 or size>LIMIT:return {}
 var raw:=f.get_buffer(f.get_length()-12).decompress(size,FileAccess.COMPRESSION_ZSTD)
 if raw.size()!=size or (hash(raw)&0xffffffff)!=check:return {}
 var d:Variant=bytes_to_var(raw)
 return d if d is Dictionary else {}

static func native_person(model,p:Dictionary)->bool:
 var id:String=p.get("id","")
 if not id.begins_with("citizen-") or p.get("service","")!="" or p.get("occupation","")!="Resident" or p.get("knowledge",[])!=["neighbors"] or not p.get("talked",[]).is_empty():return false
 var data=model.investigation
 var h:=absi(id.hash()+int(model.world_seed))
 var ordinal:=floori(float(h)/float(data.FIRST.size()))
 return p.get("name","")=="%s %s"%[data.FIRST[h%data.FIRST.size()],data.LAST[ordinal%data.LAST.size()]]

static func rejected(detail:String)->bool:
 push_warning("V7 atlas validation: "+detail)
 return false

static func install(model)->bool:
 var pack=model.world_pack
 if pack.layout_id!=Inner.V6_ID:return rejected("base layout")
 var d=read()
 if d.get("base")!=Inner.V6_ID or d.get("stamp")!=pack.root_stamp or d.get("seed")!=model.world_seed:return rejected("source checksum or seed")
 if not d.get("plans") is Dictionary or d.plans.size()!=49 or not d.get("sites") is Array or d.sites.size()>700 or not d.get("rehomes") is Dictionary or d.rehomes.size()>3500:return rejected("top-level schema")
 var identity={}
 var new_lots={}
 var old_by_cell={}
 var old_lots={}
 var households={}
 var work_at={}
 var incoming={}
 var incoming_work={}
 var stocks:Dictionary=model.civilians.home_counts
 var building_work:Dictionary=model.civilians.work_counts
 var buildings:Dictionary=model.civilians.buildings
 var base_lots:Dictionary=Inner.read_pack(Inner.V6_PATH).get("lots",{})
 for zone:String in d.plans:
  var bp:Dictionary=model.district_blueprints.get(zone,{})
  if bp.is_empty() or d.plans[zone].template!=bp.template_id or d.plans[zone].kind!=kind(bp.role,bp.template_id,bp.faction):return rejected("canonical profile mismatch")
 for id:String in d.rehomes:
  var source:Dictionary=buildings.get(id,{})
  var dest:Dictionary=buildings.get(d.rehomes[id],{})
  if source.get("type")!="house" or dest.get("type")!="house" or base_lots.has(id) or d.rehomes.has(dest.id):return rejected("invalid housing transfer")
  if not id.begins_with("building-") or source.has("district_use") or source.has("civic_kind"):return rejected("protected housing")
  var c:=Inner.cell(source.rect.position)
  var zone:String=model.province(c)
  if zone!=model.province(Inner.cell(dest.rect.position)) or d.plans[zone].kind not in FIELD:return rejected("housing crosses district")
  if not old_by_cell.has(c):old_by_cell[c]={}
  old_by_cell[c][id]=true;old_lots[id]=source
  incoming[dest.id]=int(incoming.get(dest.id,stocks.get(dest.id,0)))+int(stocks.get(id,0))
  if incoming[dest.id]>MAX_AT_HOME:return rejected("house capacity")
  incoming_work[dest.id]=int(incoming_work.get(dest.id,building_work.get(dest.id,0)))+int(building_work.get(id,0))
  if incoming_work[dest.id]>8:return rejected("home-work capacity")
 for p:Dictionary in model.investigation.people.values():
  var home:String=p.get("home_building","")
  var work:String=p.get("workplace","")
  if d.rehomes.has(work):
   if not native_person(model,p):return rejected("authored work assignment")
   if not work_at.has(work):work_at[work]=[]
   work_at[work].append(p)
  if not d.rehomes.has(home):continue
  if not native_person(model,p):return rejected("authored household")
  if not households.has(home):households[home]=[]
  households[home].append(p)
 for id:String in d.rehomes:
  if households.get(id,[]).size()!=int(stocks.get(id,0)) or work_at.get(id,[]).size()!=int(building_work.get(id,0)):return rejected("roster total mismatch")
 var segments=[]
 var street_nodes={}
 for site:Dictionary in d.sites:
  var z:String=site.get("zone","")
  if not d.plans.has(z) or site.get("kind")!=d.plans[z].kind or not site.get("pad") is Rect2 or not site.get("lots") is Array or not site.get("props") is Array or not site.get("road") is Array:return rejected("site schema")
  var pad:Rect2=site.pad
  if not pad.has_area() or pad.size.length()>1150. or model.flooded(pad):return rejected("invalid pad")
  var c:=Inner.cell(pad.position)
  if c!=Inner.cell(pad.end-Vector2.ONE) or model.province(c)!=z:return rejected("pad leaves chunk or district")
  var nsite=site.duplicate()
  nsite["roads"]=[]
  if not site.road.is_empty():
   if site.road.size()<2 or site.road.size()>5 or not site.road[0] is Vector2:return rejected("road schema")
   var graph:AStar2D=model.country.graph
   var node:int=graph.get_closest_point(site.road[0])
   if node<0 or graph.get_point_position(node).distance_to(site.road[0])>.1:
    return rejected("access has no existing graph anchor: %s %s"%[z,site.road[0]])
   for i in range(1,site.road.size()):
    var a:Vector2=graph.get_point_position(node) if i==1 else site.road[i-1]
    var b:Vector2=site.road[i];var w:float=site.width
    if not b.is_finite() or a.distance_to(b)>490. or a.distance_to(b)<30. or model.province(Inner.cell(a))!=z or model.province(Inner.cell(b))!=z:return rejected("unbounded or disconnected segment")
    var e={"a":a,"b":b,"width":w,"kind":site.kind}
    if i==1:e["root_id"]=node
    segments.append(e);nsite.roads.append(e)
    for k:Vector2i in Inner.area(Inner.box(a,b,w*.5+22.)):
     if not street_nodes.has(k):street_nodes[k]=[]
     street_nodes[k].append(e)
  if not identity.has(c):identity[c]=[]
  identity[c].append(nsite)
  for b:Dictionary in site.lots:
   if not b.get("rect") is Rect2 or not b.get("role") in District.SIZES or not b.get("turn") in [0,1,2,3]:return rejected("building schema")
   var r:Rect2=b.rect
   if Inner.cell(r.position)!=Inner.cell(r.end-Vector2.ONE) or model.province(Inner.cell(r.position))!=z or model.flooded(r):return rejected("lot leaves chunk or district")
   var id:String=b.get("id","")
   if not id.begins_with("v7-estate-") or buildings.has(id) or new_lots.has(id):return rejected("building identity conflict")
   new_lots[id]={"spec":b,"faction":d.plans[z].faction}
 # All validation precedes mutation; failed data cannot leave half a world.
 for c:Vector2i in old_by_cell:
  var page:Dictionary=model.chunks[c].duplicate()
  page.buildings=page.buildings.filter(func(b):return not old_by_cell[c].has(b.get("id","")))
  model.chunks[c]=page
 for id:String in d.rehomes:
  var target_id:String=d.rehomes[id]
  var dest:Dictionary=buildings[target_id]
  model.civilians.rooms.erase(id);model.civilians.rooms.erase(target_id)
  var dest_door:Vector2=model.civilians.door(dest)
  var dest_cell:=Inner.cell(dest.rect.position)
  var slot:int=stocks.get(target_id,0)
  for p:Dictionary in households.get(id,[]):
   var edits={"home_building":target_id,"home_cell":dest_cell,"home_slot":slot};slot+=1
   if p.get("indoors_at","")==id or old_lots[id].rect.grow(110.).has_point(p.position):
    if p.get("indoors_at","")==id:edits.indoors_at=target_id
    model.investigation.move_person(p,dest_door)
    edits.position=dest_door;edits.cell=Inner.cell(dest_door);edits.district=model.investigation.district(edits.cell)
   p.merge(edits,true)
   var baseline:Dictionary=pack.inner_people.get(p.id,{})
   baseline.merge(edits,true);pack.inner_people[p.id]=baseline
  stocks[target_id]=slot;stocks.erase(id)
  var worker_slot:int=building_work.get(target_id,0)
  for p:Dictionary in work_at.get(id,[]):
   var edits={"workplace":target_id,"work_slot":worker_slot};worker_slot+=1
   if p.get("indoors_at","")==id or old_lots[id].rect.grow(110.).has_point(p.position):
    if p.get("indoors_at","")==id:edits.indoors_at=target_id
    model.investigation.move_person(p,dest_door)
    edits.position=dest_door;edits.cell=Inner.cell(dest_door);edits.district=model.investigation.district(edits.cell)
   p.merge(edits,true)
   var baseline:Dictionary=pack.inner_people.get(p.id,{})
   baseline.merge(edits,true);pack.inner_people[p.id]=baseline
  building_work[target_id]=worker_slot;building_work.erase(id);buildings.erase(id)
 for id:String in new_lots:
  var v:Dictionary=new_lots[id];var b:Dictionary=v.spec
  var c:=Inner.cell(b.rect.position)
  var lot:=District.building(model,c,b.rect,v.faction,b.role,id.hash(),false,b.turn)
  lot.id=id;lot.regional_style=v.faction;lot.regional_variant=posmod(id.hash(),12);lot.visible_entrance=true
  lot["identity_role"]=b.role
  # The Timber-yard uses existing authored factory roof; no portal/merchant
  # is fabricated and no economy is injected for these vacant storage sheds.
  if b.role=="sawmill" and v.faction=="redneck":lot["identity_roof"]="district_beaver/sawmill"
  if b.role=="shed":lot["identity_roof"]="district_hamlet/shed"
  lot["v7_empty"]=true
  buildings[id]=lot
  var page:Dictionary=model.chunks[c].duplicate()
  page.buildings=page.buildings.duplicate();page.buildings.append(lot);model.chunks[c]=page
 var country=model.country
 for e:Dictionary in segments:
  var a:int=e.root_id if e.has("root_id") else country._preview_point(e.a);var b:int=country._preview_point(e.b)
  var blend:=0.
  if e.has("root_id"):
   for neighbor:int in country.graph.get_point_connections(a):
    var existing:Dictionary=country.segments.get(Vector2i(mini(a,neighbor),maxi(a,neighbor)),{})
    if not existing.has("identity_surface"):blend=maxf(blend,float(existing.get("width",56.))*.5)
  country._preview_add_edge(a,b,e.width,true)
  var edge:Dictionary=country.segments[Vector2i(mini(a,b),maxi(a,b))]
  edge["identity_surface"]="gravel_farm" if e.kind in FIELD else "freight_apron"
  if blend>0.:
   edge["identity_blend"]=minf(blend,a_distance(e)*.45)
   edge["identity_start"]=e.a
 country._preview_reindex()
 model.civilians.rebuild_resident_index()
 pack.identity_sites=identity;pack.identity_roads=street_nodes
 pack.cache.clear();pack.layout_id=ID
 return true

static func a_distance(row:Dictionary)->float:
 return Vector2(row.a).distance_to(row.b)

static func decorate(page:Dictionary,sites:Array,roads:Array)->Dictionary:
 if page.has("identity_sites"):return page
 page.identity_sites=sites
 page.identity_roads=roads
 var footprints:Array=[]
 for b:Dictionary in page.buildings:
  if b.get("v7_empty",false):footprints.append(b.rect.grow(10.))
 for s:Dictionary in sites:footprints.append(s.pad)
 page.props=page.props.filter(func(x):
  if x.get("district_market_stall",false):return true
  var r:=Obstacles.prop_bounds(x)
  for area:Rect2 in footprints:
   if r.intersects(area):return false
  for e:Dictionary in roads:
   if District.collision_with_route(r,e,e.width*.5+16.):return false
  return true)
 page.regional_details=page.get("regional_details",[]).filter(func(x):return not footprints.any(func(r):return r.intersects(x.rect)))
 page.regional_yards=page.get("regional_yards",[]).filter(func(x):return not footprints.any(func(r):return r.intersects(x.rect)))
 for s:Dictionary in sites:page.props.append_array(s.props)
 return page

static func draw(canvas,page:Dictionary)->void:
 var sites:Array=page.get("identity_sites",[])
 for s in sites:
  var r:Rect2=s.pad
  var category:String=s.kind
  if category in FIELD:
   # Long strips follow the parcel axis; leave working space between them.
   var soil:=Color("8f805c") if category=="smallholding" else Color("8a8961")
   var end:=int(r.size.x) if s.axis==0 else int(r.size.y)
   for step in range(0,end-10,23):
    var row:=Rect2(r.position+Vector2(step,0),Vector2(minf(17.,end-step),r.size.y)) if s.axis==0 else Rect2(r.position+Vector2(0,step),Vector2(r.size.x,minf(17.,end-step)))
    canvas.draw_rect(row,Color(soil,.37 if step%46==0 else .22))
  elif category in YARDS:
   var concrete:=Color("929c9f") if category=="freight" else Color("989084") if category=="sawmill" else Color("96998d")
   var grain:=Street.texture()
   if s.road.size()>=2:
    var end:Vector2=s.road[-1]
    var join:=end.clamp(r.position+Vector2.ONE*9.,r.end-Vector2.ONE*9.)
    var strip:=Rect2(end.min(join),end.max(join)-end.min(join)).grow(32.)
    var bounds:=Rect2(Vector2(page.cell)*800.,Vector2.ONE*800.)
    var clip:=strip.intersection(bounds)
    if clip.has_area():canvas.draw_texture_rect(grain,clip,true,concrete.darkened(.055))
   canvas.draw_texture_rect(grain,r,true,concrete)
   for step in range(84,int(r.size.x)-12,84):
    canvas.draw_line(r.position+Vector2(step,3),r.position+Vector2(step,r.size.y-3.),Color("6d7476"),1.)
   for step in range(72,int(r.size.y)-12,72):
    canvas.draw_line(r.position+Vector2(3,step),r.position+Vector2(r.size.x-3.,step),Color("6d7476"),1.)
   canvas.draw_rect(r.grow(-4.),Color(concrete.lightened(.38),.70),false,1.1)
   if category in ["freight","sawmill"]:
    if s.axis==0:
     for step in range(22,int(r.size.x)-14,42):
      canvas.draw_line(r.position+Vector2(step,11),r.position+Vector2(step,39),Color("c6aa64"),2.)
    else:
     for step in range(22,int(r.size.y)-14,42):
      canvas.draw_line(r.position+Vector2(11,step),r.position+Vector2(39,step),Color("c6aa64"),2.)
    canvas.draw_line(r.position+r.size*Vector2(.16,.88),r.position+r.size*Vector2(.84,.88),Color("a7a29a"),1.0)
  elif category=="green":
   canvas.draw_rect(r,Color(.39,.49,.30,.42))
   var lane=Rect2(r.position+Vector2(0,r.size.y*.48),Vector2(r.size.x,11.))
   canvas.draw_texture_rect(Street.texture(),lane,true,Color("a79776"))
