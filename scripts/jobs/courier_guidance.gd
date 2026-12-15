extends RefCounted
## Pure, read-only direction and timing. It doesn't move the player or write an order.
const Courier=preload("res://scripts/jobs/courier.gd")
const SCALE:=18.0
const ARROWS:=["→","↘","↓","↙","←","↖","↑","↗"]

static func _arrow(delta:Vector2)->String:
 if delta.length_squared()<1.:return "•"
 return ARROWS[posmod(roundi(delta.angle()*4./PI),8)]

static func distance_left(origin:Vector2,leg:Dictionary)->float:
 var path:PackedVector2Array=leg.get("path",PackedVector2Array())
 if path.is_empty():return INF
 var distance:=Courier.path_length(origin,path)
 if leg.get("partial",false):distance+=path[-1].distance_to(leg.target)
 return distance

static func next(origin:Vector2,leg:Dictionary)->Dictionary:
 var path:PackedVector2Array=leg.get("path",PackedVector2Array())
 if path.is_empty():return {}
 var travelled:=0.0
 var previous:=origin
 var heading:=Vector2.ZERO
 for i in path.size():
  var delta:=path[i]-previous
  var length:=delta.length()
  if length<14. and i<path.size()-1:continue
  if heading==Vector2.ZERO and length>1.:heading=delta
  travelled+=length
  if i<path.size()-1:
   var outgoing:=Vector2.ZERO
   # Compare displacement over several 20-unit planner cells to ignore
   # diagonal raster wiggles. The marked point is still on the actual path.
   var j:=i+1
   while j<path.size() and path[j].distance_squared_to(path[i])<48.*48.:j+=1
   if j<path.size():
    outgoing=path[j]-path[i]
    var k:=i-1
    while k>=0 and path[k].distance_squared_to(path[i])<48.*48.:k-=1
    var old:=path[i]-(path[k] if k>=0 else origin)
    if old.length_squared()>=25.*25.:
     var angle:=old.angle_to(outgoing)
     if absf(angle)>=1.06:
      return {"arrow":_arrow(heading),"metres":maxi(1,ceili(travelled/SCALE)),
       "kind":"разворот" if absf(angle)>2.58 else "поворот направо" if angle>0. else "поворот налево"}
  previous=path[i]
 return {"arrow":_arrow(heading),"metres":maxi(1,ceili(travelled/SCALE)),
  "kind":"ориентир" if leg.get("partial",false) else "дверь"}

static func estimate(origin:Vector2,leg:Dictionary,deadline:float,now:float,at_door:=false)->Dictionary:
 var left:=ceili(deadline-now)
 var distance:=0. if at_door else distance_left(origin,leg)
 var known:=is_finite(distance)
 return {"left":left,"can_estimate":known,
  "metres":ceili(distance/SCALE) if known else -1,
  "eta":ceili(distance/Courier.PACE) if known else -1,
  "margin":floori(deadline-now-distance/Courier.PACE) if known else -1,
  "approx":leg.get("partial",false)}

static func clock(e:Dictionary)->String:
 if int(e.left)<0:return "опоздание %d с"%absi(int(e.left))
 if not e.can_estimate:return "срок %d с · без пути"%int(e.left)
 var drift:=int(e.margin)
 if drift<0:return "срок %d с · не хватает %d с"%[e.left,-drift]
 return "срок %d с · запас %d с"%[e.left,drift]

static func card_clock(e:Dictionary)->String:
 if int(e.left)<0:return "Срок прошёл %d с назад"%absi(int(e.left))
 if not e.can_estimate:return "До срока %d с · путь не оценить"%e.left
 var time:="%s%d с"%["≈" if e.approx else "~",e.eta]
 var verdict:="запас %d с"%e.margin if e.margin>=0 else "опозд. %d с пешком"%absi(int(e.margin))
 return "Срок %dс · путь %s · %s"%[e.left,time,verdict]
