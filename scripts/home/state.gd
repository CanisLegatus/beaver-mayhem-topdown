extends RefCounted

const Catalog=preload("res://scripts/home/catalog.gd")
const PLAN_VERSION:=5
const ROOM_NAMES=["Кухня","Гостиная","Кабинет","Спальня","Кладовая","Мастерская"]
# A real footprint assembled from overlapping/functionally connected patches.
# Indices are durable flooring keys and are not changed by the remodel.
const ROOMS=[
 [Rect2i(2,5,6,4),Rect2i(1,6,1,2)],
 [Rect2i(8,4,6,6),Rect2i(9,2,5,2),Rect2i(14,6,1,3)],
 [Rect2i(14,2,5,4),Rect2i(19,3,2,3)],
 [Rect2i(2,1,7,3),Rect2i(2,4,6,1),Rect2i(4,0,3,1)],
 [Rect2i(3,9,5,3),Rect2i(4,12,4,1)],
 [Rect2i(15,7,5,4),Rect2i(17,6,4,1),Rect2i(16,11,3,1)]
]
const LABEL_CELLS = [Vector2i(4,5),Vector2i(9,2),Vector2i(14,2),Vector2i(6,1),Vector2i(3,9),Vector2i(17,6)]
const ENTRANCE_HALL=Rect2i(9,10,4,2)
const PORCH=Rect2i(9,12,4,1)
const ENTRY=Vector2i(10,12)
const TERMINAL=Vector2i(17,3)
const JIGOTA_GATE=Vector2i(19,8)
const BASEMENT_HATCH=Vector2i(6,11)
const CONNECTIONS = [
 [Vector2i(7,6),Vector2i(8,6)],[Vector2i(7,7),Vector2i(8,7)],[Vector2i(7,8),Vector2i(8,8)],
 [Vector2i(8,3),Vector2i(9,3)],
 [Vector2i(13,4),Vector2i(14,4)],
 [Vector2i(5,8),Vector2i(5,9)],
 [Vector2i(14,8),Vector2i(15,8)],
 [Vector2i(10,9),Vector2i(10,10)],[Vector2i(11,9),Vector2i(11,10)],
 [Vector2i(10,11),Vector2i(10,12)],[Vector2i(11,11),Vector2i(11,12)]
]
const DOORS = [
 Vector2i(7,6),Vector2i(8,6),Vector2i(7,7),Vector2i(8,7),Vector2i(7,8),Vector2i(8,8),
 Vector2i(8,3),Vector2i(9,3),Vector2i(13,4),Vector2i(14,4),Vector2i(5,8),Vector2i(5,9),
 Vector2i(14,8),Vector2i(15,8),Vector2i(10,9),Vector2i(10,10),Vector2i(11,9),Vector2i(11,10),
 Vector2i(10,11),Vector2i(10,12),Vector2i(11,11),Vector2i(11,12)
]
const WINDOWS = [
 [Vector2i(4,0),Vector2i.UP],[Vector2i(5,0),Vector2i.UP],[Vector2i(6,0),Vector2i.UP],
 [Vector2i(1,6),Vector2i.LEFT],[Vector2i(1,7),Vector2i.LEFT],
 [Vector2i(10,2),Vector2i.UP],[Vector2i(11,2),Vector2i.UP],
 [Vector2i(20,3),Vector2i.RIGHT],[Vector2i(20,4),Vector2i.RIGHT],
 [Vector2i(17,11),Vector2i.DOWN],[Vector2i(18,11),Vector2i.DOWN],
 [Vector2i(4,12),Vector2i.DOWN],[Vector2i(5,12),Vector2i.DOWN]
]
const OLD_ROOMS=[Rect2i(1,1,6,5),Rect2i(8,1,6,5),Rect2i(15,1,6,5),Rect2i(1,7,6,5),Rect2i(8,7,6,5),Rect2i(15,7,6,5)]
const MIGRATION_ANCHORS=[Vector2i(2,5),Vector2i(8,4),Vector2i(14,2),Vector2i(2,1),Vector2i(3,9),Vector2i(15,7)]
const SIDES=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
var placed:Array=[]
var stock:Dictionary={}
var floors:Dictionary={}
var basement_claimed:=false
var basement_run:=0

func _init()->void:
 reset()

func reset()->void:
 placed=[
  {"id":"stove","cell":Vector2i(2,6),"rot":0},
  {"id":"bed","cell":Vector2i(3,1),"rot":0},
  {"id":"chair","cell":Vector2i(15,3),"rot":0},
  {"id":"computer","cell":TERMINAL,"rot":0}]
 stock={}
 floors={}
 basement_claimed=false
 basement_run=0
 _give_game_tables()
 if fits(placed,"counter",Vector2i(3,5),0):
  placed.append({"id":"counter","cell":Vector2i(3,5),"rot":0})
 _give_bookcase()

static func room_index(cell:Vector2i)->int:
 for i in ROOMS.size():
  for patch in ROOMS[i]:
   if patch.has_point(cell):return i
 return -1

static func zone(cell:Vector2i)->int:
 if PORCH.has_point(cell):return 7
 if ENTRANCE_HALL.has_point(cell):return 6
 return room_index(cell)

static func is_walkable(cell:Vector2i)->bool:
 return zone(cell)>=0

static func connects(a:Vector2i,b:Vector2i)->bool:
 if absi(a.x-b.x)+absi(a.y-b.y)!=1:return false
 var z:=zone(a)
 var n:=zone(b)
 if z<0 or n<0:return false
 if z==n:return true
 for pair in CONNECTIONS:
  if (pair[0]==a and pair[1]==b) or (pair[0]==b and pair[1]==a):return true
 return false

static func footprint(id:String,cell:Vector2i,rot:int)->Rect2i:
 var size:Vector2i=Catalog.ITEMS.get(id,{}).get("size",Vector2i.ONE)
 return Rect2i(cell,Vector2i(size.y,size.x) if rot%2 else size)

static func fits(plan:Array,id:String,cell:Vector2i,rot:int,ignore:=-1,avatar:=ENTRY)->bool:
 var bounds:=footprint(id,cell,rot)
 var index:=room_index(cell)
 if index<0 or bounds.has_point(avatar):return false
 for y in range(bounds.position.y,bounds.end.y):
  for x in range(bounds.position.x,bounds.end.x):
   var c:=Vector2i(x,y)
   if room_index(c)!=index or c in DOORS or c==JIGOTA_GATE:return false
 for i in plan.size():
  if i==ignore:continue
  var item:Dictionary=plan[i]
  if bounds.intersects(footprint(item.id,item.cell,item.rot)):return false
 return true

static func accessible(plan:Array,start:=ENTRY)->Dictionary:
 var blocked:Dictionary={}
 for item in plan:
  var bounds:=footprint(item.id,item.cell,item.rot)
  for y in range(bounds.position.y,bounds.end.y):
   for x in range(bounds.position.x,bounds.end.x):blocked[Vector2i(x,y)]=true
 var seen:Dictionary={start:true}
 var queue:Array[Vector2i]=[start]
 var head:=0
 while head<queue.size():
  var a:=queue[head];head+=1
  for d in SIDES:
   var b:Vector2i=a+d
   if seen.has(b) or blocked.has(b) or not connects(a,b):continue
   seen[b]=true;queue.append(b)
 return seen

static func seating_cells(item:Dictionary, reachable:Dictionary)->Array[Vector2i]:
 var bounds:=footprint(item.id,item.cell,item.get("rot",0))
 var index:=room_index(item.cell)
 var result:Array[Vector2i]=[]
 # Favor the front of the tabletop, then either side, then the back.
 for direction:Vector2i in [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP]:
  for y in range(bounds.position.y,bounds.end.y):
   for x in range(bounds.position.x,bounds.end.x):
    var spot:=Vector2i(x,y)+direction
    if not bounds.has_point(spot) and room_index(spot)==index and reachable.has(spot) and not spot in result:
     result.append(spot)
 return result

static func unobstructed(plan:Array, avatar:=ENTRY)->bool:
 var seen:=accessible(plan)
 if not seen.has(avatar) or not seen.has(JIGOTA_GATE):return false
 # Keep a reachable hatch in the pantry without moving decorated legacy homes.
 if not seen.keys().any(func(c):return room_index(c)==4):return false
 for door in DOORS:
  if not seen.has(door):return false
 for item in plan:
  if item.id=="computer" or item.id in Catalog.GAME_TABLES:
   if seating_cells(item,seen).is_empty():return false
 return true

func _give_game_tables()->void:
 for id:String in Catalog.GAME_TABLES:
  if stock.has(id) or placed.any(func(item):return item.id==id):continue
  var spec:Dictionary=Catalog.GAME_TABLES[id]
  var first:Vector2i=spec.cell
  var options:Array[Vector2i]=[first]
  for patch:Rect2i in ROOMS[spec.room]:
   for y in range(patch.position.y,patch.end.y):
    for x in range(patch.position.x,patch.end.x):
     var cell:=Vector2i(x,y)
     if not cell in options:options.append(cell)
  options.sort_custom(func(a:Vector2i,b:Vector2i):return a.distance_squared_to(first)<b.distance_squared_to(first))
  var added:=false
  for c in options:
   for rot in [0,1]:
    if not fits(placed,id,c,rot):continue
    placed.append({"id":id,"cell":c,"rot":rot})
    if unobstructed(placed):
     added=true
     break
    placed.pop_back()
   if added:break
  if not added:add_stock(id)

func _give_bookcase()->void:
 if stock.has("bookshelf") or placed.any(func(it):return it.id=="bookshelf"):return
 for c:Vector2i in [Vector2i(5,1),Vector2i(2,3),Vector2i(4,3),Vector2i(9,2),Vector2i(14,3)]:
  if not fits(placed,"bookshelf",c,0):continue
  placed.append({"id":"bookshelf","cell":c,"rot":0})
  if unobstructed(placed) and not seating_cells(placed.back(),accessible(placed)).is_empty():return
  placed.pop_back()
 add_stock("bookshelf")

func reserve_basement_run(world_seed:int)->int:
 # Allocate on the actual descent, not when the viewport closes. A stale
 # save can replay an ordinal, so mix new entropy as well as the world seed.
 basement_run=posmod(basement_run+1,1000000001)
 basement_claimed=false
 var entropy:=RandomNumberGenerator.new()
 entropy.randomize()
 # Distinct consecutive entrance plans even if the RNG repeats.
 return 3*posmod(hash([world_seed,basement_run,entropy.randi()]),715827881)+posmod(basement_run,3)

func snapshot()->Dictionary:
 return {"layout":PLAN_VERSION,"basement_claimed":basement_claimed,"basement_run":basement_run,"placed":placed.duplicate(true),"stock":stock.duplicate(true),"floors":floors.duplicate(true)}

func restore(data:Dictionary)->void:
 reset()
 basement_claimed=bool(data.get("basement_claimed",false))
 basement_run=clampi(int(data.get("basement_run",0)),0,1000000000)
 var counts=data.get("stock")
 if counts is Dictionary:
  for id in counts:
   if id is String and id!="computer" and (Catalog.ITEMS.has(id) or Catalog.FLOORS.has(id)) and counts[id] is int and counts[id]>0:stock[id]=counts[id]
 var saved_floors=data.get("floors")
 if saved_floors is Dictionary:
  for i in saved_floors:
   if i is int and i>=0 and i<ROOMS.size() and saved_floors[i] is String and Catalog.FLOORS.has(saved_floors[i]):floors[i]=saved_floors[i]
 var entries=data.get("placed")
 if not entries is Array:return
 var saved_layout:=int(data.get("layout",1))
 var legacy:=saved_layout<2
 var normalized:Array=[]
 for e in entries.slice(0,180):
  if not e is Dictionary or not e.get("id") is String or not e.get("cell") is Vector2i or not e.get("rot",0) is int or not Catalog.ITEMS.has(e.id):continue
  normalized.append({"id":e.id,"cell":e.cell,"rot":posmod(e.get("rot",0),4)})
 var terminal:Dictionary={"id":"computer","cell":TERMINAL,"rot":0}
 if not legacy:
  for e in normalized:
   if e.id=="computer" and fits([],"computer",e.cell,e.rot) and unobstructed([e]):
    terminal=e;break
 var valid:Array=[terminal]
 # Preserve current coordinates whenever still valid. Older layouts retain
 # their room assignments; excess furniture becomes owned, unplaced stock.
 for e in normalized:
  if e.id=="computer":continue
  var desired:Vector2i=e.cell
  var index:=room_index(desired)
  if legacy:
   index=-1
   for i in OLD_ROOMS.size():
    if OLD_ROOMS[i].has_point(e.cell):
     index=i;desired=MIGRATION_ANCHORS[i]+e.cell-OLD_ROOMS[i].position;break
  if index<0:
   add_stock(e.id);continue
  var options:Array[Vector2i]=[]
  if not legacy:options.append(e.cell)
  else:
   for patch in ROOMS[index]:
    for y in range(patch.position.y,patch.end.y):
     for x in range(patch.position.x,patch.end.x):options.append(Vector2i(x,y))
   options.sort_custom(func(a,b):return (a-desired).length_squared()<(b-desired).length_squared())
  var added:=false
  for c in options:
   if not fits(valid,e.id,c,e.rot):continue
   var migrated:Dictionary={"id":e.id,"cell":c,"rot":e.rot}
   valid.append(migrated)
   if unobstructed(valid):
    added=true;break
   valid.pop_back()
  if not added:add_stock(e.id)
 # Retain saved insertion ordering for same-version round trips.
 if not legacy and normalized.size()==valid.size() and normalized.all(func(e):return e in valid):
  placed=normalized
 else:placed=valid
 if saved_layout<4:_give_game_tables()
 if saved_layout<5:_give_bookcase()

func add_stock(id:String,count:int=1)->void:
 if id!="computer" and (Catalog.ITEMS.has(id) or Catalog.FLOORS.has(id)) and count>0:stock[id]=int(stock.get(id,0))+count

func take_stock(id:String)->bool:
 var count:int=stock.get(id,0)
 if count<1:return false
 if count==1:stock.erase(id)
 else:stock[id]=count-1
 return true
