extends RefCounted
## The second ring shares station identities with the old diameters, not map pixels.
const ID := "metro:БК"
const NAME := "Метро Большая кольцевая"
const TINT := Color("bded72")
const OFFSETS := [Vector2i(0,-3),Vector2i(3,-3),Vector2i(3,0),Vector2i(3,3),
 Vector2i(0,3),Vector2i(-3,3),Vector2i(-3,0),Vector2i(-3,-3)]
const CURBS := ["Северная дуга","Южная дуга","Западная дуга","Восточная дуга"]
const VOICES := ["vyshka","kurgan","ozera","utes","sloboda","dubki","lukomorye","mill","bridge","park","ratusha"]
const Names=preload("res://scripts/transit/metro_names.gd")

static func connect_metro(net,grid:Dictionary,curbs:Dictionary,choices:Dictionary,count:int)->void:
 var center:=Vector2i.ONE*(count/2)
 var ids:Array[String]=[]
 var used:Dictionary={}
 for s in net.stops:
  if s.mode=="metro":used[str(s.get("pa_key",""))]=true
 for d:Vector2i in OFFSETS:
  var cell:=center+d
  if not curbs.has(cell):return
  if not grid.has(cell):
   net._survey_metro(cell,curbs,grid,choices,count,true)
   if not grid.has(cell):return
   var stop:Dictionary=net.stop(grid[cell])
   # Seed-specific vacant names, each with matching native PA assets (two clips).
   for key:String in VOICES:
    if used.has(key):continue
    stop.pa_key=key;stop.name=Names.NAMES[key];used[key]=true;break
  ids.append(grid[cell])
 net._link_line({"id":ID,"mode":"metro","name":NAME,"stop_ids":ids,"circular":true,"tint":TINT})

static func bus_side(axis:int,fixed:int,count:int)->int:
 if fixed!=0 and fixed!=count-1:return -1
 return axis*2+(1 if fixed else 0)

## Build on the surveyed bus roads only. The induced strip graph forbids
## an outer route from taking an attractive through-city motorway shortcut.
static func strip_graph(full:AStar2D,model,side:int)->AStar2D:
 var g:=AStar2D.new()
 var min_p:float=model.province_offset*800.
 var span:float=model.province_span
 var hi:float=min_p+span*model.province_count
 for id:int in full.get_point_ids():
  var p:=full.get_point_position(id)
  var pos:=p.y if side<2 else p.x
  if (pos<hi-span if side%2 else pos>=min_p+span):continue
  g.add_point(id,p)
 for id:int in g.get_point_ids():
  for other:int in full.get_point_connections(id):
   if other>id and g.has_point(other):g.connect_points(id,other)
 return g
