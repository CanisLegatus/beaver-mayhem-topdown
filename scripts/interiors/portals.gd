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
var by_id:Dictionary={}
var _cells:Dictionary={}

func setup(model)->void:
 by_id.clear();_cells.clear()
 for cell:Vector2i in model.chunks:
  var buildings:Array=model.chunks[cell].get("buildings",[])
  for index in buildings.size():
   var b:Dictionary=buildings[index]
   var id:=str(b.get("id","")) if b.has("civic_kind") else "building-%d-%d-%d"%[cell.x,cell.y,index]
   var role:=String(b.get("campaign_role",b.get("outcast_role",b.get("district_role",b.get("beaver_dam_role",b.get("hamlet_role",""))))))
   var kind:=String(b.get("type","house"))
   # The campaign's physical shop prop may use the generic barn footprint.
   if role=="shop":kind="shop"
   if b.has("civic_kind"):role=str(b.civic_kind);kind=role
   var label:String=LABEL.get(role,LABEL.get(kind,"Здание"))
   if b.has("outcast_role"):label=OUTCAST_LABEL.get(role,label)
   var door:Vector2=b.rect.position+_local_door(b)
   var direction:=Orientation.facing(b)
   var civic_site:Dictionary=b.get("civic_site",{})
   _register({
    "id":id,"kind":kind,"role":role,"label":label,"cell":cell,
    "province":model.province(cell),"faction":"outcast" if b.has("outcast_role") else model.owner_at(cell),
    "door":door,"approach":civic_site.get("approach",door+direction*30.0),"normal":direction,"radius":RADIUS,
    "seed":int(b.get("seed",model.cell_seed(cell,index))),"rect":b.rect,"building":b
   })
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
   "label":"Администрация при штабе" if shared else _hq_label(faction),"cell":cell,
   "province":province,"faction":faction,"door":door,"approach":base.entrance,"normal":Vector2.DOWN,
   "radius":RADIUS,"seed":model.cell_seed(cell,976),"rect":rect,"building":base
  })

func _local_door(b:Dictionary)->Vector2:
 # Current lot metadata is synchronized with rendered geometry. Preview/old
 # worlds can mirror without metadata, so let the same geometry derive it.
 if not b.has("entrance_local") and b.get("district_mirror",false):
  var geometry:=BuildingGeometry.new()
  geometry.setup(b)
  return geometry.door_position
 return Orientation.local_door(b)

func _register(portal:Dictionary)->void:
 by_id[portal.id]=portal
 var bucket:=Vector2i((Vector2(portal.door)/CELL).floor())
 if not _cells.has(bucket):_cells[bucket]=[]
 _cells[bucket].append(portal)

func _hq_label(faction:String)->String:
 return "Штаб "+String(FACTIONS.get(faction,"провинции"))

func at(id:String)->Dictionary:
 var entry:Dictionary=by_id.get(id,{})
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
   for entry:Dictionary in _cells.get(Vector2i(x,y),[]):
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
