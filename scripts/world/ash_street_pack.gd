extends RefCounted
## Fixed Ash Creek roads compiled offline. Never scans or rebuilds the network.
const Seed:=60
const Stamp:=4138190575
const Trunk:=2607382
const TrunkPoint:=Vector2(37450,126850)
const PAGES:=[Vector2i(41,158),Vector2i(42,158),Vector2i(43,158),Vector2i(44,158),Vector2i(45,158),Vector2i(46,158)]
const MAGIC:=0x3152414c # LAR1, local access roads v1.
const SIZE_LIMIT:=16*1024
const FILE_NAME:="res://assets/world30/ash-street-preview.bmr"

static func _has_source(m)->bool:
 return m.world_pack!=null and m.world_seed==Seed and m.world_pack.root_stamp==Stamp and m.world_pack.layout_id==m.world_pack.CityOverlay.FRONTAGE_ID

static func install(m,path:String=FILE_NAME)->bool:
 if not _has_source(m):return false
 var f:=FileAccess.open(path,FileAccess.READ)
 if f==null or f.get_length()<13 or f.get_length()>SIZE_LIMIT or f.get_32()!=MAGIC:return false
 var length:=f.get_32()
 var checksum:=f.get_32()
 if length<1 or length>SIZE_LIMIT:return false
 var raw:=f.get_buffer(f.get_length()-12).decompress(length,FileAccess.COMPRESSION_ZSTD)
 if raw.size()!=length or (hash(raw)&0xffffffff)!=checksum:return false
 var d:Variant=bytes_to_var(raw)
 if not d is Dictionary or d.get("stamp")!=Stamp or d.get("seed")!=Seed or d.get("layout")!=m.world_pack.layout_id:return false
 for name:String in ["points","roads","pages","clearance"]:
  if not d.get(name) is Dictionary:return false
 if d.points.size()!=16 or d.roads.size()!=16 or d.pages.size()!=6 or d.clearance.size()>8:return false
 var c=m.country
 var g:AStar2D=c.graph
 if not g.has_point(Trunk) or g.get_point_position(Trunk)!=TrunkPoint:return false
 for id:int in d.points:
  var p:Vector2=d.points[id]
  if g.has_point(id) or c.preview_point_ids.has(c._preview_key(p)) or not p.is_finite():return false
 for key:Vector2i in d.roads:
  var e:Dictionary=d.roads[key]
  if key.x==key.y or c.segments.has(key) or not (key.x==Trunk or d.points.has(key.x)) or not (key.y==Trunk or d.points.has(key.y)):return false
  var a:Vector2=d.points.get(key.x,TrunkPoint)
  var b:Vector2=d.points.get(key.y,TrunkPoint)
  if not ((e.a==a and e.b==b) or (e.a==b and e.b==a)) or not e.get("street_access_pilot",false) or float(e.width)<40. or float(e.width)>100.:return false
 for cell:Vector2i in d.pages:
  if cell not in PAGES or m.chunks[cell].has("street_access_pilot"):return false
 for id:int in d.points:
  var p:Vector2=d.points[id]
  g.add_point(id,p);c.preview_point_ids[c._preview_key(p)]=id;c.preview_next_id=maxi(c.preview_next_id,id+1)
 for key:Vector2i in d.roads:
  var e:Dictionary=d.roads[key]
  g.connect_points(key.x,key.y)
  c.segments[key]=e
  var middle:=Vector2i((((Vector2(e.a)+Vector2(e.b))*.5)/800.).floor())
  if not c.cells.has(middle):c.cells[middle]=[]
  c.cells[middle].append(e)
  for point:Vector2 in [e.a,e.b]:
   var cell:=Vector2i((point/800.).floor())
   if not c.junctions.has(cell):c.junctions[cell]={}
   c.junctions[cell][point]=maxf(c.junctions[cell].get(point,0.0),float(e.width))
 var archive=m.world_pack
 for cell:Vector2i in d.clearance:
  if not archive.frontier_roads.has(cell):archive.frontier_roads[cell]=[]
  archive.frontier_roads[cell].append_array(d.clearance[cell])
  archive.cache.erase(cell)
 for cell:Vector2i in d.pages:
  var page:Dictionary=m.chunks[cell].duplicate()
  page["street_access_pilot"]=d.pages[cell]
  m.chunks[cell]=page
  archive.cache.erase(cell)
 return true
