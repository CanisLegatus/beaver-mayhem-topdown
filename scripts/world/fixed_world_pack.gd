extends RefCounted
## Indexed, read-only geography. Each independently compressed page fits one
## 800-unit scene chunk. The directory is in the index, not in a scanning loop.
const Rows:=preload("res://scripts/world/fixed_world_rows.gd")
const CityOverlay:=preload("res://scripts/world/metropolis_overlay.gd")
const FrontierProps=preload("res://scripts/world/obstacles.gd")
const FrontierClear=preload("res://scripts/world/campaign_districts.gd")
const PATH:="res://assets/world30/world.bmw"
const MAGIC:=0x33574d42
const SCHEMA:=2
const GENERATION:=12
const SEED:=60
const SIDE:=257
const ID:="world30-s60-g12-v1"
const CACHE_LIMIT:=36
const HEADER:=28
const MAX_INDEX:=268435456
const MAX_PAGE:=8388608
var layout_id:String=ID
var root_stamp:=0
var metropolis:CityOverlay
var frontier_roads:Dictionary={} # Only affected cells from the optional frontier companion.
var file:FileAccess
var offsets:PackedInt64Array
var cache:Dictionary={}
var page_reads:=0
var failed:=""
var guard_plots:Array=[]
var baseline:Dictionary={}
var biomes:=PackedInt32Array()
const COLD_KEYS:=["props","ambient_points","ambient_transforms","ambient_ids","ambient_types","ambient_slots","ambient_extra_size","enemy_spawns","regional_yards","regional_details","regional_patches"]

func _fail(reason:String)->Dictionary:
 if failed.is_empty():
  failed=reason
  push_error("WORLD30: "+reason)
 return {}

func read_block(first:int,end:int,limit:int)->Dictionary:
 if first<HEADER or end-first<=8 or end>file.get_length() or end-first>limit:return _fail("Некорректный диапазон блока")
 file.seek(first)
 var expected:=file.get_32()
 var checksum:=file.get_32()
 if expected<=0 or expected>limit:return _fail("Некорректный размер блока")
 var encoded:=file.get_buffer(end-first-8)
 var raw:=encoded.decompress(expected,FileAccess.COMPRESSION_ZSTD)
 if raw.size()!=expected or (hash(raw)&0xffffffff)!=checksum:return _fail("Повреждён блок атласа")
 var value:Variant=bytes_to_var(raw)
 return value if value is Dictionary else _fail("Некорректная запись атласа")

func open_into(m,path:=PATH)->bool:
 file=FileAccess.open(path,FileAccess.READ)
 if not file:_fail("Файл мира отсутствует");return false
 if file.get_length()<=HEADER or file.get_32()!=MAGIC or file.get_32()!=SCHEMA or file.get_32()!=GENERATION or file.get_32()!=SEED or file.get_32()!=SIDE:
  _fail("Несовместимый формат мира");return false
 var at:=file.get_64()
 var data:=read_block(at,file.get_length(),MAX_INDEX)
 if data.is_empty():return false
 # The index checksum written after its uncompressed length binds both
 # companions to this exact fixed archive.
 file.seek(at+4);root_stamp=file.get_32()
 for key in ["id","offsets","biomes","palette","model","country","case_base","buildings","districts","civ","lots","home","transit"]:
  if not data.has(key):_fail("Неполный индекс мира");return false
 offsets=data.offsets;biomes=data.biomes;baseline=data.case_base
 if data.id!=ID or offsets.size()!=SIDE*SIDE+1 or offsets[0]!=HEADER or offsets[-1]!=at or biomes.size()!=SIDE*SIDE or data.transit.is_empty() or data.home.is_empty():
  _fail("Индекс не соответствует фиксированной карте");return false
 if typeof(data.lots)!=TYPE_DICTIONARY:return false
 m.generation=GENERATION;m.world_seed=SEED
 m.topology=m.Topology.new(GENERATION)
 m.chunk_count=m.topology.chunk_count;m.province_count=m.topology.province_count;m.province_cells=m.topology.province_cells;m.province_offset=m.topology.province_offset;m.province_span=m.topology.province_span
 m.terrain_noise.seed=SEED;m.terrain_noise.frequency=.00065
 for key:String in data.model:m.set(key,data.model[key])
 m.baked_transit=data.transit;m.baked_home=data.home;guard_plots=data.get("guards",[])
 var building_rows:=Rows.unpack(data.buildings,true)
 if building_rows.size()!=int(data.buildings.count):_fail("Неполная таблица участков");return false
 for lot:Dictionary in data.lots.values():
  var picked:Array=[]
  for i:int in lot.buildings:
   if i<0 or i>=building_rows.size():_fail("Некорректная ссылка на участок");return false
   picked.append(building_rows[i])
  lot.buildings=picked
 data.erase("buildings");building_rows.clear()
 # Global *logical* lot identities are needed by factions/civilians/portals.
 # Empty cells share an immutable per-biome stub (no allocated geometry).
 var stubs:Array=data.palette
 for stub:Dictionary in stubs:
  stub.buildings.make_read_only();stub.props.make_read_only();stub.make_read_only()
 for y in SIDE:
  for x in SIDE:
   var key:=Vector2i(x,y)
   m.chunks[key]=data.lots.get(key,stubs[int(biomes[y*SIDE+x])])
 var road:Dictionary=data.country
 m.country.columns=road.columns;m.country.sparse=true;m.country.main_width=road.width
 var graph:AStar2D=m.country.graph
 if road.ids.size()!=road.points.size():_fail("Некорректная дорожная сеть");return false
 graph.reserve_space(road.ids.size())
 m.country.preview_next_id=road.columns*road.columns
 for i in road.ids.size():
  var id:int=road.ids[i];var point:Vector2=road.points[i]
  graph.add_point(id,point)
  # Local pedestrians and driving cars both use this exact junction lookup.
  m.country.preview_point_ids[m.country._preview_key(point)]=id
  m.country.preview_next_id=maxi(m.country.preview_next_id,id+1)
 m.country.segments=road.segments
 for key:Vector2i in road.segments:graph.connect_points(key.x,key.y)
 m.country._preview_reindex()
 m.investigation.model=m;m.investigation.districts=data.districts
 var origin:=case_baseline()
 if not origin.has("people") or origin.people.is_empty():_fail("Нет базовых записей жителей");return false
 m.investigation.restore(origin)
 m.civilians.model=weakref(m)
 # Rebind building identity by reference; do not make disconnected copies.
 # Civic IDs assigned after ordinary household preparation remain untouched.
 for index_cell:Vector2i in data.lots:
  for b in data.lots[index_cell].buildings:
   var id:String=b.get("id","")
   if id.is_empty() or b.has("civic_kind"):continue
   m.civilians.buildings[id]=b
   if m.civilians.SERVICES.has(b.type):m.civilians.service_posts[id]=b
 for key:String in data.civ:m.civilians.set(key,data.civ[key])
 m.world_pack=self
 return true

func install_metropolis(m,layout:String=CityOverlay.FRONTAGE_ID)->bool:
 var candidate:=CityOverlay.new()
 if not candidate.open_into(m,ID,root_stamp,layout):
  _fail("Несовместимый атлас мегаполиса")
  return false
 metropolis=candidate;layout_id=layout
 cache.clear()
 return true

func case_baseline()->Dictionary:
 var payload:PackedByteArray=baseline.get("bytes",PackedByteArray())
 var size:int=baseline.get("size",0)
 if size<=0 or size>MAX_INDEX:return {}
 var result:Variant=bytes_to_var(payload.decompress(size,FileAccess.COMPRESSION_ZSTD))
 if not result is Dictionary:return {}
 var expanded:=Rows.expand_case(result)
 if metropolis!=null and expanded.has("people"):
  for id:String in metropolis.people:expanded.people[id]=metropolis.people[id].duplicate(true)
 return expanded

func page(m,cell:Vector2i)->Dictionary:
 if cache.has(cell):
  var entry:Dictionary=cache[cell]
  cache.erase(cell);cache[cell]=entry
  return entry
 if not m.topology.world.has_point(cell):return _fail("Неверные координаты чанка")
 var i:=cell.y*SIDE+cell.x
 var data:=read_block(offsets[i],offsets[i+1],MAX_PAGE)
 if data.is_empty() or not data.has("props"):return _fail("Не удалось прочитать чанк "+str(cell))
 if data.has("q"):
  var q:PackedByteArray=data.q;var points:=PackedVector2Array();var tr:=PackedFloat64Array()
  var count:=q.size()/8
  if count*8!=q.size():return _fail("Некорректная геометрия чанка")
  points.resize(count);tr.resize(count*2)
  var start:=Vector2(cell)*800.0
  for n in count:
   var k:=n*8
   points[n]=start+Vector2(q.decode_s16(k),q.decode_s16(k+2))/16.
   tr[2*n]=q.decode_half(k+4);tr[2*n+1]=q.decode_half(k+6)
  data.erase("q");data.ambient_points=points;data.ambient_transforms=tr
 var live:Dictionary=m.chunks[cell].duplicate()
 live.cell=cell;live.merge(data,true)
 live=m.streaming_chunk(live)
 if metropolis!=null and metropolis.pages.has(cell):
  var city:Dictionary=metropolis.pages[cell]
  live.props=city.props
  live.metropolis_role=city.role
  live.metropolis_plazas=city.get("plazas",[])
 if frontier_roads.has(cell):
  var edges:Array=frontier_roads[cell]
  live.props=live.props.filter(func(prop):
   var box:=FrontierProps.prop_bounds(prop)
   for e:Dictionary in edges:
    if FrontierClear.collision_with_route(box,e,float(e.width)*.5+8.):return false
   return true)
 for k in COLD_KEYS:
  if k.begins_with("ambient_"):live.erase(k)
 cache[cell]=live
 page_reads+=1
 if cache.size()>CACHE_LIMIT:cache.erase(cache.keys()[0])
 return live
