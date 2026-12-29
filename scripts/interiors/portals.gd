extends RefCounted
## Analytic index over world-data buildings. It does not create Nodes, load
## building scenes, mutate the generator, or make actors visible outside.
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const BuildingGeometry=preload("res://scripts/world/building_geometry.gd")
const CELL:=800.0
const RADIUS:=76.0
const ACTOR_CLEARANCE:=19.0
const THRESHOLD_LAYER:=256
const LABEL={
 "house":"Дом","cabin":"Хижина","mansion":"Усадьба","tavern":"Таверна",
 "shop":"Магазин","workshop":"Мастерская","barn":"Амбар","hq":"Штаб",
 "lodge":"Бобровый дом","bunkhouse":"Общежитие","sawmill":"Лесопилка",
 "farmhouse":"Фермерский дом","cottage":"Коттедж","sx_hangar":"Ангар",
 "sx_lab":"Лаборатория","izba":"Изба","shed":"Сарай","chapel":"Часовня",
 "archive":"Архив","armory":"Оружейная",
 "police":"Полицейское управление","hospital":"Больница","civil_admin":"Гражданская администрация"
}
const OUTCAST_LABEL={"lodge":"Пристанище изгоев","archive":"Архив изгоев","chapel":"Часовня изгоев"}
const FACTIONS={"beaver":"бобров","spacex":"SpaceX","redneck":"лесорубов","outcast":"изгоев","neutral":"нейтралов"}
# Legacy worlds retain the directly shared Dictionary API. Fixed-world callers
# should use at(), in_door_cell() and query(); exhaustive by_id is an on-demand
# diagnostic snapshot, never a permanent map-wide allocation.
var _eager:Dictionary={}
var by_id:Dictionary:
 get:
  if not _fixed:return _eager
  var snapshot:Dictionary={}
  for entry:Dictionary in query():snapshot[entry.id]=entry
  return snapshot
var _cells:Dictionary={}
var _fixed:=false
var _model_ref:WeakRef
var _door_refs:Dictionary={}
var _door_cache:Dictionary={}
const DOOR_CACHE_LIMIT:=36
var _lot_refs:=PackedInt64Array()
var _refs_in_order:=true
var _special_refs:Dictionary={}
var _special_entries:Dictionary={}
const LOT_STRIDE:=65536

func setup(model)->void:
 _eager.clear();_cells.clear();_door_refs.clear();_door_cache.clear();_lot_refs.clear();_special_refs.clear();_special_entries.clear()
 _refs_in_order=true
 _fixed=model.get("world_pack")!=null
 _model_ref=weakref(model)
 var pinned_ids:Dictionary={}
 if _fixed:
  # The guard-post installer decorates these few entries in place. Keep their
  # object identity just like the eager registry; normal lots are reconstructed.
  for row in model.world_pack.guard_plots:pinned_ids[row.id]=true
 for cell:Vector2i in model.chunks:
  var buildings:Array=model.chunks[cell].get("buildings",[])
  for index in buildings.size():
   var b:Dictionary=buildings[index]
   if not _fixed:
    _register(_entry(model,cell,index,b))
    continue
   var ref:int=(cell.y*model.chunk_count+cell.x)*LOT_STRIDE+index
   if index==0 and not _lot_refs.is_empty() and ref<_lot_refs[-1]:_refs_in_order=false
   _lot_refs.append(ref)
   var bucket:=Vector2i(((b.rect.position+_local_door(b))/CELL).floor())
   if not _door_refs.has(bucket):_door_refs[bucket]=PackedInt64Array()
   _door_refs[bucket].append(ref)
   if b.has("civic_kind"):_special_refs[str(b.id)]=ref
   else:
    # Relocated V3 homes keep their canonical original ID for occupants, locks,
    # jobs and saves. The door buckets still refer to the current physical cell.
    var indexed_id:=_lot_id(cell,index)
    var id:=str(b.get("id",_lot_id(cell,b.get("portal_original_index",index))))
    if id!=indexed_id:_special_refs[id]=ref
    if pinned_ids.erase(id):_special_entries[ref]=_entry(model,cell,index,b)
 # Strategy HQs are real building nodes but are not part of chunks.buildings.
 for province:String in model.bases:
  var base:Dictionary=model.bases[province]
  var rect:Rect2=base.rect
  var cell:Vector2i=base.cell
  var faction:String=model.owner_at(cell)
  var door:=Vector2(rect.get_center().x,rect.end.y)
  var administration:Dictionary=model.civic_sites.get(province,{}).get("civil_admin",{})
  var shared:bool=administration.get("shared_hq",false)
  _register({
   "id":"hq-"+province,"kind":"civil_admin" if shared else "hq","role":"hq",
   "label":"Штаб · Администрация" if administration.has("previous_site") else "Администрация при штабе" if shared else _hq_label(faction),"cell":cell,
   "province":province,"faction":faction,"door":door,"approach":base.entrance,"normal":Vector2.DOWN,
   "radius":RADIUS,"seed":model.cell_seed(cell,976),"rect":rect,"building":base
  })

static func _lot_id(cell:Vector2i,index:int)->String:
 return "building-%d-%d-%d"%[cell.x,cell.y,index]

static func _role(b:Dictionary)->String:
 if b.has("civic_kind"):return str(b.civic_kind)
 return str(b.get("campaign_role",b.get("outcast_role",b.get("district_role",b.get("beaver_dam_role",b.get("hamlet_role",""))))))

static func _kind(b:Dictionary,role:String)->String:
 # The campaign's physical shop prop may use the generic barn footprint.
 if role=="shop" or b.has("civic_kind"):return role
 return str(b.get("type","house"))

func _entry(model,cell:Vector2i,index:int,b:Dictionary)->Dictionary:
 var id:=str(b.get("id",_lot_id(cell,b.get("portal_original_index",index))))
 var role:=_role(b)
 var kind:=_kind(b,role)
 var label:String=LABEL.get(role,LABEL.get(kind,"Здание"))
 if b.has("outcast_role"):label=OUTCAST_LABEL.get(role,label)
 var door:Vector2=b.rect.position+_local_door(b)
 var direction:=Orientation.facing(b)
 var civic_site:Dictionary=b.get("civic_site",{})
 return {"id":id,"kind":kind,"role":role,"label":label,"cell":cell,
  "province":model.province(cell),"faction":"outcast" if b.has("outcast_role") else model.owner_at(cell),
  "door":door,"approach":civic_site.get("approach",door+direction*30.0),"normal":direction,"radius":RADIUS,
  "seed":int(b.get("seed",model.cell_seed(cell,index))),"rect":b.rect,"building":b}

func _cell_of(ref:int,side:int)->Vector2i:
 var slot:=ref/LOT_STRIDE
 return Vector2i(slot%side,slot/side)

func _from_ref(model,ref:int)->Dictionary:
 if _special_entries.has(ref):return _special_entries[ref]
 var cell:=_cell_of(ref,model.chunk_count)
 var index:=ref%LOT_STRIDE
 return _entry(model,cell,index,model.chunks[cell].buildings[index])

## Door-cell coordinates can differ from the lot's home chunk. Use the actual
## door bucket, so doorways at a chunk edge retain exactly the same activation.
func in_door_cell(cell:Vector2i)->Array:
 if not _fixed:return _cells.get(cell,[])
 if _door_cache.has(cell):return _door_cache[cell]
 if not _door_refs.has(cell) and not _cells.has(cell):return []
 var model=_model_ref.get_ref()
 if model==null:return []
 var entries:Array=[]
 for ref:int in _door_refs.get(cell,PackedInt64Array()):
  entries.append(_from_ref(model,ref))
 entries.append_array(_cells.get(cell,[])) # The eager companion holds HQs only.
 if _door_cache.size()>=DOOR_CACHE_LIMIT:_door_cache.erase(_door_cache.keys()[0])
 _door_cache[cell]=entries
 return entries

## Indexed metadata query used by market/map/job UI. Distances are measured to
## the actual approach, not the lot's chunk centre or the nearest street.
func query(kinds:Array=[],roles:Array=[],origin:=Vector2.INF,radius:=INF,known_cells:Variant=null)->Array:
 var result:Array=[]
 var filtered:=not kinds.is_empty() or not roles.is_empty()
 var finite_range:=origin.is_finite() and is_finite(radius)
 if finite_range and radius<0.0:return result
 var radius_sq:=radius*radius
 if _fixed:
  var model=_model_ref.get_ref()
  if model==null:return result
  # Fixed release lots are encoded in ascending owner-cell order. At first
  # street zoom, only resolve entries from discovered cells (not their door
  # buckets: a door can physically fall across the owner's chunk border).
  var refs:=_lot_refs
  var use_subset:bool=known_cells!=null and _refs_in_order and known_cells.size()<=maxi(16,refs.size()/16)
  if use_subset:
   refs=PackedInt64Array()
   for cell:Vector2i in known_cells:
    if not known_cells[cell] or cell.x<0 or cell.y<0 or cell.x>=model.chunk_count or cell.y>=model.chunk_count:continue
    var first:int=(cell.y*model.chunk_count+cell.x)*LOT_STRIDE
    var i:=_lot_refs.bsearch(first)
    while i<_lot_refs.size() and _lot_refs[i]<first+LOT_STRIDE:
     refs.append(_lot_refs[i]);i+=1
   refs.sort()
  for ref:int in refs:
   if known_cells!=null and not use_subset and not known_cells.get(_cell_of(ref,model.chunk_count),false):continue
   var entry:Dictionary=_special_entries.get(ref,{})
   if entry.is_empty():
    var cell:=_cell_of(ref,model.chunk_count)
    var index:=ref%LOT_STRIDE
    var b:Dictionary=model.chunks[cell].buildings[index]
    var role:=_role(b)
    if filtered and _kind(b,role) not in kinds and role not in roles:continue
    if finite_range:
     var civic_site:Dictionary=b.get("civic_site",{})
     var point:Vector2=civic_site.get("approach",b.rect.position+_local_door(b)+Orientation.facing(b)*30.0)
     if point.distance_squared_to(origin)>radius_sq:continue
    entry=_entry(model,cell,index,b)
   if filtered and entry.kind not in kinds and entry.role not in roles:continue
   if finite_range and Vector2(entry.approach).distance_squared_to(origin)>radius_sq:continue
   result.append(entry)
 # On non-fixed maps this holds all entries; on World30 only the ~49 HQs.
 for entry:Dictionary in _eager.values():
  if known_cells!=null and not known_cells.get(entry.cell,false):continue
  if filtered and entry.kind not in kinds and entry.role not in roles:continue
  if finite_range and Vector2(entry.approach).distance_squared_to(origin)>radius_sq:continue
  result.append(entry)
 return result

func _local_door(b:Dictionary)->Vector2:
 # Current lot metadata is synchronized with rendered geometry. Preview/old
 # worlds can mirror without metadata, so let the same geometry derive it.
 if not b.has("entrance_local") and b.get("district_mirror",false):
  var geometry:=BuildingGeometry.new()
  geometry.setup(b)
  return geometry.door_position
 return Orientation.local_door(b)

func _register(portal:Dictionary)->void:
 _eager[portal.id]=portal
 var bucket:=Vector2i((Vector2(portal.door)/CELL).floor())
 if not _cells.has(bucket):_cells[bucket]=[]
 _cells[bucket].append(portal)

func _hq_label(faction:String)->String:
 return "Штаб "+String(FACTIONS.get(faction,"провинции"))

func at(id:String)->Dictionary:
 var entry:Dictionary=_eager.get(id,{})
 if _fixed and entry.is_empty():
  var model=_model_ref.get_ref()
  if model==null:return {}
  if _special_refs.has(id):entry=_from_ref(model,_special_refs[id])
  elif id.begins_with("building-"):
   var parts:=id.split("-",true,4)
   if parts.size()!=4 or not parts[1].is_valid_int() or not parts[2].is_valid_int() or not parts[3].is_valid_int():return {}
   var cell:=Vector2i(int(parts[1]),int(parts[2]))
   var index:=int(parts[3])
   var lots:Array=model.chunks.get(cell,{}).get("buildings",[])
   if index<0 or index>=lots.size() or lots[index].has("civic_kind") or id!=str(lots[index].get("id",_lot_id(cell,lots[index].get("portal_original_index",index)))):return {}
   entry=_special_entries.get((cell.y*model.chunk_count+cell.x)*LOT_STRIDE+index,{})
   if entry.is_empty():entry=_entry(model,cell,index,lots[index])
 if entry.is_empty() or entry.building.get("destroyed",false):return {}
 return entry

## Resolve a safe step-out point from the identical world collision query
## used by existing player navigation. A parked object can force a small
## apron offset; the entrance and ID themselves don't move.
func resolve(level,id:String,from_point:=Vector2.INF)->Dictionary:
 var entry:=at(id)
 if entry.is_empty():return {}
 var approach:=_safe_approach(level,entry,from_point)
 if not approach.is_finite():return {}
 var result:=entry.duplicate()
 result.approach=approach
 if is_instance_valid(level.game) and is_instance_valid(level.game.strategy):
  var state=level.game.strategy.state
  if state.has_outcast_occupation(entry.province) and entry.role!="hq":
   result.faction="outcast"
   result.role=result.building.get("outcast_role",result.building.get("occupation_role",entry.role))
   result.label=OUTCAST_LABEL.get(result.role,entry.label)
  if entry.role=="hq":
   result.faction=state.territories.get(entry.province,{}).get("owner",entry.faction)
   if entry.kind=="hq":result.label=_hq_label(result.faction)
 return result

func nearby(level,point:Vector2)->Dictionary:
 var best:Dictionary={}
 var distance:=INF
 var cell:=Vector2i((point/CELL).floor())
 for y in range(cell.y-1,cell.y+2):
  for x in range(cell.x-1,cell.x+2):
   for entry:Dictionary in in_door_cell(Vector2i(x,y)):
    var delta:Vector2=point-Vector2(entry.door)
    var d:=delta.length_squared()
    if d>float(entry.radius)*float(entry.radius) or delta.dot(entry.normal)<-9.0:continue
    if d>distance or (d==distance and not best.is_empty() and String(entry.id)>=String(best.id)):continue
    var live:=resolve(level,entry.id,point)
    if live.is_empty() or not _open_segment(level,point,live.approach):continue
    distance=d;best=live
 return best

func _safe_approach(level,entry:Dictionary,from_point:=Vector2.INF)->Vector2:
 var desired:Vector2=entry.approach
 var normal:Vector2=entry.normal
 var side:=normal.orthogonal()
 var threshold:Vector2=entry.door
 # A precinct car occupies the centre of its apron. Choose a real
 # pavement edge before the parked car has even streamed into physics.
 # Keep the approach on the side the player came from, never through it.
 if entry.kind=="police":
  var bay:Rect2=entry.building.get("civic_site",{}).get("parking",Rect2())
  if bay.has_area():
   var first:float=-1.0 if from_point.is_finite() and (from_point-threshold).dot(side)<0.0 else 1.0
   for side_sign:float in [first,-first]:
    for reach:float in [55.5,60.,64.,68.,71.]:
     for rise:float in [32.,24.,40.]:
      var apron:=threshold+normal*rise+side*(reach*side_sign)
      if apron.distance_squared_to(threshold)>RADIUS*RADIUS or bay.grow(ACTOR_CLEARANCE).has_point(apron):continue
      if not level.blocked(apron,ACTOR_CLEARANCE):return apron
   return Vector2.INF
 if not level.blocked(desired,ACTOR_CLEARANCE):return desired
 for depth:float in [32.0,45.0,58.0,66.0]:
  for side_offset:float in [0.0,13.0,-13.0,26.0,-26.0]:
   var candidate:=threshold+normal*depth+side*side_offset
   if not level.blocked(candidate,ACTOR_CLEARANCE):return candidate
 return Vector2.INF

func _open_segment(level,a:Vector2,b:Vector2)->bool:
 # Bounded sample distance < support for the thinnest generated wall (8u).
 # Check only nearby candidates and avoid per-frame physics query allocation.
 var n:=ceili(a.distance_to(b)/5.0)
 for i in range(1,n):
  if level.blocked(a.lerp(b,float(i)/float(n)),1.0):return false
 return true
