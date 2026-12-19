extends RefCounted
const Pack=preload("res://scripts/world/fixed_world_pack.gd")
const FIELDS=["regions","owners","bridge_segments","bases","spawn","trump","tavern","river_points","hamlets","district_preview","campaign_districts","civic_sites","district_blueprints","district_plans","district_pilot","district_diagnostics","district_centre"]
const CIV=["market_post","home_counts","work_counts","rooms","residents_by_province"]

# Use the shipped job selector and doorway checks while full collision pages
# are present; the game needs only the selected plots and short approach paths.
class SurveyLevel extends RefCounted:
 var model
 var home_site:Dictionary
 func river_blocked(at:Vector2,padding:float)->bool:
  for n in model.river_points.size()-1:
   if n in model.bridge_segments:continue
   var a:Vector2=model.river_points[n];var b:Vector2=model.river_points[n+1]
   if Rect2(a.x,minf(a.y,b.y)-55,205,110+absf(a.y-b.y)).grow(padding).has_point(at):return true
  return false
class SurveyGame extends RefCounted:
 var level
 var building_portals
func survey_guards(model)->Array:
 var fake:=SurveyGame.new();fake.level=SurveyLevel.new();fake.level.model=model;fake.level.home_site=model.baked_home
 fake.building_portals=preload("res://scripts/interiors/portals.gd").new();fake.building_portals.setup(model)
 var selector=preload("res://scripts/jobs/guard_post.gd").new()
 selector._configure(fake)
 var result:=[]
 for e in selector.selected:result.append({"id":e.id,"walk":e.guard_walk,"salt":e.guard_palette})
 selector.free()
 return result

func block(f:FileAccess,dict:Dictionary)->Error:
 var b:=var_to_bytes(dict)
 if b.is_empty():return ERR_INVALID_DATA
 var c:=b.compress(FileAccess.COMPRESSION_ZSTD)
 if c.is_empty():return ERR_CANT_CREATE
 f.store_32(b.size());f.store_32(hash(b)&0xffffffff);f.store_buffer(c)
 return f.get_error()

func write_world(m)->Error:
 var out:=ProjectSettings.globalize_path(Pack.PATH)
 var e:=DirAccess.make_dir_recursive_absolute(out.get_base_dir())
 if e!=OK:return e
 var file:=FileAccess.open(out+".tmp",FileAccess.WRITE)
 if file==null:return FileAccess.get_open_error()
 for n in [Pack.MAGIC,Pack.SCHEMA,Pack.GENERATION,Pack.SEED,Pack.SIDE]:file.store_32(n)
 file.store_64(0)
 var offsets:=PackedInt64Array();var biomes:=PackedInt32Array();var lots:={};var lookup:={};var palette:=[]

 for y in Pack.SIDE:
  if y%64==0:print("WORLD30_BAKE encoding row ",y,"/",Pack.SIDE)
  for x in Pack.SIDE:
   var cell:=Vector2i(x,y)
   var chunk:Dictionary=m.chunks[cell]
   var local:Dictionary={};var meta:=chunk.duplicate()
   for key:String in Pack.COLD_KEYS:
    if chunk.has(key):local[key]=chunk[key];meta.erase(key)
   var row:=[chunk.biome,chunk.regional_style,chunk.regional_variant,chunk.regional_use,chunk.regional_landform]
   if not lookup.has(row):
    lookup[row]=palette.size()
    palette.append({"biome":row[0],"regional_style":row[1],"regional_variant":row[2],"regional_use":row[3],"regional_landform":row[4],"props":[],"buildings":[]})
   biomes.append(lookup[row])
   if meta.size()>7 or not meta.buildings.is_empty():
    meta.props=[];lots[cell]=meta
   # Only sub-1/16-unit transform precision changes, not any generated
   # identity, probability, number of objects, doorway, building or road.
   if local.has("ambient_points"):
    var pts:PackedVector2Array=local.ambient_points;var tr:PackedFloat64Array=local.ambient_transforms
    var q:=PackedByteArray();q.resize(pts.size()*8)
    var ok:=true;var base:=Vector2(cell)*800.
    for i in pts.size():
     var p:=Vector2i(((pts[i]-base)*16.).round())
     if absi(p.x)>32767 or absi(p.y)>32767:ok=false;break
     q.encode_s16(i*8,p.x);q.encode_s16(i*8+2,p.y);q.encode_half(i*8+4,tr[2*i]);q.encode_half(i*8+6,tr[2*i+1])
    if ok:local.erase("ambient_points");local.erase("ambient_transforms");local.q=q
   offsets.append(file.get_position())
   e=block(file,local)
   if e!=OK:return e
 var at:=file.get_position();offsets.append(at)
 var fields:={};var civ:={}
 for k in FIELDS:fields[k]=m.get(k)
 for k in CIV:civ[k]=m.civilians.get(k)
 var roads=m.country;var ids:PackedInt64Array=roads.graph.get_point_ids();var points:=PackedVector2Array()
 for id in ids:points.append(roads.graph.get_point_position(id))
 var guards:=survey_guards(m)
 var compact:Dictionary=preload("res://tools/world30_table_builder.gd").encode(lots,m.investigation.snapshot())
 if compact.is_empty():return ERR_INVALID_DATA
 var data:={"id":Pack.ID,"guards":guards,"buildings":compact.buildings,"offsets":offsets,"biomes":biomes,"palette":palette,"lots":lots,"model":fields,"home":m.baked_home,"country":{"ids":ids,"points":points,"segments":roads.segments,"columns":roads.columns,"width":roads.main_width},"transit":m.baked_transit,"case_base":compact.case_base,"districts":m.investigation.districts,"civ":civ}
 e=block(file,data)
 if e!=OK:return e
 var total:=file.get_position();file.seek(20);file.store_64(at);file.flush();e=file.get_error();file.close()
 if e!=OK:return e
 print("WORLD30_PACK bytes=",total," pages=",offsets.size()-1," index=",total-at," logical_lots=",lots.size()," road_nodes=",ids.size()," people=",m.investigation.people.size())
 return DirAccess.rename_absolute(out+".tmp",out)
