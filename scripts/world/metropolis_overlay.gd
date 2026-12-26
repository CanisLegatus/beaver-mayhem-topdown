extends RefCounted
const PATH:="res://assets/world30/metropolis.bmc"
const ID:="world30-s60-g12-metropolis-v1"
const FRONTAGE_PATH:="res://assets/world30/metropolis-frontage.bmc"
const FRONTAGE_ID:="world30-s60-g12-metropolis-v2"
const NEIGHBORHOOD_ID:="world30-s60-g12-neighborhoods-v3"
const INNER_DISTRICTS_ID:="world30-s60-g12-inner-districts-v4"
const INNER_THROUGH_STREETS_ID:="world30-s60-g12-inner-districts-v5"
const INNER_REPLAN_ID:="world30-s60-g12-inner-districts-v6"
const DISTRICT_IDENTITY_ID:="world30-s60-g12-district-identity-v7"
static func has_frontage(layout:String)->bool:
 return layout in [FRONTAGE_ID,NEIGHBORHOOD_ID,INNER_DISTRICTS_ID,INNER_THROUGH_STREETS_ID,INNER_REPLAN_ID,DISTRICT_IDENTITY_ID]
const MAGIC:=0x31544d42
const LIMIT:=33554432
var city:Dictionary={}
var pages:Dictionary={}
var people:Dictionary={}

func open_into(model, base_id:String, base_stamp:int, layout:String=FRONTAGE_ID)->bool:
 if layout not in [ID,FRONTAGE_ID]:return false
 var f:=FileAccess.open(PATH if layout==ID else FRONTAGE_PATH,FileAccess.READ)
 if f==null or f.get_length()<13 or f.get_length()>LIMIT or f.get_32()!=MAGIC:return false
 var size:=f.get_32();var check:=f.get_32()
 if size<=0 or size>LIMIT:return false
 var raw:=f.get_buffer(f.get_length()-12).decompress(size,FileAccess.COMPRESSION_ZSTD)
 if raw.size()!=size or (hash(raw)&0xffffffff)!=check:return false
 var d:Variant=bytes_to_var(raw)
 if not d is Dictionary or d.get("id")!=layout or d.get("base_id")!=base_id or d.get("base_stamp")!=base_stamp:return false
 if not d.get("city") is Dictionary or not d.get("pages") is Dictionary or not d.get("people") is Dictionary or not d.get("road") is Dictionary:return false
 if d.pages.size()<5 or d.pages.size()>256:return false
 for c:Vector2i in d.pages:
  if not model.topology.world.has_point(c) or not d.pages[c].get("lots") is Array or not d.pages[c].get("props") is Array:return false
 for id:int in d.road.points:
  if model.country.graph.has_point(id):return false
 for edge:Vector2i in d.road.add:
  if not (model.country.graph.has_point(edge.x) or d.road.points.has(edge.x)) or not (model.country.graph.has_point(edge.y) or d.road.points.has(edge.y)):return false
 city=d.city;pages=d.pages;people=d.people
 for c:Vector2i in pages:
  var live:Dictionary=model.chunks[c].duplicate()
  live.buildings=live.buildings.duplicate()
  for b:Dictionary in pages[c].lots:
   live.buildings.append(b);model.civilians.buildings[b.id]=b
   if model.civilians.SERVICES.has(b.type):model.civilians.service_posts[b.id]=b
  live.metropolis_role=pages[c].role
  model.chunks[c]=live
 var g:AStar2D=model.country.graph
 for id:int in d.road.points:
  var p:Vector2=d.road.points[id]
  g.add_point(id,p);model.country.preview_point_ids[model.country._preview_key(p)]=id
  model.country.preview_next_id=maxi(model.country.preview_next_id,id+1)
 for key:Vector2i in d.road.remove:
  g.disconnect_points(key.x,key.y);model.country.segments.erase(key)
 for key:Vector2i in d.road.add:
  model.country.segments[key]=d.road.add[key]
  g.connect_points(key.x,key.y)
 model.country._preview_reindex()
 if layout==FRONTAGE_ID and not preload("res://scripts/world/metropolis_parking.gd").apply(model,pages):
  push_error("No safe staging apron for the city fleet.")
  return false
 for id:String in people:
  var p:Dictionary=people[id].duplicate(true)
  model.investigation.people[id]=p
  if p.has("workplace"):
   var workplace:String=p.workplace
   model.civilians.work_counts[workplace]=int(model.civilians.work_counts.get(workplace,0))+1
  else:
   var place:String=p.home_building
   var zone:String=model.province(p.home_cell)
   model.civilians.home_counts[place]=int(model.civilians.home_counts.get(place,0))+1
   if not model.civilians.residents_by_province.has(zone):model.civilians.residents_by_province[zone]=[]
   model.civilians.residents_by_province[zone].append(id)
 return true
