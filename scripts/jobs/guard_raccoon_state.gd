extends RefCounted
## Deterministic watch-clock infestation. All routes, times and remaining stock
## are saved with the current shift; neither card redeals nor reopening UI reroll.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const VERSION:=1
const EVENT_CHANCE:=18
const LARGE_CHANCE:=10 # conditional: ~1.8% of all shifts
const MAX_CAST:=25
const STEP:=.125
const SERVICE_ENGAGE_DELAY:=8.
const FLOOR:=.04
const ITEMS:=["food","tea","coffee","ammo"]
const PORTALS:=["front","left","right","rear"]
const MAX_TIME:=1260.
const FRONT_APPROACH:=Vector3(-1.97,FLOOR,-4.88)
const REAR_APPROACH:=Vector3(0.,FLOOR,-.45)
const WINDOW_LEFT:=Vector3(-.43,1.30,-4.43)
const WINDOW_RIGHT:=Vector3(.43,1.30,-4.43)
const INSIDE:=Vector3(1.13,FLOOR,-2.62)
const REAR_AISLE:=Vector3(.06,FLOOR,-1.47)

# Floor-level navigation anchored in the authored R11 booth. Each marked
# point/corridor was sampled against actual guard walk collision at 0.18m
# and 0.34m above floor, 0.125m radius. Furniture is never a straight-line
# shortcut to the next forage destination. Reusable coarse graph, no navmesh
# rebuilds, no per-render path planning.
const ROOM_POINTS:=[Vector3(-1.35,FLOOR,-3.66),Vector3(-1.35,FLOOR,-2.85),Vector3(-1.32,FLOOR,-1.62),
 Vector3(-.65,FLOOR,-2.66),Vector3(-.55,FLOOR,-1.62),Vector3(.25,FLOOR,-2.65),Vector3(.35,FLOOR,-1.62),
 Vector3(1.13,FLOOR,-3.05),Vector3(1.25,FLOOR,-1.62),Vector3(1.72,FLOOR,-3.52),Vector3(1.8,FLOOR,-4.0),
 Vector3(2.24,FLOOR,-1.76),Vector3(.65,FLOOR,-3.03),Vector3(0.,FLOOR,-1.47),Vector3(-1.65,FLOOR,-2.25),
 Vector3(-.85,FLOOR,-3.10),Vector3(2.2,FLOOR,-1.63),Vector3(-1.6,FLOOR,-1.35)]
const ROOM_EDGES:=[[1,3,14,15],[0,2,3,4,14,15,17],[1,3,4,13,14,17],[0,1,2,4,5,6,12,13,14,15],
 [1,2,3,5,6,13,14,15,17],[3,4,6,7,12,13,15],[3,4,5,8,12,13],[5,9,10,12],[6,11,13],
 [7,10,12],[7,9],[8,16],[3,5,6,7,9],[2,3,4,5,6,8],[0,1,2,3,4,15,17],[0,1,3,4,5,14],[11],[1,2,4,14]]
const FLOOR_GRID:=["#####..####..#####.......",".......###....####.......",".......###....####.......",".......####..#####.......",
 "..#....###.#######.....##",".##........###.........##",".##........###...........",".##......................",
 "###................####..","###.............#######..","###.............#######..","###.............#######..",
 "###................####..","###......................","###...................##.","###...................##.","#########################","#########################"]
static func floor_clear(p:Vector3)->bool:
 var ix:=roundi((p.x+2.4)/.2);var iz:=roundi((p.z+4.25)/.2)
 return ix>=0 and ix<25 and iz>=0 and iz<FLOOR_GRID.size() and FLOOR_GRID[iz][ix]=="."
static func floor_segment_clear(a:Vector3,b:Vector3)->bool:
 var n:=maxi(1,ceili(a.distance_to(b)/.06))
 for i in range(n+1):
  if not floor_clear(a.lerp(b,float(i)/float(n))):return false
 return true
static func _floor_path(start:Vector3,target:int,salt:int,dog:=false)->Array:
 var from:= -1;var best:=INF
 for i in ROOM_POINTS.size():
  var d:=start.distance_squared_to(ROOM_POINTS[i])
  if d<best and floor_segment_clear(start,ROOM_POINTS[i]):from=i;best=d
 if from<0:
  # Legacy saves can stop beside a furniture leg; retreat to nearest sampled
  # aisle rather than regenerating the shift or teleporting the animal.
  for i in ROOM_POINTS.size():
   var d:=start.distance_squared_to(ROOM_POINTS[i])
   if d<best:from=i;best=d
 var queue:Array=[from];var parent:Dictionary={from:-1}
 while not queue.is_empty() and not parent.has(target):
  var id:int=queue.pop_front();var neighbors:Array=ROOM_EDGES[id]
  # Deterministic rotated breadth-first traversal yields distinct equal-short
  # paths through the aisles, while retaining the collision-checked edges.
  for j in neighbors.size():
   var n:int=neighbors[(j+posmod(salt+id,neighbors.size()))%neighbors.size()]
   if dog and mini(id,n)==11 and maxi(id,n)==16:continue
   if parent.has(n):continue
   parent[n]=id;queue.append(n)
 if not parent.has(target):return []
 var route:Array=[];var k:=target
 while k>=0:route.push_front(ROOM_POINTS[k]);k=int(parent[k])
 if not route.is_empty() and start.distance_squared_to(route[0])<.0025:route.pop_front()
 return route

# Public dog choreography route uses the same authored aisles. Return at
# the dog's current floor height, with a final exact clear fight-center point.
static func dog_route(start:Vector3,target:Vector3)->Array:
 var from:=Vector3(start.x,FLOOR,start.z);var goal:=Vector3(target.x,FLOOR,target.z)
 var from_bed:=from.x>1.75 and from.z> -1.90
 var to_bed:=goal.x>1.75 and goal.z> -1.90
 var prefix:Array=[]
 var bed_edge:=Vector3(1.72,FLOOR,-1.55)
 if from_bed:prefix=[bed_edge,ROOM_POINTS[8]];from=ROOM_POINTS[8]
 var dest:= -1;var best:=INF
 if to_bed:dest=8
 else:
  for i in ROOM_POINTS.size():
   # The two deep food points are too narrow for the larger dog's shoulders.
   if i in [11,16]:continue
   var d:=goal.distance_squared_to(ROOM_POINTS[i])
   if d<best and floor_segment_clear(ROOM_POINTS[i],goal):dest=i;best=d
 if dest<0:return []
 var route:=prefix+_floor_path(from,dest,0,true)
 if to_bed:route.append(bed_edge)
 if route.is_empty() or route.back().distance_squared_to(goal)>.0025:route.append(goal)
 for i in route.size():route[i].y=start.y
 return route

static func seed_state(seed_value:int,forced_count:=0,forced_start:=-1.)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard-raccoons-v1",seed_value])
 var has_event:=rng.randi_range(0,99)<EVENT_CHANCE
 var mass:=rng.randi_range(0,99)<LARGE_CHANCE
 var count:=rng.randi_range(15,25) if mass else rng.randi_range(2,8)
 if forced_count>0:count=clampi(forced_count,2,MAX_CAST);has_event=true
 var start:=float(rng.randi_range(65,480))
 if forced_start>=0.:start=forced_start
 var rows:Array=[]
 if has_event:
  for i:int in count:
   var side:float=-1. if i%2==0 else 1.
   var lane:= -16.20+float((i >> 1)%7-3)*.40+rng.randf_range(-.12,.12)
   var p:=Vector3(side*8.50,FLOOR,lane-.9)
   rows.append({"id":i,"at":start+float(rng.randi_range(0,20))*.45,"pos":p,"yaw":0.,"phase":"waiting",
    "inside":false,"portal":"","cross":-1,"crossing_out":false,"path":[],"index":0,"serial":0,"next":0.,"wait_until":0.,
    "pace":rng.randf_range(.62,1.10),"side":side,"lane":lane,"entry_portal":"","loot_next":0.,"loot_serial":0})
 return {"schema":VERSION,"phase":"waiting" if has_event else "none","start":start,"last":0.0,
  "count":rows.size(),"actors":rows,"service_due":-1.,"service_at":-1.,"service_end":-1.,"service_started":false,"service_door_attempted":false,"service_door_owned":false,"dog_until":0.,"dog_id":-1,"dog_serial":0,"dog_paid_serial":-1,
  "damage":{"food":0,"tea":0,"coffee":0,"ammo":0},"scared":0}

static func valid(v:Variant)->bool:
 if not v is Dictionary or v.get("schema")!=VERSION or v.get("phase") not in ["waiting","none","active","service","done"]:return false
 var actors=v.get("actors")
 if not actors is Array or actors.size()>MAX_CAST or int(v.get("count",-1))!=actors.size():return false
 for key:String in ["start","last","service_due","service_at","service_end","dog_until"]:
  var t=v.get(key)
  if not (t is float or t is int) or not is_finite(float(t)) or t>MAX_TIME or t< -1.:return false
 for i in actors.size():
  var a=actors[i]
  if not a is Dictionary or a.get("id")!=i:return false
  if a.get("phase") not in ["waiting","enter_yard","yard","enter_room","inside","exit_room","escape","hide","gone"]:return false
  if not a.get("pos") is Vector3 or not a.pos.is_finite() or a.pos.length()>40.:return false
  if not a.get("path") is Array or a.path.size()>24:return false
  for p in a.path:
   if not p is Vector3 or not p.is_finite() or p.length()>40.:return false
  if not a.get("index") is int or a.index<0 or a.index>a.path.size():return false
  if not a.get("inside") is bool or a.get("portal") not in ["","front","left","right","rear"]:return false
  if not a.get("entry_portal") in ["","front","left","right","rear"]:return false
  for k:String in ["at","next","pace","lane","side","wait_until","loot_next","yaw"]:
   var n=a.get(k)
   if not (n is int or n is float) or not is_finite(float(n)):return false
  for k:String in ["serial","cross","loot_serial"]:
   if not a.get(k) is int:return false
  if not a.get("crossing_out") is bool:return false
 var damage=v.get("damage")
 if not damage is Dictionary:return false
 for k in ITEMS:
  if not damage.get(k) is int or damage[k]<0 or damage[k]>1000:return false
 return v.get("dog_id") is int and v.dog_id>=-1 and v.dog_id<actors.size() and v.get("scared") is int

static func attach(n:Dictionary)->Dictionary:
 if not valid(n.get("raccoons")):
  n.raccoons=seed_state(int(n.seed))
  # Never backdate a new event into a legacy already-played watch.
  if float(n.get("seconds",0.))>0.:
   n.raccoons.phase="none";n.raccoons.actors=[];n.raccoons.count=0
   n.raccoons.last=float(n.seconds)
 return n.raccoons

static func call_service(v:Dictionary,seed_value:int,now:float)->int:
 if v.phase!="active" or v.service_due>=0.:return -1
 var rng:=RandomNumberGenerator.new();rng.seed=hash(["guard-control-v1",seed_value])
 var delay:=rng.randi_range(180,300)
 v.service_due=now+float(delay)
 return delay

static func active(v:Dictionary)->bool:return v.get("phase") in ["active","service"]
static func dog_busy(v:Dictionary,now:float)->bool:return active(v) and int(v.get("dog_id",-1))>=0 and now<float(v.get("dog_until",0.))

static func _rng(seed_value:int,a:Dictionary)->RandomNumberGenerator:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["raccoon-route-v1",seed_value,a.id,a.serial])
 a.serial+=1
 return rng

static func _path(a:Dictionary,points:Array,phase:String,portal:="",cross:=-1,out:=false)->void:
 a.path=points;a.index=0;a.phase=phase;a.portal=portal;a.cross=cross;a.crossing_out=out

static func _entry_fence(a:Dictionary,out:=false)->Array:
 var x:float=a.side
 var z:float=a.lane
 var p:Array=[Vector3(x*8.47,FLOOR,z),Vector3(x*8.29,.49,z),Vector3(x*8.18,1.14,z),Vector3(x*8.04,1.83,z),
  Vector3(x*7.82,1.88,z),Vector3(x*7.60,1.05,z),Vector3(x*7.42,FLOOR,z)]
 if out:p.reverse()
 return p

static func _front_hub(a:Dictionary)->Vector3:
 return Vector3(float(a.side)*(1.78+float(a.id%4)*.36),FLOOR,-7.05+float(a.id%5-2)*.32)

static func _yard_wander(a:Dictionary,seed_value:int)->void:
 var r:=_rng(seed_value,a)
 var side:float=a.side
 var front:=_front_hub(a)
 var n:=r.randi_range(0,5)
 var x:=side*(2.2+r.randf_range(0.,1.4))
 var points:Array=[]
 # Some of the first arrivals linger behind the bins and sniff along the
 # fence rather than following the same central walk as the whole swarm.
 if a.pos.z< -14.5 and n>=4:
  points.append(Vector3(side*r.randf_range(2.2,6.65),FLOOR,r.randf_range(-17.,-15.15)))
  if n==5:points.append(Vector3(side*r.randf_range(1.7,5.8),FLOOR,r.randf_range(-17.,-15.15)))
  _path(a,points,"yard");return
 if a.pos.z>-4.7: # return around the cabin, never through an exterior wall.
  points.append(Vector3(side*3.42,FLOOR,-.18));points.append(Vector3(side*3.42,FLOOR,-4.88))
 if a.pos.z< -11.9:points.append(Vector3(side*1.72,FLOOR,-11.65))
 points.append(front)
 match n:
  0: # climb one of the true steel hopper lanes beside the sacks, investigate edge.
   # Measured GLB hopper faces z=-12.56 and rails y=1.24 (left)
   # / .82 (right), x=±2.8..6.7. Stay on actual rim, then descend.
   var top:=1.25 if side<0. else .84
   var x_hopper:=side*(4.1+float(a.id%4)*.26)
   points.append(Vector3(side*1.68,FLOOR,-11.65))
   points.append(Vector3(x_hopper,FLOOR,-12.20))
   points.append(Vector3(x_hopper,top*.48,-12.34))
   points.append(Vector3(x_hopper,top,-12.55))
   points.append(Vector3(x_hopper+side*.42,top,-12.55))
   points.append(Vector3(x_hopper+side*.42,top*.49,-12.34))
   points.append(Vector3(x_hopper+side*.42,FLOOR,-12.20))
   points.append(Vector3(side*1.68,FLOOR,-11.65))
  1:points.append(Vector3(x,FLOOR,-6.5-r.randf_range(0.,2.8)))
  2:points.append(Vector3(side*1.6,FLOOR,-13.6-r.randf_range(0.,1.1)))
  _:points.append(Vector3(side*3.36,FLOOR,-4.88));points.append(Vector3(side*3.36,FLOOR,-1.2))
 _path(a,points,"yard")

static func _portal_route(key:String,variant:=0)->Array:
 # The exterior threshold remains exact. Left/right routes descend from
 # opposite real desk edges; fronts/rears lead into different aisle nodes.
 match key:
  "front":return [FRONT_APPROACH,Vector3(-1.97,FLOOR,-4.56),Vector3(-1.97,FLOOR,-4.19),Vector3(-1.41,FLOOR,-3.82),ROOM_POINTS[0]]
  "left","right":
   var sign_x:= -1. if key=="left" else 1.
   var points:Array=[Vector3(sign_x*.43,FLOOR,-5.03),Vector3(sign_x*.43,.56,-4.69),Vector3(sign_x*.43,1.30,-4.56),Vector3(sign_x*.43,1.30,-4.30),Vector3(sign_x*.43,.82,-3.98)]
   var left_descent:=key=="left" if variant%3!=2 else key=="right"
   if left_descent:points.append_array([Vector3(-.83,.82,-3.78),Vector3(-1.13,.37,-3.68),ROOM_POINTS[0]])
   else:points.append_array([Vector3(.81,.82,-3.78),Vector3(1.13,.37,-3.52),ROOM_POINTS[7]])
   return points
  _:return [REAR_APPROACH,Vector3(0.,FLOOR,-.75),Vector3(0.,FLOOR,-1.13),REAR_AISLE,ROOM_POINTS[13]]

static func _cross_idx(key:String)->int:return 3 if key in ["left","right"] else 2

static func _room_approach(a:Dictionary,key:String)->void:
 var points:Array=[];var side:float=a.side
 if a.pos.z>-4.7:
  points.append(Vector3(side*3.42,FLOOR,-.18));points.append(Vector3(side*3.42,FLOOR,-4.88))
 points.append(_front_hub(a))
 if key=="rear":
  points.append(Vector3(3.35,FLOOR,-4.88));points.append(Vector3(3.35,FLOOR,-1.22));points.append(Vector3(2.85,FLOOR,-.18))
 var start:=points.size()
 var variant:=int(a.id+a.serial)%3
 var portal:=_portal_route(key,variant)
 points.append_array(portal)
 a.entry_portal=key;a.entry_variant=variant;a.forage=""
 _path(a,points,"enter_room",key,start+_cross_idx(key))

static func _interior_wander(a:Dictionary,seed_value:int)->void:
 var r:=_rng(seed_value,a)
 # Different physical supply areas plus several harmless inspection points.
 # No resource loss until that animal reaches its own target and pauses.
 var options:Array=[[11,"food"],[16,"food"],[9,"tea"],[10,"coffee"],[12,"ammo"],[15,"ammo"],
  [2,""],[14,""],[17,""],[4,""],[5,""],[6,""],[8,""]]
 var choice:Array=options[r.randi_range(0,options.size()-1)]
 if int(a.get("forage_node",-1))==int(choice[0]):choice=options[(options.find(choice)+1)%options.size()]
 var dest:int=choice[0]
 a.forage=choice[1];a.forage_node=dest
 var origin:Vector3=a.pos
 var route:Array=[]
 if origin.y>.20: # Possible older saved perched animal: step down first.
  origin=Vector3(origin.x,FLOOR,origin.z);route.append(origin)
 route.append_array(_floor_path(origin,dest,int(a.id+a.serial)))
 _path(a,route,"inside")

static func _exit_room(a:Dictionary,key:String)->void:
 var variant:=int(a.get("entry_variant",a.id%3))
 var portal:=_portal_route(key,variant)
 var dest:int=ROOM_POINTS.find(portal.back())
 var path:=_floor_path(a.pos,dest,int(a.id+a.serial)) if dest>=0 else []
 # The first reversed route point is the same floor anchor; no duplicate.
 portal.reverse()
 var base:=path.size()
 if not path.is_empty() and path.back()==portal.front():path.pop_back();base-=1
 path.append_array(portal)
 path.append(_front_hub(a) if key!="rear" else Vector3(3.35,FLOOR,-.18))
 var cross:int=base+portal.size()-_cross_idx(key)
 _path(a,path,"exit_room",key,cross,true)

static func _escape(a:Dictionary)->void:
 var side:float=a.side
 var points:Array=[]
 if a.pos.z>-4.7:
  points.append(Vector3(side*3.42,FLOOR,-.18));points.append(Vector3(side*3.42,FLOOR,-4.88))
 points.append(_front_hub(a));points.append(Vector3(side*1.70,FLOOR,-15.58))
 points.append_array(_entry_fence(a,true))
 points.append(Vector3(side*8.60,FLOOR,float(a.lane)-1.2))
 _path(a,points,"escape")

static func scare(v:Dictionary,origin:Vector3,radius:=24.0)->int:
 if not active(v):return 0
 var count:=0
 for a:Dictionary in v.actors:
  if a.phase in ["waiting","gone","escape","exit_room","hide"]:continue
  if origin.distance_squared_to(a.pos)>radius*radius:continue
  if a.inside:
   # Finish the physical desk descent before hiding or turning for an exit.
   # Otherwise a scared animal can hang in the air above the table.
   if a.phase=="enter_room" and a.pos.y>.22:a.scare_pending=true
   else:_path(a,[],"hide");a.wait_until=v.last+8.
  elif a.phase=="enter_yard":
   var retreat:Array=[]
   for i in range(a.index-1,-1,-1):retreat.append(a.path[i])
   retreat.append(Vector3(a.side*8.6,FLOOR,float(a.lane)-1.2))
   _path(a,retreat,"escape")
  elif a.phase=="enter_room" or a.pos.y>.15:
   # Back down the actual route before departing; never fly directly
   # from a sill or hopper to the fence behind a solid wall.
   var retreat:Array=[]
   for i in range(a.index-1,-1,-1):retreat.append(a.path[i])
   retreat.append(_front_hub(a))
   retreat.append(Vector3(a.side*1.7,FLOOR,-15.58))
   retreat.append_array(_entry_fence(a,true))
   retreat.append(Vector3(a.side*8.6,FLOOR,float(a.lane)-1.2))
   _path(a,retreat,"escape")
  else:_escape(a)
  v.scared+=1;count+=1
 return count

static func _finish_path(a:Dictionary,now:float)->void:
 var old:String=a.phase
 a.path=[];a.index=0;a.portal="";a.cross=-1
 match old:
  "enter_yard":a.phase="yard";a.next=now+.4+float(a.id%7)*.29
  "exit_room":a.phase="yard";a.next=now+.2
  "enter_room":
   if a.get("scare_pending",false):a.phase="hide";a.wait_until=now+8.;a.scare_pending=false
   else:a.phase="inside";a.next=now+.2;a.loot_next=now+4.+float(a.id%4)*.5
  "escape":a.phase="gone"
  "yard","inside":a.next=now+.9+float(a.serial%5)*.54

# Shared deterministic segment speed. Prediction uses precisely the same
# piecewise integrator as the authoritative 8 Hz watch; no per-frame RNG.
static func segment_speed(a:Dictionary,from:Vector3,to:Vector3)->float:
 var pace:float=a.pace*(1.9 if a.phase in ["escape","exit_room"] else 1.)
 if absf(to.y-from.y)>.20:pace*=.72
 return pace

static func render_position(a:Dictionary,last:float,now:float,open:Dictionary)->Vector3:
 var at:Vector3=a.pos
 var budget:=clampf(now-last,0.,STEP)
 var index:int=a.index
 while budget>.00001 and index<a.path.size():
  if a.portal!="" and index==a.cross and not open.get(a.portal,false):break
  var p:Vector3=a.path[index]
  var pace:=segment_speed(a,at,p)
  var distance:=at.distance_to(p)
  if distance>pace*budget:return at.move_toward(p,pace*budget)
  at=p;budget-=distance/maxf(.01,pace);index+=1
 return at

static func _walk(a:Dictionary,now:float,open:Dictionary)->void:
 if a.path.is_empty() or a.index>=a.path.size():return
 var budget:=STEP
 var heading:=Vector3.ZERO
 while budget>.00001 and a.index<a.path.size():
  var p:Vector3=a.path[a.index]
  if a.portal!="" and a.index==a.cross and not open.get(a.portal,false):
   # Return along the real traversed approach, never through a closed leaf.
   var back:Array=[]
   for i in range(a.index-1,-1,-1):back.append(a.path[i])
   _path(a,back,"inside" if a.inside else "yard")
   a.next=now+1.;break
  var old:Vector3=a.pos
  var pace:=segment_speed(a,old,p)
  var distance:=old.distance_to(p)
  a.pos=old.move_toward(p,pace*budget)
  var delta:Vector3=a.pos-old
  if Vector2(delta.x,delta.z).length()>.0001:heading=delta
  if distance<=pace*budget+.00001:
   budget-=distance/maxf(.01,pace)
   if a.portal!="" and a.index==a.cross:a.inside=not a.crossing_out
   a.index+=1
   if a.index>=a.path.size():_finish_path(a,now);break
  else:break
 if Vector2(heading.x,heading.z).length()>.0001:a.yaw=atan2(-heading.x,-heading.z)

static func _loot(a:Dictionary,stock:Dictionary,v:Dictionary,seed_value:int,now:float,cues:Array)->void:
 if v.phase=="service" or a.phase!="inside" or not a.inside or a.loot_next>now or not a.path.is_empty():return
 var choices:Array=[]
 var wanted:String=str(a.get("forage","legacy"))
 if wanted=="":return
 for id in ITEMS:
  if int(stock.get(id,0))>0 and (wanted=="legacy" or id==wanted or (wanted in ["tea","coffee"] and id in ["tea","coffee"])):choices.append(id)
 if choices.is_empty():return
 var rng:=RandomNumberGenerator.new();rng.seed=hash(["raccoon-loot",seed_value,a.id,a.loot_serial])
 a.loot_serial+=1
 # Raccoons can tear packets and food. Ammunition is scattered, not eaten.
 var id:String=choices[rng.randi_range(0,choices.size()-1)]
 stock[id]-=1;v.damage[id]+=1;a.loot_next=now+rng.randf_range(6.,12.)
 cues.append({"kind":"loot","id":id,"pos":a.pos,"inside":true})

static func _open_keys(open:Dictionary)->Array:
 var list:Array=[]
 for key in PORTALS:
  if open.get(key,false):list.append(key)
 return list

static func _tick_actor(a:Dictionary,v:Dictionary,stock:Dictionary,seed_value:int,now:float,open:Dictionary,cues:Array)->void:
 if a.phase=="waiting":
  if now<a.at:return
  var points:=_entry_fence(a);points.append(Vector3(a.side*(1.55+float(a.id%5)*.51),FLOOR,-15.65-float(a.id%4)*.48))
  _path(a,points,"enter_yard")
  cues.append({"kind":"rattle","pos":a.pos,"inside":false})
 if a.phase=="gone":return
 if a.id==int(v.dog_id) and now<float(v.dog_until):return
 if not a.path.is_empty():
  _walk(a,now,open)
  return
 if a.phase=="hide":
  var available:=_open_keys(open)
  if not available.is_empty():_exit_room(a,available[0]);return
  # Closed room: scared animal does not materialize outside; stays quiet
  # until an opening or municipal crew. After eight seconds it resumes.
  if v.phase!="service" and now>=a.wait_until:a.phase="inside";a.next=now
  return
 if v.phase=="service" and v.get("service_started",true):
  if a.inside:
   # Crew can recover a trapped animal without inventing a wall exit.
   var choices:=_open_keys(open)
   if choices.is_empty():_path(a,[],"hide");a.wait_until=now+30.
   else:_exit_room(a,choices[0])
  else:_escape(a)
  return
 if a.phase=="inside":
  _loot(a,stock,v,seed_value,now,cues)
  if now>=a.next:_interior_wander(a,seed_value)
 elif a.phase=="yard" and now>=a.next:
  var r:=_rng(seed_value,a)
  var openings:=_open_keys(open)
  # Individual animals investigate doors at different times; avoid 25
  # synchronized animals forcing an identical trajectory.
  if not openings.is_empty() and r.randi_range(0,99)<52:
   _room_approach(a,openings[r.randi_range(0,openings.size()-1)])
  else:
   _yard_wander(a,seed_value)
   if r.randi_range(0,99)<45:cues.append({"kind":"rustle","pos":a.pos,"inside":false})

static func tick(v:Dictionary,n:Dictionary,stock:Dictionary,open:Dictionary)->Array:
 var cues:Array=[]
 var now:=float(n.seconds)
 if v.phase in ["none","done"] or n.finished:return cues
 if now<v.last:return cues
 if v.phase=="waiting" and now>=v.start:
  v.phase="active";cues.append({"kind":"begin","pos":Vector3(0.,FLOOR,-15.),"inside":false})
 if v.phase=="waiting":v.last=now;return cues
 if v.service_due>=0. and v.phase=="active" and now>=v.service_due:
  v.phase="service";v.service_at=float(v.service_due);v.service_end=float(v.service_due)+SERVICE_ENGAGE_DELAY+55.;v.service_started=false
  for actor:Dictionary in v.actors:
   if actor.phase=="waiting":actor.phase="gone"
  cues.append({"kind":"service","pos":Vector3(5.,FLOOR,-20.56),"inside":false})
 var simulated:int=0
 while float(v.last)+STEP<=now+.000001 and simulated<240:
  v.last+=STEP;simulated+=1
  if v.phase=="service" and not v.get("service_started",true) and v.last>=float(v.service_at)+SERVICE_ENGAGE_DELAY:
   # Crew has physically reached the yard. Only now initiate the retreat;
   # complete any sill/hopper descent already under way.
   v.service_started=true
   for actor:Dictionary in v.actors:
    if actor.phase not in ["waiting","gone","escape","exit_room"] and actor.portal=="" and actor.pos.y<=.20:
     actor.path=[];actor.next=v.last
  if v.phase=="service" and v.last>=v.service_end:
   # Never erase a visible actor as a substitute for collection. A trapped
   # animal remains until a genuine opening exists and the exit is walked.
   v.service_end=v.last+15.
   if v.actors.any(func(a):return a.inside and a.phase!="gone") and _open_keys(open).is_empty():
    cues.append({"kind":"service_wait","pos":Vector3.ZERO,"inside":true})
  for a:Dictionary in v.actors:_tick_actor(a,v,stock,int(n.seed),float(v.last),open,cues)
  if v.actors.all(func(a):return a.phase=="gone"):
   v.phase="done";v.dog_id=-1;v.dog_until=0.
   cues.append({"kind":"clear","pos":Vector3.ZERO,"inside":true});return cues
 return cues

static func dog_contact(v:Dictionary,now:float,dog_pos:Vector3,can_start:bool)->int:
 if not active(v):return -1
 var target:=int(v.dog_id)
 if target>=0:
  if target>=v.actors.size() or v.actors[target].phase in ["gone","escape","exit_room","hide"] or now>=v.dog_until:
   if target<v.actors.size() and v.actors[target].inside:
    var a:Dictionary=v.actors[target]
    _path(a,[],"hide");a.wait_until=now+11.
   elif target<v.actors.size() and v.actors[target].phase!="gone":_escape(v.actors[target])
   v.dog_id=-1;v.dog_until=0.
  else:return target
 if not can_start:return -1
 var dist:=INF
 for a:Dictionary in v.actors:
  if not a.inside or a.phase not in ["inside","enter_room"]:continue
  # Dog is grounded: never start a fight through the tabletop or a wall.
  if a.pos.y>.22 or absf(a.pos.x)>1.5 or a.pos.z< -3.30 or a.pos.z> -1.35 or not floor_clear(a.pos):continue
  var d:float=dog_pos.distance_squared_to(a.pos)
  if d<dist:target=int(a.id);dist=d
 if dist<3.6*3.6:
  v.dog_id=target;v.dog_until=now+8.+float(target%4);v.dog_serial=int(v.get("dog_serial",0))+1
  var held:Dictionary=v.actors[target]
  _path(held,[],"inside");held.next=v.dog_until+.2;held.forage=""
  return target
 return -1
