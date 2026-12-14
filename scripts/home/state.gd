extends RefCounted
const Catalog=preload("res://scripts/home/catalog.gd")

const ROOM_NAMES=["Кухня","Салон","Кабинет","Спальня","Кладовая","Мастерская"]
const ROOMS=[Rect2i(1,1,6,5),Rect2i(8,1,6,5),Rect2i(15,1,6,5),Rect2i(1,7,6,5),Rect2i(8,7,6,5),Rect2i(15,7,6,5)]
const ENTRY=Vector2i(10,12)
const TERMINAL=Vector2i(18,2)
const DOORS=[Vector2i(4,5),Vector2i(10,5),Vector2i(17,5),Vector2i(4,7),Vector2i(10,7),Vector2i(17,7),Vector2i(10,11)]
var placed:Array=[]
var stock:Dictionary={}
var floors:Dictionary={}

func _init()->void:
 reset()

func reset()->void:
 placed=[
  {"id":"stove","cell":Vector2i(2,2),"rot":0},
  {"id":"bed","cell":Vector2i(2,9),"rot":0},
  {"id":"chair","cell":Vector2i(16,3),"rot":0},
  {"id":"computer","cell":TERMINAL,"rot":0}]
 stock={}
 floors={}

static func room_index(cell:Vector2i)->int:
 for i in ROOMS.size():
  if ROOMS[i].has_point(cell):return i
 return -1

static func is_walkable(cell:Vector2i)->bool:
 return room_index(cell)>=0 or (cell.y==6 and cell.x>=1 and cell.x<=20) or cell==ENTRY

func snapshot()->Dictionary:
 return {"placed":placed.duplicate(true),"stock":stock.duplicate(true),"floors":floors.duplicate(true)}

func restore(data:Dictionary)->void:
 reset()
 var entries=data.get("placed")
 if entries is Array:
  var valid:Array=[]
  var used:Array[Rect2i]=[]
  var terminal_count:=0
  for e in entries.slice(0,180):
   if not e is Dictionary or not e.get("id") is String or not e.get("cell") is Vector2i or not e.get("rot",0) is int:continue
   if not Catalog.ITEMS.has(e.id):continue
   if e.id=="computer" and terminal_count>0:continue
   var room:=room_index(e.cell)
   if room<0:continue
   var rot:=posmod(e.get("rot",0),4)
   var extent:Vector2i=Catalog.ITEMS[e.id].size
   var foot:=Rect2i(e.cell,Vector2i(extent.y,extent.x) if rot%2 else extent)
   if not ROOMS[room].encloses(foot) or DOORS.any(func(d):return foot.has_point(d)) or used.any(func(r):return r.intersects(foot)):continue
   used.append(foot)
   valid.append({"id":e.id,"cell":e.cell,"rot":rot})
   if e.id=="computer":terminal_count+=1
  if terminal_count==1:placed=valid
 var counts=data.get("stock")
 if counts is Dictionary:
  for id in counts:
   if id is String and id!="computer" and (Catalog.ITEMS.has(id) or Catalog.FLOORS.has(id)) and counts[id] is int and counts[id]>0:stock[id]=counts[id]
 var saved_floors=data.get("floors")
 if saved_floors is Dictionary:
  for i in saved_floors:
   if i is int and i>=0 and i<ROOMS.size() and saved_floors[i] is String and Catalog.FLOORS.has(saved_floors[i]):floors[i]=saved_floors[i]

func add_stock(id:String,count:int=1)->void:
 if not id.is_empty() and count>0:stock[id]=int(stock.get(id,0))+count

func take_stock(id:String)->bool:
 var count:int=stock.get(id,0)
 if count<1:return false
 if count==1:stock.erase(id)
 else:stock[id]=count-1
 return true
