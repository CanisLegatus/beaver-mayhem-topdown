extends RefCounted
## Gen10: the two original trunk lines are diameters. Every edge represents a
## real adjacent run in BOTH directions; no first station is duplicated.
const LOOP:=[Vector2i(0,-2),Vector2i(1,-1),Vector2i(2,0),Vector2i(1,1),
 Vector2i(0,2),Vector2i(-1,1),Vector2i(-2,0),Vector2i(-1,-1)]
const PLACES:={
 Vector2i(-2,-1):"Лукоморье",Vector2i(-1,2):"Курган",Vector2i(2,1):"Вышка",
 Vector2i(1,-2):"Дубки",Vector2i(-2,1):"Озёра",
 Vector2i(-2,2):"Слобода",Vector2i(-2,-2):"Утёс",
 Vector2i(1,-1):"Медный лес",Vector2i(1,1):"Высота",
 Vector2i(-1,1):"Плёсы",Vector2i(-1,-1):"Северный сад",
 Vector2i(0,-1):"Ратуша",Vector2i(1,0):"Восточный парк",
 Vector2i(0,1):"Южный мост",Vector2i(-1,0):"Мельница",
}
const ROWS:=["Сосны","Утёс","Бор","Яр","Озёра","Луга","Порт"]
const COLUMNS:=["Запад","Слобода","Роща","Центр","Дубки","Пристань","Восток"]

static func title(cell:Vector2i,middle:int)->String:
 var d:=cell-Vector2i(middle,middle)
 if PLACES.has(d):return PLACES[d]
 if d.x==0 or d.y==0:return "" # Keep recorded identities on old trunks.
 return ROWS[cell.y]+" · "+COLUMNS[cell.x]

static func _axis(c:Vector2i,m:int)->bool:return c.x==m or c.y==m

static func required(c:Vector2i,m:int)->bool:
 return c-Vector2i(m,m) in LOOP or (_axis(c,m) and absi(c.x-c.y)!=1)

static func feeder_site(seed_value:int,m:int,planned:Array)->Vector2i:
 # If the clinic pair is already served by one diameter or part of the
 # ring, also survey one radial from a diagonal node. No no-op "line".
 var on_axis:=true
 var includes_hub:=false
 for c:Vector2i in planned:
  if not _axis(c,m):on_axis=false
  elif c-Vector2i(m,m) in LOOP:includes_hub=true
 if not on_axis and not includes_hub:return Vector2i(-1,-1)
 return Vector2i(m,m)+LOOP[1+2*posmod(seed_value,4)]*2

## One of the four rotations of the narrowest frontier can leave an
## operator beyond all the lines. Take the outside elbow of ONE diagonal
## then, never move its endpoints or count a station before it passes fit.
static func corner(grid:Dictionary,m:int,owners:Dictionary)->Dictionary:
 var covered:={}
 for c:Vector2i in grid:covered[owners.get("zone-%d-%d"%[c.x,c.y],"")]=true
 var center:=Vector2i(m,m)
 for i in LOOP.size():
  var a:Vector2i=LOOP[i];var b:Vector2i=LOOP[(i+1)%LOOP.size()]
  if not grid.has(center+a) or not grid.has(center+b):continue
  var cell:=center+Vector2i(a.x if absi(a.x)>absi(b.x) else b.x,a.y if absi(a.y)>absi(b.y) else b.y)
  var operator_id:String=owners.get("zone-%d-%d"%[cell.x,cell.y],"")
  if not operator_id.is_empty() and not covered.has(operator_id):
   return {"cell":cell,"after":grid[center+a]}
 return {}

static func _crosses(a:String,b:String,rows:Array,net)->bool:
 for row in rows:
  var ids:Array=row.stop_ids
  for i in range(ids.size() if row.circular else ids.size()-1):
   var u:String=ids[i];var v:String=ids[(i+1)%ids.size()]
   if a==u or a==v or b==u or b==v:continue
   for key in ["position","street_entrance"]:
    if Geometry2D.segment_intersects_segment(net.stop(a)[key],net.stop(b)[key],net.stop(u)[key],net.stop(v)[key])!=null:return true
 return false

static func _row(suffix:String,ids:Array[String],loop:bool=false)->Dictionary:
 return {"id":"metro:"+suffix,"mode":"metro","name":"Метро "+("Кольцевая" if loop else suffix),
  "stop_ids":ids,"circular":loop}

static func rows(grid:Dictionary,m:int,count:int,planned:Array,net,bend:Dictionary={})->Array[Dictionary]:
 var rows_out:Array[Dictionary]=[]
 var center:=Vector2i(m,m)
 var anchors:Array[Vector2i]=[]
 var used:={}
 var ring:Array[String]=[]
 for d:Vector2i in LOOP:
  var c:=center+d
  if not grid.has(c):continue
  ring.append(grid[c]);used[c]=true
  if not _axis(c,m):anchors.append(c)
 if not bend.is_empty() and grid.has(bend.cell):
  ring.insert(ring.find(bend.after)+1,grid[bend.cell])
  used[bend.cell]=true
 # Preserve the actual pilot leg if one planned station already has two
 # halls. Its partner sits on the corresponding octant, not a third level.
 if planned.size()==2:
  for j in 2:
   var hub:Vector2i=planned[j];var extra:Vector2i=planned[1-j]
   if not (_axis(hub,m) and used.has(hub)) or _axis(extra,m):continue
   var side:=center+Vector2i(signi(extra.x-m),signi(extra.y-m))
   var k:int=ring.find(grid[hub])
   if grid.has(side) and ring[(k+1)%ring.size()]==grid[side]:k+=1
   ring.insert(k,grid[extra]);used[extra]=true
 for axis in 2:
  var ids:Array[String]=[]
  for i in count:
   var c:=Vector2i(i,m) if axis==0 else Vector2i(m,i)
   if not grid.has(c):continue
   ids.append(grid[c]);used[c]=true
  if ids.size()>1:rows_out.append(_row(("Г" if axis==0 else "В")+str(m+1),ids))
 if ring.size()>2:rows_out.append(_row("К",ring,true))
 # Keep both adjacent, pre-surveyed civic addresses on one line. If neither
 # touches an existing station, attach the nearer end to a real hall.
 var extra:Array[Vector2i]=[]
 for c:Vector2i in grid:
  if not used.has(c):extra.append(c)
 var feeder:Array[String]=[]
 var suffix:="П"
 if planned.size()==2:
  var a:Vector2i=planned[0];var b:Vector2i=planned[1]
  var together:=false
  for row in rows_out:
   if grid[a] in row.stop_ids and grid[b] in row.stop_ids:together=true
  if not together:
   var horizontal:=a.y==b.y
   suffix=("Г" if horizontal else "В")+str(1+(a.y if horizontal else a.x))
   if (a.x>b.x if horizontal else a.y>b.y):
    var temp:=a;a=b;b=temp
   feeder.assign([grid[a],grid[b]])
   if used.has(a) or used.has(b):
    rows_out.append(_row(suffix,feeder))
    return rows_out
 if extra.is_empty():return rows_out
 if feeder.is_empty():feeder.append(grid[extra.front()])
 var best:=INF
 var chosen:=""
 var prepend:=false
 for c:Vector2i in anchors:
  var hub:String=grid[c]
  for i in feeder.size():
   var terminal:String=feeder[i]
   var score:float=net.stop(terminal).position.distance_squared_to(net.stop(hub).position)
   if score>=best or _crosses(hub,terminal,rows_out,net):continue
   best=score;chosen=hub;prepend=i==0
 if not chosen.is_empty():
  if prepend:feeder.push_front(chosen)
  else:feeder.append(chosen)
 if feeder.size()>1:rows_out.append(_row(suffix,feeder))
 return rows_out
