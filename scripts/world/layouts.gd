extends RefCounted
# Connected orthogonal footprint; each occupied tile is a real room/floor cell.
const TILE=40
static func make(size:Vector2,form:String)->Array:
 var cols=int(size.x/TILE);var rows=int(size.y/TILE)
 var cells=[]
 for y in range(rows):
  for x in range(cols):
   var present=true
   match form:
    "L":present=x<3 or y>=rows-3
    "T":present=y<3 or (x>=cols/2-1 and x<=cols/2+1)
    "U":present=x<3 or x>=cols-3 or y>=rows-3
    "wings":present=y>=rows/2-1 and y<=rows/2+1 or x<3 or x>=cols-3
   if present:cells.append(Vector2i(x,y))
 return cells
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
