extends RefCounted
## Small, bound offline companion for the metropolis network only. No path
## search, atlas generation, or per-settlement work during play.
const PATH:="res://assets/world30/frontier-transit.bmt"
const MAGIC:=0x31544e46
const VERSION:=1
const LIMIT:=12*1024*1024
const Seed:=60

static func write(model,archive,data:Dictionary,path:String=PATH)->Error:
 data.stamp=archive.root_stamp;data.seed=model.world_seed;data.version=VERSION
 var raw:=var_to_bytes(data)
 if raw.size()>LIMIT:return ERR_OUT_OF_MEMORY
 var file:=FileAccess.open(path+".tmp",FileAccess.WRITE)
 if file==null:return FileAccess.get_open_error()
 file.store_32(MAGIC);file.store_32(raw.size());file.store_32(hash(raw)&0xffffffff)
 file.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))
 file.flush();var result:=file.get_error();file.close()
 if result!=OK:return result
 return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))

static func read(archive,path:String=PATH)->Dictionary:
 var f:=FileAccess.open(path,FileAccess.READ)
 if f==null or f.get_length()<13 or f.get_length()>LIMIT or f.get_32()!=MAGIC:return {}
 var size:=f.get_32();var check:=f.get_32()
 if size<=0 or size>LIMIT:return {}
 var raw:=f.get_buffer(f.get_length()-12).decompress(size,FileAccess.COMPRESSION_ZSTD)
 if raw.size()!=size or (hash(raw)&0xffffffff)!=check:return {}
 var d:Variant=bytes_to_var(raw)
 if not d is Dictionary or d.get("seed",0)!=Seed or d.get("version",0)!=VERSION or d.get("stamp",-1)!=archive.root_stamp:return {}
 if not d.get("road") is Dictionary or not d.get("net") is Dictionary:return {}
 if not d.get("coverage") is Array or d.coverage.is_empty():return {}
 return d

static func install(model,archive,path:String=PATH)->bool:
 var d:=read(archive,path)
 if d.is_empty():return false
 var roads=model.country
 for id:int in d.road.points:
  var p:Vector2=d.road.points[id]
  if roads.graph.has_point(id):return false
  roads.graph.add_point(id,p);roads.preview_point_ids[roads._preview_key(p)]=id;roads.preview_next_id=maxi(roads.preview_next_id,id+1)
 for key:Vector2i in d.road.remove:
  roads.graph.disconnect_points(key.x,key.y);roads.segments.erase(key)
 for key:Vector2i in d.road.add:
  if not roads.graph.has_point(key.x) or not roads.graph.has_point(key.y):return false
  roads.graph.connect_points(key.x,key.y)
  var edge:Dictionary=d.road.add[key]
  roads.segments[key]=edge
  if float(edge.width)>=152.:
   var a:Vector2=edge.a;var b:Vector2=edge.b
   var area:=Rect2(a,Vector2.ZERO).expand(b).grow(float(edge.width)*.5+48.)
   var lo:=Vector2i((area.position/800.).floor())
   var hi:=Vector2i((area.end/800.).floor())
   for y in range(lo.y,hi.y+1):
    for x in range(lo.x,hi.x+1):
     var cell:=Vector2i(x,y)
     if not archive.frontier_roads.has(cell):archive.frontier_roads[cell]=[]
     archive.frontier_roads[cell].append(edge)
 if not d.road.add.is_empty():
  roads._preview_reindex()
 var net:Dictionary=model.baked_transit.duplicate()
 net.stops=net.stops+ d.net.stops
 net.lines=net.lines+ d.net.lines
 net.valid=net.valid+ d.net.valid
 net.headings=net.headings.duplicate()
 net.headings.merge(d.net.headings)
 net.legs=net.legs.duplicate()
 net.legs.merge(d.net.legs)
 var owned:Dictionary=d.net.transfers
 var stops:Array=[]
 for row:Dictionary in net.stops:
  if owned.has(row.id):
   row=row.duplicate();row.transfer_lines=row.transfer_lines+owned[row.id]
  stops.append(row)
 net.stops=stops;model.baked_transit=net
 model.set_meta("frontier_public_coverage",d.coverage)
 return true
