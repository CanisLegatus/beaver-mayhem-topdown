extends "res://scripts/world/fixed_world_pack.gd"
## Immutable, versioned neighborhood companion; relocates homes only for new-world sessions.
const NEIGHBORHOOD_ID:="world30-s60-g12-neighborhoods-v3"
const Ori=preload("res://scripts/world/lot_orientation.gd")
var idx:FileAccess
var starts:PackedInt64Array
var sizes:PackedInt32Array
var people_z:PackedByteArray
var people_size:int
var people_count:int
var local_reads:=0
var identity_sites:Dictionary={}
var identity_roads:Dictionary={}
var inner_props:Dictionary={}
var inner_people:Dictionary={}
var inner_neighborhoods:Array=[]
func unpack_record(lo:int,count:int):
 if count<=8 or count>33554432 or lo<16 or lo+count>idx.get_length():return null
 idx.seek(lo);var size=idx.get_32();var check=idx.get_32()
 if size<0 or size>67108864:return null
 var r=idx.get_buffer(count-8).decompress(size,FileAccess.COMPRESSION_ZSTD)
 if r.size()!=size or (hash(r)&0xffffffff)!=check:return null
 return bytes_to_var(r)
func case_baseline()->Dictionary:
 var origin=super.case_baseline()
 if people_z.is_empty() or not origin.has("people"):return origin
 var diff:Dictionary=bytes_to_var(people_z.decompress(people_size,FileAccess.COMPRESSION_ZSTD))
 for id in diff:
  if origin.people.has(id):origin.people[id].merge(diff[id],true)
 for id in inner_people:
  if origin.people.has(id):origin.people[id].merge(inner_people[id],true)
 return origin
func page(m,cell:Vector2i)->Dictionary:
 var v:Dictionary=super.page(m,cell)
 var i:=cell.x+cell.y*257
 if v.is_empty():return v
 if v.has("_compact_done"):return _decorate(v,cell)
 if starts[i]<0:return _decorate(v,cell)
 var delta=unpack_record(starts[i],sizes[i])
 if not delta is Array or delta.size()!=3:return _fail("Некорректная запись застройки")
 # Walk-only data lives in the same bounded LRU as all other geometry.
 # Filter in one O(n) pass; avoid O(n*k) remove_at on a large set of bounds.
 for pair in [[delta[0],"props"],[delta[1],"regional_details"]]:
  var drops:PackedInt32Array=pair[0];if drops.is_empty():continue
  var key:String=pair[1];var from:Array=v[key];var kept:=[];var cursor:=0
  for j in from.size():
   if cursor<drops.size() and drops[cursor]==j:cursor+=1
   else:kept.append(from[j])
  if cursor!=drops.size():return _fail("Неприменимый индекс геометрии")
  v[key]=kept
 v._compact_done=true;local_reads+=1;return _decorate(v,cell)

class Bank extends RefCounted:
 var stream:FileAccess
 var starts:PackedInt32Array
 var visits:=0
 func open_bank()->bool:
  stream=FileAccess.open("res://assets/world30/neighborhood-curbs.bmj",FileAccess.READ)
  if not stream or stream.get_32()!=0x314a4d42 or stream.get_32()!=4138190575:return false
  var off=stream.get_32()
  if off<12 or off>=stream.get_length():return false
  stream.seek(off);var n=stream.get_32();if n>66049:return false
  starts.resize(66049);starts.fill(-1)
  for i in n:
   var idx=stream.get_32();var pos=stream.get_32()
   if idx<0 or idx>=66049 or pos<12 or pos>=off or starts[idx]!=-1:return false
   starts[idx]=pos
  return true
 func decorate(live:Dictionary,ck:Vector2i)->Dictionary:
  if live.has("_seams_joined"):return live
  var ptr=starts[ck.y*257+ck.x];var old:Dictionary=live.get("street_access_pilot",{})
  if ptr<0:return live
  var cfg=old.duplicate() if not old.is_empty() else {"walks":[],"crossing":PackedVector2Array(),"bay":Rect2()}
  if old.has("crossing") and old.crossing.size()>0:cfg.crossing=old.crossing
  if old.has("bay") and old.bay.has_area():cfg.bay=old.bay
  if ptr>=0:
   stream.seek(ptr);var layers:=[]
   for layer in 2:
    var nv=stream.get_16();var ni=stream.get_16()
    if nv>16000 or ni>65535 or ni%3!=0:push_error("Bad seam packet");return live
    var raw=stream.get_buffer(nv*4);var ix=stream.get_buffer(ni*2);var pts:=PackedVector2Array();var uv:=PackedVector2Array();var inds:=PackedInt32Array()
    pts.resize(nv);uv.resize(nv);inds.resize(ni)
    for j in nv:
     var p=Vector2(ck)*800.+Vector2(raw.decode_u16(j*4),raw.decode_u16(j*4+2))*.0625
     pts[j]=p;uv[j]=p/112.
    for j in ni:inds[j]=ix.decode_u16(j*2)
    layers.append({"vertices":pts,"uv":uv,"indices":inds})
   cfg["joined_surfaces"]=layers;visits+=1
  live["street_access_pilot"]=cfg;live["_seams_joined"]=true;return live

var bank:Bank
func _decorate(v:Dictionary,cell:Vector2i)->Dictionary:
 var decorated:=bank.decorate(v,cell)
 if inner_props.has(cell):decorated=preload("res://scripts/world/inner_district_pack.gd").dress_page(decorated,inner_props[cell])
 if identity_sites.has(cell) or identity_roads.has(cell):
  decorated=preload("res://scripts/world/district_identity.gd").decorate(decorated,identity_sites.get(cell,[]),identity_roads.get(cell,[]))
 return decorated
static func install(m)->Dictionary:
 var arch=m.world_pack
 if arch==null or arch.root_stamp!=4138190575 or arch.layout_id!="world30-s60-g12-metropolis-v2" or m.world_seed!=60:return {}
 if FileAccess.get_sha256("res://assets/world30/neighborhood-streets.bms")!="ec5782b1f9b8f19f7d0f83484a8ff5fdd5160cc77c46dfc174f92159006f8817" or FileAccess.get_sha256("res://assets/world30/neighborhood-curbs.bmj")!="d56d71632233ec7ac94cb2953f406384f1f5406fa0635e4d8f63bec5bf63ce5c":return {}
 var pack=load("res://scripts/world/neighborhood_pack.gd").new()
 pack.bank=Bank.new()
 if not pack.bank.open_bank():return {}
 for prop in arch.get_property_list():
  if prop.usage&PROPERTY_USAGE_SCRIPT_VARIABLE and prop.name!="script":pack.set(prop.name,arch.get(prop.name))
 var f:=FileAccess.open("res://assets/world30/neighborhood-streets.bms",FileAccess.READ)
 if not f or f.get_32()!=0x33534d42 or f.get_32()!=arch.root_stamp:return {}
 pack.idx=f;var table_at=f.get_64();var table=pack.unpack_record(table_at,f.get_length()-table_at)
 if not table is Dictionary:return {}
 pack.starts=table.offsets;pack.sizes=table.sizes;pack.people_z=table.people_delta;pack.people_size=table.people_bytes;pack.people_count=table.people_count
 var ids:PackedStringArray=table.ids;var raw:PackedInt32Array=table.data;var streets:PackedInt32Array=table.streets
 if ids.size()!=12557 or raw.size()!=ids.size()*5 or streets.size()!=13466*5 or pack.starts.size()!=66050 or pack.sizes.size()!=66049:return {}
 var dst:Dictionary={};var src:Dictionary={}
 for i in ids.size():
  var id:String=ids[i];var k:=i*5;var newpos:=Vector2(raw[k],raw[k+1]);var turn:=raw[k+2];var source_size:=Vector2(raw[k+3],raw[k+4])
  var b=m.civilians.buildings[id];var r:Rect2=b.rect;var fromcell=Vector2i((r.position/800.).floor());var tocell=Vector2i((newpos/800.).floor())
  if not src.has(fromcell):src[fromcell]={}
  if not dst.has(tocell):dst[tocell]=[]
  var d=Ori.local_door(b);var normal=Ori.facing(b);var tr=Ori.transform_of(source_size,turn)
  # This is the NEW logical world: mutate original per-lot identity in place; no duplicate record/shape.
  m.civilians.rooms.erase(id) # The fixed archive cached the former absolute floor positions.
  b.rect=Rect2(newpos,Ori.size_of(source_size,turn));b.district_turn=turn;b.district_source_size=source_size;b.entrance_local=tr*d;b.entrance_normal=tr.basis_xform(normal)
  src[fromcell][id]=true;dst[tocell].append(b)
 for ck in src:
  var page:Dictionary=m.chunks[ck].duplicate();var rm:Dictionary=src[ck]
  page.buildings=page.buildings.filter(func(b):return not rm.has(b.get("id","")));m.chunks[ck]=page
 for ck in dst:
  var page:Dictionary=m.chunks[ck].duplicate();page.buildings=page.buildings.duplicate();page.buildings.append_array(dst[ck]);m.chunks[ck]=page
 src.clear();dst.clear()
 var people:Dictionary=bytes_to_var(pack.people_z.decompress(pack.people_size,FileAccess.COMPRESSION_ZSTD))
 for id in people:
  var delta:Dictionary=people[id];var p:Dictionary=m.investigation.people[id]
  if delta.has("position"):m.investigation.move_person(p,delta.position)
  p.merge(delta,true)
 people.clear();m.civilians.rebuild_resident_index()
 var c=m.country;var qa=OS.is_debug_build() and "qa" in OS.get_cmdline_user_args();var rd:=[]
 for i in range(0,streets.size(),5):
  var a:=Vector2(streets[i],streets[i+1]);var b:=Vector2(streets[i+2],streets[i+3]);var w:=float(streets[i+4])
  var u=c._preview_point(a);var v=c._preview_point(b);c._preview_add_edge(u,v,w,true)
  for p:Vector2 in [a,b]:
   var ck:=Vector2i((p/800).floor())
   if not c.junctions.has(ck):c.junctions[ck]={}
   c.junctions[ck][p]=maxf(c.junctions[ck].get(p,0.),w)
  if qa:rd.append([a,b])
 pack.cache={};pack.layout_id=NEIGHBORHOOD_ID;m.world_pack=pack
 return {"new_ids":ids if qa else [],"roads":rd,"chunks":table.road_cells,"baseline_changes":pack.people_count}
