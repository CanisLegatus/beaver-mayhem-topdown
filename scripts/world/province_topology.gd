extends RefCounted

## All coordinates in this class except bounds() and *_span are chunk indices.
## Construct once for a validated version, never infer a profile from save contents.
const CHUNK:=800
const LARGE:=10
const EXPERIMENT:=11
const FIXED:=12
const OUTSIDE:=Vector2i(-1,-1)
var generation:int
var province_count:int
var province_offset:int
var province_cells:int
var province_span:int
var chunk_count:int
var core:Rect2i
var world:Rect2i

func _init(version:int):
 generation=version
 var wide:=generation>=6
 var inner:=generation in [2,3,4]
 province_count=7 if wide or inner else 5
 province_cells=27 if generation==FIXED else 16 if generation==EXPERIMENT else (5 if generation==LARGE else 3)
 province_offset=34 if generation==FIXED else 19 if generation==EXPERIMENT else (6 if generation==LARGE else (3 if wide else (1 if inner else 0)))
 province_span=province_cells*CHUNK
 # Legacy 1/5 have only one extra row/column on the southeast.
 chunk_count=province_count*province_cells+2*province_offset if province_offset>0 else 16
 core=Rect2i(Vector2i.ONE*province_offset,Vector2i.ONE*province_count*province_cells)
 world=Rect2i(Vector2i.ZERO,Vector2i.ONE*chunk_count)

func zone(cell:Vector2i)->Vector2i:
 if not core.has_point(cell):return OUTSIDE
 return (cell-core.position)/province_cells

func province(cell:Vector2i)->String:
 var q:=zone(cell)
 return "frontier" if q==OUTSIDE else "zone-%d-%d"%[q.x,q.y]

func block(q:Vector2i)->Rect2i:
 if q.x<0 or q.y<0 or q.x>=province_count or q.y>=province_count:return Rect2i()
 return Rect2i(q*province_cells+core.position,Vector2i.ONE*province_cells)

func center(q:Vector2i)->Vector2i:
 var b:=block(q)
 return b.get_center() if b.has_area() else OUTSIDE

func bounds(q:Vector2i)->Rect2:
 var b:=block(q)
 return Rect2(Vector2(b.position*CHUNK),Vector2(b.size*CHUNK))

func cells(q:Vector2i)->Array:
 var b:=block(q);var result:=[]
 for y in range(b.position.y,b.end.y):
  for x in range(b.position.x,b.end.x):result.append(Vector2i(x,y))
 return result

func is_hq(cell:Vector2i)->bool:
 var q:=zone(cell)
 return q!=OUTSIDE and center(q)==cell

## True only when a square of this radius fits into one *owned* province.
## Geometry only: reserved headquarters, bodies of water and occupied parcels
## still need their real world checks.
func eligible(cell:Vector2i,inset:int=0)->bool:
 if inset<0 or inset*2>=province_cells:return false
 var q:=zone(cell)
 return q!=OUTSIDE and block(q).grow(-inset).has_point(cell)

func valid_territories(t)->bool:
 if generation<1 or generation>FIXED or not t is Dictionary:return false
 if t.size()!=province_count*province_count+1 or not t.get("frontier") is Dictionary:return false
 var f:Dictionary=t.frontier
 if f.get("id")!="frontier" or not f.get("cells") is Array or not f.cells.is_empty():return false
 if not f.get("cell") is Vector2i or not f.get("zone") is Vector2i or not f.get("bounds") is Rect2:return false
 if f.get("cell")!=world.end-Vector2i.ONE or f.get("zone")!=OUTSIDE or f.get("bounds")!=Rect2():return false
 # Match every canonical ID and every row-major slot (order drives simulation).
 for y in range(province_count):
  for x in range(province_count):
   var q:=Vector2i(x,y);var id:="zone-%d-%d"%[x,y]
   if not t.get(id) is Dictionary:return false
   var row:Dictionary=t[id]
   if not row.get("cell") is Vector2i or not row.get("zone") is Vector2i or not row.get("bounds") is Rect2:return false
   if row.get("id")!=id or row.get("cell")!=center(q) or row.get("zone")!=q or row.get("bounds")!=bounds(q):return false
   if not row.get("cells") is Array or row.cells.size()!=province_cells*province_cells:return false
   var origin:=block(q).position
   for i in range(row.cells.size()):
    if not row.cells[i] is Vector2i or row.cells[i]!=origin+Vector2i(i%province_cells,i/province_cells):return false
 return true
