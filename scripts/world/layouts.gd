extends RefCounted
# Connected orthogonal footprint; each occupied tile is a real room/floor cell.
const TILE=40
static func make(size:Vector2,form:String)->Array:
 var cols=int(size.x/TILE);var rows=int(size.y/TILE)
 var cells=[]
 for y in range(rows):
  for x in range(cols):
   if tile_present(x,y,cols,rows,form):cells.append(Vector2i(x,y))
 return cells
static func tile_present(x:int,y:int,cols:int,rows:int,form:String)->bool:
 match form:
  "L":return x<3 or y>=rows-3
  "T":return y<3 or (x>=cols/2-1 and x<=cols/2+1)
  "U":return x<3 or x>=cols-3 or y>=rows-3
  "wings":return (y>=rows/2-1 and y<=rows/2+1) or x<3 or x>=cols-3
 return true
static func footprint_contains(size:Vector2,form:String,p:Vector2)->bool:
 var cols:=int(size.x/TILE);var rows:=int(size.y/TILE)
 var x:=floori(p.x/TILE);var y:=floori(p.y/TILE)
 return x>=0 and y>=0 and x<cols and y<rows and tile_present(x,y,cols,rows,form)
static func contains(info,p:Vector2)->bool:
 return Vector2i(floori(p.x/TILE),floori(p.y/TILE)) in info.cells
static func door(info)->Vector2:
 if info.has("entrance_local"):return info.entrance_local
 var row=int(info.rect.size.y/TILE)-1
 var candidates=[]
 for c in info.cells:
  if c.y==row:candidates.append(c.x)
 var runs=[];var current=[]
 for x in candidates:
  if not current.is_empty() and x!=current[-1]+1:runs.append(current);current=[]
  current.append(x)
 if not current.is_empty():runs.append(current)
 var best=[]
 for run in runs:
  if run.size()>best.size():best=run
 return Vector2(best[best.size()/2]*TILE+TILE*.5,info.rect.size.y)
