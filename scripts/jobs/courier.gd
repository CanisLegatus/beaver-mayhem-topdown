extends RefCounted
## Courier orders are saved; routes are projections of current streets and access.
const Search=preload("res://scripts/strategy/road_search.gd")
const KIND=["house","cabin","lodge","cottage","farmhouse","izba","mansion","bunkhouse","tavern","workshop","hospital"]
const INTRO=2
const MAX_STOPS=4
const PACE=165.0 # Conservative walking pace for the ETA, not a movement override.

static func path_length(origin:Vector2,route:PackedVector2Array)->float:
 var length:=0.0
 for p:Vector2 in route:
  length+=origin.distance_to(p);origin=p
 return length

static func open_zones(s,origin:Vector2)->Dictionary:
 var result={}
 for id:String in s.territories:
  var row:Dictionary=s.territories[id]
  if row.status!="Contested" and s.assault_at(id).is_empty() and s.civic_law.may_enter(row.owner):result[id]=true
 result[s.key(Vector2i(origin/800.0))]=true # A courier can leave a newly restricted region.
 return result

static func route_safe(s,origin:Vector2,path:PackedVector2Array,allowed:Dictionary)->bool:
 for p:Vector2 in path:
  for i in range(1,ceili(origin.distance_to(p)/180.0)+1):
   var at:=origin.lerp(p,minf(1.0,float(i)*180.0/maxf(1.0,origin.distance_to(p))))
   if not allowed.has(s.key(Vector2i(at/800.0))):return false
  origin=p
 return true

static func local(level,origin:Vector2,target:Vector2)->PackedVector2Array:
 if origin.distance_squared_to(target)>1450.0*1450.0:return PackedVector2Array()
 if not level.loaded.has(Vector2i((target/800.0).floor())):return PackedVector2Array()
 if level.planner.clear_body(level,origin,target):return PackedVector2Array([target])
 var path:PackedVector2Array=level.planner.path(level,origin,target)
 if path.is_empty() or path[-1].distance_squared_to(target)>100.0*100.0:return PackedVector2Array()
 return path

# On foot the arterial graph may require a huge round trip. Give a real
# collision-checked waypoint in the currently streamed neighborhood instead.
# The unstreamed remainder is an ETA estimate, never a line through walls.
static func foot_leg(level,s,origin:Vector2,target:Vector2,allowed:Dictionary)->Dictionary:
 if not route_safe(s,origin,PackedVector2Array([target]),allowed):return {}
 var facing:=origin.direction_to(target)
 for angle:float in [0.0,.38,-.38,.68,-.68,0.0]:
  var stride:=680.0 if angle!=0.0 else 760.0
  var point:=origin+facing.rotated(angle)*minf(stride,origin.distance_to(target))
  if not level.loaded.has(Vector2i((point/800.0).floor())):
   point=origin+facing.rotated(angle)*minf(420.0,origin.distance_to(target))
  if level.blocked(point,18.0):continue
  var path:=local(level,origin,point)
  if path.is_empty() or not route_safe(s,origin,path,allowed):continue
  var distance:=path_length(origin,path)
  if distance>origin.distance_to(point)*1.70:continue
  return {"path":path,"length":distance+path[-1].distance_to(target),"local":true,"partial":true,"target":target}
 return {}

static func route(board,origin:Vector2,target:Vector2)->Dictionary:
 var level=board.game.level
 var s=board.game.strategy.state
 var previous:=Vector2i((origin/800.0).floor())
 var new_zone:=Vector2i((target/800.0).floor())
 # Same-chunk paths are cheap. Check the actual traced route, not a straight-line ban.
 var allowed:=open_zones(s,origin)
 if not allowed.has(s.key(new_zone)):return {}
 var path:=local(level,origin,target)
 if not path.is_empty() and route_safe(s,origin,path,allowed):
  return {"path":path,"length":path_length(origin,path),"local":true}
 var request:Dictionary=s.logistics.request(origin,target,"")
 request["allowed"]=allowed
 # Pin each access query to the neighboring graph in its own province.
 request["from_zone"]=s.key(previous)
 request["to_zone"]=s.key(new_zone)
 path=Search.route(s.logistics.roads,request)
 if not path.is_empty():path.append(target)
 var roads_ok:=not path.is_empty() and route_safe(s,origin,path,allowed)
 if not roads_ok or path_length(origin,path)>origin.distance_to(target)*1.75:
  var leg:=foot_leg(level,s,origin,target,allowed)
  if not leg.is_empty():return leg
 if not roads_ok:return {}
 # Roads reserve their corridor; when the first graph waypoint is streamed,
 # bridge the approach to it via the existing walk planner, not through walls.
 if level.loaded.has(Vector2i((path[0]/800.0).floor())):
  var to_road:=local(level,origin,path[0])
  if not to_road.is_empty():path=to_road+path.slice(1)
 return {"path":path,"length":path_length(origin,path),"local":false}

static func candidates(board,origin:Vector2,exclude:Array,radius:float)->Array:
 var result:Array=[]
 for p:Dictionary in board.game.building_portals.query(KIND,[],origin,radius):
  if p.id in exclude or p.kind not in KIND or p.building.get("destroyed",false):continue
  var squared:float=origin.distance_squared_to(p.approach)
  if squared<230.0*230.0 or squared>radius*radius:continue
  result.append([squared,p.id])
 result.sort_custom(func(a,b):return String(a[1])<String(b[1]) if a[0]==b[0] else a[0]<b[0])
 return result

static func create(board,depot:Dictionary,variant:int,completed:int)->Dictionary:
 var count:=mini(MAX_STOPS,INTRO+completed)
 var origin:Vector2=depot.approach
 var chosen:Array=[]
 if completed==0:
  # First shift preserves the familiar two destinations and generous deadline.
  var old_ids=[depot.id]
  for i in range(INTRO):
   var site:Dictionary=board.nearest("client",origin,old_ids)
   if site.is_empty():return {}
   old_ids.append(site.id)
   var leg:=route(board,origin,site.approach)
   if leg.is_empty():return {}
   chosen.append({"site":site,"length":leg.length})
 else:
  var shortlist:=candidates(board,origin,[depot.id],2350.0)
  var scan:=mini(shortlist.size(),24)
  var offset:=posmod(variant,maxi(1,mini(scan-count,8)))
  for k in range(scan):
   var row:Array=shortlist[(offset+k)%scan]
   var site:Dictionary=board.resolve(row[1])
   if site.is_empty():continue
   if chosen.any(func(c):return c.site.approach.distance_squared_to(site.approach)<235.0*235.0):continue
   var leg:=route(board,origin,site.approach)
   if leg.is_empty():continue
   chosen.append({"site":site,"length":leg.length})
   if chosen.size()==count:break
  if chosen.size()<INTRO:return {}
 var orders:Array=[]
 var now:float=board.game.elapsed
 var urgent:int=0 if completed==0 else posmod(variant,chosen.size())
 for i in range(chosen.size()):
  var pick:Dictionary=chosen[i]
  var site:Dictionary=pick.site
  var priority:=0 if i==urgent else 1 if i==(urgent+1)%chosen.size() else 2
  var eta:=float(pick.length)/PACE
  var slack:float=[6.5,23.0,44.0][priority] if completed==1 else [4.5,19.0,36.0][priority]
  var duration:float=(65.0 if i==0 else 115.0)+float(pick.length)/36.0 if completed==0 else eta+slack
  var person:=posmod(variant+3*i,6) if completed==0 else posmod(variant+i,6)
  orders.append({"site":site.id,"address":board.address_key(board.game.building_portals.at(site.id)),"person":person,
   "cargo":posmod(variant+1+2*i,6) if completed==0 else posmod(variant+i,6),"deadline":now+duration,
   "priority":priority,"bonus":0 if completed==0 else [10,5,3][priority],
   "late_fee":16 if completed==0 else [14,8,4][priority],"delivered":false})
 return {"orders":orders,"target":urgent,"version":2,"intro":completed==0,"on_time":0,"bonus":0}

static func valid_index(shift:Dictionary,i:int)->bool:return i>=0 and i<shift.orders.size()

static func valid_save(shift:Dictionary,lookup:Callable)->bool:
 if not shift.get("orders") is Array or shift.orders.size() not in range(INTRO,MAX_STOPS+1):return false
 if not shift.get("target") is int or not valid_index(shift,shift.target):return false
 for o in shift.orders:
  if not o is Dictionary or not o.has_all(["person","cargo","site","delivered","deadline","address"]):return false
  if not o.person is int or not o.cargo is int or o.person not in range(6) or o.cargo not in range(6):return false
  if not o.site is String or not o.delivered is bool or not o.address is Array or not (o.deadline is float or o.deadline is int) or not is_finite(float(o.deadline)):return false
  if not o.delivered and o.address!=lookup.call(o.site):o.site="lost"
 return not shift.orders[shift.target].delivered

static func next_stop(shift:Dictionary)->int:
 var next:=-1
 for i in range(shift.orders.size()):
  if shift.orders[i].delivered:continue
  if next<0 or shift.orders[i].deadline<shift.orders[next].deadline:next=i
 return next

static func receive(shift:Dictionary,index:int,at:float)->Dictionary:
 if not valid_index(shift,index) or index!=shift.target or shift.orders[index].delivered:return {}
 var o:Dictionary=shift.orders[index]
 var late:=at>float(o.deadline)
 o.delivered=true
 var next:=next_stop(shift)
 var late_fee:=int(o.get("late_fee",16)) if late else 0
 if not late:
  shift["on_time"]=int(shift.get("on_time",0))+1
  shift["bonus"]=int(shift.get("bonus",0))+int(o.get("bonus",0))
 if next>=0:shift.target=next
 return {"done":next<0,"late":late,"debit":late_fee}
