extends RefCounted
## Pilot-only offline companion. The unmodified atlas stays read-only. Export
## once after offline validation; application installs only preselected nodes,
## edges, footprints and clearance rows (no planner or world scan).
const Site=preload("res://tests/ash_street_data.gd")
const MAGIC:=0x3152414c # LAR1, local access roads v1.
const SIZE_LIMIT:=16*1024
const FILE_NAME:="res://assets/world30/ash-street-preview.bmr"

static func _has_source(m)->bool:
 return m.world_seed==Site.Seed and m.world_pack.root_stamp==Site.Stamp and m.world_pack.layout_id==m.world_pack.CityOverlay.FRONTAGE_ID

static func write_validated(m,path:String=FILE_NAME)->Error:
 if not _has_source(m) or not m.chunks[Site.Page].has("street_access_pilot"):return ERR_INVALID_DATA
 var c=m.country
 var points:={}
 var roads:={}
 var clear:={}
 var local_pages:={}
 for row:Dictionary in Site.prototypes():
  var a:int=c.preview_point_ids.get(c._preview_key(row.a),-1)
  var b:int=c.preview_point_ids.get(c._preview_key(row.b),-1)
  var key:=Vector2i(mini(a,b),maxi(a,b))
  if not c.segments.has(key):return ERR_INVALID_DATA
  if a!=Site.Trunk:points[a]=c.graph.get_point_position(a)
  if b!=Site.Trunk:points[b]=c.graph.get_point_position(b)
  roads[key]=c.segments[key]
  Site._index_clearance({"frontier_roads":clear},row)
 for row:Dictionary in Site.footing_bank():Site._index_clearance({"frontier_roads":clear},row)
 Site._index_clearance({"frontier_roads":clear},{"a":Vector2(Site.PARK.get_center().x,Site.PARK.position.y),"b":Vector2(Site.PARK.get_center().x,Site.PARK.end.y),"width":Site.PARK.size.x})
 for cell:Vector2i in Site.PAGES:local_pages[cell]=m.chunks[cell].street_access_pilot
 var raw:=var_to_bytes({"stamp":Site.Stamp,"seed":Site.Seed,"layout":m.world_pack.layout_id,"points":points,"roads":roads,"clearance":clear,"pages":local_pages})
 if raw.size()>SIZE_LIMIT:return ERR_OUT_OF_MEMORY
 var f:=FileAccess.open(path,FileAccess.WRITE)
 if f==null:return FileAccess.get_open_error()
 f.store_32(MAGIC)
 f.store_32(raw.size())
 f.store_32(hash(raw)&0xffffffff)
 f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))
 f.flush()
 return f.get_error()

static func install(m,path:String=FILE_NAME)->bool:
 return preload("res://scripts/world/ash_street_pack.gd").install(m,path)
