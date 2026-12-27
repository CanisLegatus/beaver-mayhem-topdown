extends RefCounted
const Data=preload("res://scripts/world/world_data.gd")
# Task owns every generated object until the completed result is taken.
# The cancellation lock is the only mutable object shared across threads.
var _mutex:=Mutex.new()
var _cancelled:=false
func cancel()->void:
 _mutex.lock()
 _cancelled=true
 _mutex.unlock()
func cancelled()->bool:
 _mutex.lock()
 var value:=_cancelled
 _mutex.unlock()
 return value
func prepare(seed_value:int)->Dictionary:
 if cancelled():return {}
 var started:=Time.get_ticks_msec()
 var candidate=Data.new()
 candidate.generate(seed_value,11,false,cancelled)
 if cancelled():
  candidate.investigation.model=null
  candidate.generation_cancel=Callable()
  return {}
 return {"model":candidate,"generation_ms":Time.get_ticks_msec()-started}


# Index reconstruction, decompression, and I/O happen outside the scene thread.
func prepare_fixed(metropolis:bool=false,layout:String="",local_access:bool=true)->Dictionary:
 if cancelled():return {}
 var started:=Time.get_ticks_msec()
 var candidate=Data.new()
 var inner_layout=preload("res://scripts/world/inner_district_pack.gd")
 var identity=preload("res://scripts/world/district_identity.gd")
 var want_identity=metropolis and layout==identity.ID
 var inner_target=inner_layout.V6_ID if want_identity else layout
 var want_inner=metropolis and inner_target in [inner_layout.ID,inner_layout.V5_ID,inner_layout.V6_ID]
 var want_neighborhoods=metropolis and (layout==inner_layout.BASE or want_inner)
 var pack=preload("res://scripts/world/fixed_world_pack.gd").new()
 if not pack.open_into(candidate):return {"error":pack.failed}
 if metropolis:
  var target:String=pack.CityOverlay.FRONTAGE_ID if (layout.is_empty() or want_neighborhoods) else layout
  if not pack.install_metropolis(candidate,target):return {"error":pack.failed}
 if pack.layout_id==pack.CityOverlay.FRONTAGE_ID:
  var transit=preload("res://scripts/world/frontier_transit_pack.gd")
  if not transit.install(candidate,pack):
   return {"error":"Нет совместимых маршрутов Пустоши"}
  var civic=load("res://scripts/world/civic_buildings.gd")
  # Compile from the recovered legacy base before the civic owner applies
  # its exact hook. At final integration consolidate once on V2.
  if civic!=null and civic.has_method("consolidate_hq") and not civic.consolidate_hq(candidate):
   return {"error":"Нет проверенных штабов мегаполиса"}
  if local_access:
   # This optional companion is exact-atlas only; unsupported layouts remain untouched.
   preload("res://scripts/world/ash_street_pack.gd").install(candidate)
 if want_neighborhoods:
  var neighborhoods=load("res://scripts/world/neighborhood_pack.gd")
  if neighborhoods==null or neighborhoods.install(candidate).is_empty():return {"error":"Несовместимый атлас жилых кварталов"}
  pack=candidate.world_pack
  if want_inner and not inner_layout.install(candidate,inner_layout.V6_PATH if inner_target==inner_layout.V6_ID else inner_layout.V5_PATH if inner_target==inner_layout.V5_ID else inner_layout.PATH,inner_target):return {"error":"Несовместимый атлас внутренних улиц"}
 if want_identity and not identity.install(candidate):return {"error":"Несовместимый атлас районов V7"}
 if want_identity and preload("res://scripts/world/north_coast.gd").requested():
  candidate.north_coast_enabled=true
  candidate.north_coast_links=preload("res://scripts/world/north_coast.gd").attach_roads(candidate)
 # Derive the unchanged roster view before the first active frame, after
 # all atlas overlays have moved the homes. This worker owns the candidate.
 candidate.investigation.resident_home_buckets()
 var start:=Vector2i(candidate.spawn/800.)
 for y in range(start.y-1,start.y+2):
  for x in range(start.x-1,start.x+2):
   var cell:=Vector2i(x,y)
   if cancelled():return {}
   if candidate.topology.world.has_point(cell) and candidate.chunk_at(cell).is_empty():return {"error":pack.failed}
 return {"model":candidate,"generation_ms":Time.get_ticks_msec()-started}
