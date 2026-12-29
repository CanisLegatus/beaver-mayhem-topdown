extends RefCounted

const STEP=20.0

const CELLS_PER_CHUNK=40
const CHUNK_SIZE=STEP*CELLS_PER_CHUNK

static func build(keys:Array,rects:Array)->AStarGrid2D:
 return update_raster(null,{},bucket_rects(keys,rects)).grid

# Bucket by the actual clearance footprint, including objects crossing chunk borders.
static func blank_buckets(keys:Array)->Dictionary:
 var buckets={}
 for key in keys:buckets[key]={}
 return buckets

static func add_rect(buckets:Dictionary,rect:Rect2):
 var expanded=rect.grow(18)
 var first=Vector2i((expanded.position/CHUNK_SIZE).floor())
 var last=Vector2i((expanded.end/CHUNK_SIZE).floor())
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):
   var key=Vector2i(x,y)
   if buckets.has(key):buckets[key][rect]=true

static func bucket_rects(keys:Array,rects:Array)->Dictionary:
 var buckets=blank_buckets(keys)
 for rect in rects:add_rect(buckets,rect)
 return buckets

static func changed_chunks(before:Dictionary,after:Dictionary)->Dictionary:
 var changed={}
 for key in before:
  if not after.has(key) or before[key]!=after[key]:changed[key]=true
 for key in after:
  if not before.has(key):changed[key]=true
 return changed

static func update_raster(raster:AStarGrid2D,before:Dictionary,after:Dictionary)->Dictionary:
 if after.is_empty():return {"grid":null,"rebuilt":false,"patched":0}
 var first=Vector2i(9999,9999)
 var last=Vector2i(-9999,-9999)
 for key in after:
  first=first.min(key*CELLS_PER_CHUNK)
  last=last.max(key*CELLS_PER_CHUNK+Vector2i.ONE*(CELLS_PER_CHUNK-1))
 var region=Rect2i(first,last-first+Vector2i.ONE)
 var rebuilt=raster==null or raster.region!=region
 var changed=after if rebuilt else changed_chunks(before,after)
 if rebuilt:
  raster=AStarGrid2D.new()
  raster.region=region
  raster.cell_size=Vector2.ONE*STEP
  raster.offset=Vector2.ONE*STEP/2
  raster.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
  raster.update()
  raster.fill_solid_region(region,true)
 for key in changed:
  var bounds=Rect2i(key*CELLS_PER_CHUNK,Vector2i.ONE*CELLS_PER_CHUNK)
  var loaded=after.has(key)
  raster.fill_solid_region(bounds,not loaded)
  if loaded:
   for rect in after[key]:block_in(raster,rect,bounds)
 return {"grid":raster,"rebuilt":rebuilt,"patched":changed.size()}

static func block(target:AStarGrid2D,rect:Rect2):
 block_in(target,rect,target.region)

static func block_in(target:AStarGrid2D,rect:Rect2,bounds:Rect2i):
 var r=rect.grow(18)
 var a=Vector2i(((r.position-Vector2.ONE*STEP/2)/STEP).floor())
 var b=Vector2i(((r.end-Vector2.ONE*STEP/2)/STEP).floor())
 # Raster centers form an axis-aligned lattice. Trim the same inclusive
 # candidates to Rect2's half-open footprint, then fill them in native code.
 var lo=a.max(bounds.position)
 var hi=b.min(bounds.end-Vector2i.ONE)
 if lo.x>hi.x or lo.y>hi.y:return
 var low_center=center(lo)
 var high_center=center(hi)
 if low_center.x<r.position.x:lo.x+=1
 if low_center.y<r.position.y:lo.y+=1
 if high_center.x>=r.end.x:hi.x-=1
 if high_center.y>=r.end.y:hi.y-=1
 if hi.x>=lo.x and hi.y>=lo.y:target.fill_solid_region(Rect2i(lo,hi-lo+Vector2i.ONE),true)

static func center(cell:Vector2i)->Vector2:return Vector2(cell)*STEP+Vector2.ONE*STEP/2

static func search(grid:AStarGrid2D,source:Vector2i,destination:Vector2i,target:Vector2)->PackedVector2Array:
 var points=grid.get_point_path(source,destination)
 if points.is_empty():
  var best=INF;var examined=0
  for offset in [Vector2i(2,0),Vector2i(-2,0),Vector2i(0,2),Vector2i(0,-2),Vector2i(3,3),Vector2i(-3,-3)]:
   var alternate=destination+offset
   if not grid.is_in_boundsv(alternate) or grid.is_point_solid(alternate):continue
   examined+=1
   var option=grid.get_point_path(source,alternate)
   if not option.is_empty():
    var score=option.size()+center(alternate).distance_to(target)/STEP
    if score<best:points=option;best=score
   if examined>=3:break
 if points.is_empty():points=grid.get_point_path(source,destination,true)
 return points
