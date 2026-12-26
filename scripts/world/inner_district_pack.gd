extends RefCounted
## Applies a compact, optional offline delta to the verified V3 atlas.
const BASE="world30-s60-g12-neighborhoods-v3"
const ID="world30-s60-g12-inner-districts-v4"
const V5_ID="world30-s60-g12-inner-districts-v5"
const V6_ID="world30-s60-g12-inner-districts-v6"
const MAGIC=0x34444d42
const PATH="res://assets/world30/inner-districts.bmd"
const V5_PATH="res://assets/world30/inner-districts-v5.bmd"
const V6_PATH="res://assets/world30/inner-districts-v6.bmd"
const LIMIT=12000000
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Road=preload("res://scripts/world/district_roads.gd")
const Damage=preload("res://scripts/world/obstacles.gd")
const Geometry=preload("res://scripts/world/campaign_districts.gd")

static func cell(p:Vector2)->Vector2i:return Vector2i((p/800.).floor())
static func area(r:Rect2)->Array[Vector2i]:
 var result:Array[Vector2i]=[]
 var a=cell(r.position);var b=cell(r.end)
 for y in range(a.y,b.y+1):
  for x in range(a.x,b.x+1):result.append(Vector2i(x,y))
 return result

static func box(a:Vector2,b:Vector2,padding:float)->Rect2:return Rect2(a.min(b),a.max(b)-a.min(b)).grow(padding)
static func row(items:Dictionary,key:Vector2i)->Dictionary:
 if not items.has(key):items[key]={"roads":[],"lots":[],"walks":[]}
 return items[key]

static func read_pack(path:String=PATH)->Dictionary:
 var f=FileAccess.open(path,FileAccess.READ)
 if f==null or f.get_length()<13 or f.get_length()>LIMIT or f.get_32()!=MAGIC:return {}
 var size=f.get_32();var check=f.get_32()
 if size<=0 or size>LIMIT:return {}
 var raw=f.get_buffer(f.get_length()-12).decompress(size,FileAccess.COMPRESSION_ZSTD)
 if raw.size()!=size or (hash(raw)&0xffffffff)!=check:return {}
 var d=bytes_to_var(raw)
 return d if d is Dictionary else {}

static func install(model,path:String=PATH,layout:String=ID)->bool:
 if [layout,path] not in [[ID,PATH],[V5_ID,V5_PATH],[V6_ID,V6_PATH]]:return false
 var pack=model.world_pack
 if pack==null or pack.layout_id!=BASE:return false
 var d=read_pack(path)
 if d.get("base")!=BASE or d.get("stamp")!=pack.root_stamp or d.get("seed")!=model.world_seed:return false
 if not d.get("edges") is Array or not d.get("lots") is Dictionary or not d.get("paths") is Dictionary or not d.get("neighborhoods") is Array:return false
 if d.edges.size()>20000 or d.lots.size()>10000 or d.lots.is_empty() or d.neighborhoods.is_empty():return false
 var props:Dictionary={}
 for id in d.lots:
  var plan:Dictionary=d.lots[id]
  var b:Dictionary=model.civilians.buildings.get(id,{})
  if b.is_empty() or b.type!="house" or not plan.get("pos") is Vector2 or not plan.pos.is_finite() or not plan.get("source") is Vector2 or not plan.source.is_finite():return false
  if not plan.get("turn") is int or plan.turn<0 or plan.turn>3 or not plan.get("door") is Vector2 or not plan.get("normal") is Vector2:return false
  var r=Rect2(plan.pos,Orientation.size_of(plan.source,plan.turn))
  var z:Vector2i=model.topology.zone(cell(r.position))
  if z.x<0 or z!=model.topology.zone(cell(b.rect.position)) or cell(r.position)!=cell(r.end-Vector2.ONE) or model.flooded(r):return false
  for c in area(r.grow(18.)):row(props,c).lots.append(r)
 for e in d.edges:
  if not e.get("a") is Vector2 or not e.get("b") is Vector2 or not e.a.is_finite() or not e.b.is_finite() or not e.get("local") is bool or not e.get("w") is float:return false
  var span:float=e.a.distance_to(e.b)
  if span<1. or span>482. or e.w<55. or e.w>110.:return false
  var z:Vector2i=model.topology.zone(cell(e.a))
  if z.x<0 or z!=model.topology.zone(cell(e.b)):return false
  var edge={"a":e.a,"b":e.b,"width":e.w,"local":e.local}
  for c in area(box(e.a,e.b,e.w*.5+23.)):row(props,c).roads.append(edge)
 for c in d.paths:
  if not c is Vector2i or not model.topology.core.has_point(c) or not d.paths[c] is Array:return false
  for w in d.paths[c]:
   if not w.get("a") is Vector2 or not w.get("b") is Vector2 or not w.a.is_finite() or not w.b.is_finite() or w.a.distance_to(w.b)>95.:return false
   row(props,c).walks.append(w)
 var source:Dictionary={}
 var target:Dictionary={}
 var old:Dictionary={}
 for id in d.lots:
  var b:Dictionary=model.civilians.buildings[id]
  var plan:Dictionary=d.lots[id]
  var before=cell(b.rect.position);var after=cell(plan.pos)
  if not source.has(before):source[before]={}
  if not target.has(after):target[after]=[]
  old[id]={"door":model.civilians.door(b),"rect":b.rect}
  model.civilians.rooms.erase(id)
  b.rect=Rect2(plan.pos,Orientation.size_of(plan.source,plan.turn))
  b.district_turn=plan.turn;b.district_source_size=plan.source;b.entrance_local=plan.door;b.entrance_normal=plan.normal
  source[before][id]=true;target[after].append(b)
 for c in source:
  var page:Dictionary=model.chunks[c].duplicate()
  page.buildings=page.buildings.filter(func(b):return not source[c].has(b.get("id","")))
  model.chunks[c]=page
 for c in target:
  var page:Dictionary=model.chunks[c].duplicate()
  page.buildings=page.buildings.duplicate()
  page.buildings.append_array(target[c]);model.chunks[c]=page
 var roster:Dictionary={}
 for id in model.investigation.people:
  var p:Dictionary=model.investigation.people[id]
  var home:String=p.get("home_building","")
  var work:String=p.get("workplace","")
  if not d.lots.has(home) and not d.lots.has(work):continue
  var edit:Dictionary={}
  if d.lots.has(home):edit.home_cell=cell(d.lots[home].pos)
  var id_for_position=home if d.lots.has(home) and (old[home].rect.grow(70.).has_point(p.position) or p.get("indoors_at","")==home) else work if d.lots.has(work) and old[work].rect.grow(62.).has_point(p.position) else ""
  if not id_for_position.is_empty():
   var dest:Vector2=model.civilians.door(model.civilians.buildings[id_for_position])
   model.investigation.move_person(p,dest)
   edit.position=dest;edit.cell=cell(dest)
  if edit.is_empty():continue
  p.merge(edit,true);roster[id]=edit
 model.civilians.rebuild_resident_index()
 var country=model.country
 for e in d.edges:
  var a:int=country._preview_point(e.a);var b:int=country._preview_point(e.b)
  country._preview_add_edge(a,b,e.w,true)
  for p in [e.a,e.b]:
   var c=cell(p)
   if not country.junctions.has(c):country.junctions[c]={}
   country.junctions[c][p]=maxf(country.junctions[c].get(p,0.),e.w)
 pack.inner_props=props;pack.inner_people=roster
 pack.inner_neighborhoods=d.neighborhoods
 pack.cache.clear();pack.layout_id=layout
 return true

static func clear_decoration(rect:Rect2,config:Dictionary)->bool:
 for r:Rect2 in config.lots:
  if rect.intersects(r.grow(11.)):return false
 for e:Dictionary in config.roads:
  if Geometry.collision_with_route(rect,e,e.width*.5+17.):return false
 for e:Dictionary in config.walks:
  if Geometry.collision_with_route(rect,e,e.width*.5+6.):return false
 return true

static func dress_page(page:Dictionary,config:Dictionary)->Dictionary:
 if page.has("_inner_decorated"):return page
 page.props=page.props.filter(func(x):
  if x.get("district_market_stall",false):return true
  var body:Rect2=Damage.prop_bounds(x)
  var radius=float(x.get("regional_extent",0.0))*.43
  if radius>0.:body=body.merge(Rect2(x.position-Vector2.ONE*radius,Vector2.ONE*radius*2.))
  return clear_decoration(body,config))
 page.regional_details=page.get("regional_details",[]).filter(func(x):return clear_decoration(x.rect,config))
 page.regional_yards=page.get("regional_yards",[]).filter(func(x):return clear_decoration(x.rect,config))
 page["inner_street_config"]=config
 page["_inner_decorated"]=true
 return page

static func sidewalk_mesh(canvas,coord:Vector2i,cfg:Dictionary,theme:String)->void:
 var shape=Road.batch()
 var clip=Rect2(Vector2(coord)*800.,Vector2.ONE*800.)
 for e in cfg.roads:
  # Narrow farm approaches stay gravel; built streets receive full footways.
  if not e.local:continue
  Road.add_quad(shape,e.a,e.b,e.width+31.,clip)
  Road.add_disc(shape,e.a,(e.width+31.)*.5,clip)
  Road.add_disc(shape,e.b,(e.width+31.)*.5,clip)
 var color:Color=Color("929c9c") if theme=="spacex" else Color("b4a489") if theme=="redneck" else Color("ae9677") if theme=="beaver" else Color("9b977e")
 Road.submit(canvas,shape,Road.texture(),color)

static func entry_mesh(canvas,coord:Vector2i,cfg:Dictionary,theme:String)->void:
 var shape=Road.batch()
 var clip=Rect2(Vector2(coord)*800.,Vector2.ONE*800.)
 for w in cfg.walks:Road.add_quad(shape,w.a,w.b,w.width,clip)
 Road.submit(canvas,shape,Road.texture(),Color("b1b8b2") if theme=="spacex" else Color("ae997d"))
