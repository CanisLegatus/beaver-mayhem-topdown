extends RefCounted
# Per-alarm, local-only planning. Nothing here becomes an NPC or save record.
const GROUP_RADIUS=104.0
const GROUP_SIZE=5
const GROUP_CELL=128.0
const BRANCH_RADIUS=90.0
const LEADER_HEAD_START=.12
var alarms={}
var shelter_checks=0
var shelter_searches=0
var groups_created=0
var group_joins=0
var shared_paths=0

func alarm(level,streets,zone:String,threat:Vector2,now:float,until:float)->Dictionary:
 var cached:Dictionary=alarms.get(zone,{})
 if not cached.is_empty() and cached.revision==level.nav_revision and cached.threat==threat and cached.until>now:
  cached.until=until
  return cached
 var sites={}
 for point in streets.tour(zone):
  if not sites.has(point) and level.loaded.has(Vector2i(point/800)):
   sites[point]={"distance":point.distance_to(threat),"clear":-1}
 cached={"threat":threat,"revision":level.nav_revision,"until":until,"sites":sites,"near":{}}
 alarms[zone]=cached
 return cached

func best_shelter(level,sites:Dictionary,pos:Vector2,reserved:Dictionary)->Vector2:
 shelter_searches+=1
 var best=-INF
 var selected=Vector2.INF
 for point in sites:
  if reserved.has(point):continue
  var distance=pos.distance_squared_to(point)
  if distance>1000.0*1000.0:continue
  var site:Dictionary=sites[point]
  var score:float=site.distance-sqrt(distance)*.25
  if score<=best:continue
  if site.clear<0:
   shelter_checks+=1
   site.clear=0 if level.blocked(point,18) else 1
  if site.clear==0:continue
  best=score;selected=point
 return selected

func assign(level,streets,zone:String,threat:Vector2,now:float,until:float,pos:Vector2,resident:String,groupable:bool)->Dictionary:
 var cached=alarm(level,streets,zone,threat,now,until)
 var groups:Dictionary=cached.near
 var bucket=Vector2i((pos/GROUP_CELL).floor())
 var reserved={}
 if groupable:
  for y in range(-1,2):
   for x in range(-1,2):
    for group in groups.get(bucket+Vector2i(x,y),[]):
     if pos.distance_squared_to(group.origin)>GROUP_RADIUS*GROUP_RADIUS:continue
     for outlet in group.slots.values():reserved[outlet]=true
     if group.slots.has(resident):
      return {"group":group,"goal":group.slots[resident]}
     if group.slots.size()>=GROUP_SIZE or pos.distance_squared_to(group.anchor)>1000.0*1000.0:continue
     if (pos-threat).dot(group.origin-threat)<=0.0 or (group.anchor-pos).dot(pos-threat)<=0.0:continue
     # Adjacent across a wall does not mean the same side of the street.
     if not level.planner.clear_body(level,pos,group.origin):continue
     var outlet=free_outlet(level,group,pos,threat)
     if not outlet.is_finite():continue
     group.slots[resident]=outlet
     group_joins+=1
     return {"group":group,"goal":outlet}
 var goal=best_shelter(level,cached.sites,pos,reserved)
 if not goal.is_finite() and not reserved.is_empty():goal=best_shelter(level,cached.sites,pos,{})
 if not goal.is_finite() or not groupable or (goal-pos).dot(pos-threat)<=0.0 or not level.model.civilians.building_at(goal).is_empty():return {"group":{},"goal":goal}
 var group={"origin":pos,"anchor":goal,"revision":level.nav_revision,"slots":{resident:goal},"path":PackedVector2Array(),"owner":resident,"ready_by":level.game.elapsed+LEADER_HEAD_START,"direct_known":false}
 if not groups.has(bucket):groups[bucket]=[]
 groups[bucket].append(group)
 groups_created+=1
 return {"group":group,"goal":goal}

func free_outlet(level,group:Dictionary,pos:Vector2,threat:Vector2)->Vector2:
 var anchor:Vector2=group.anchor
 var forward:Vector2=(anchor-group.origin).normalized()
 var side=forward.orthogonal()
 var used=group.slots.values()
 for offset in [side*44,-side*44,forward*48,-forward*48,side*76,-side*76,(forward+side)*44,(forward-side)*44,(-forward+side)*44,(-forward-side)*44]:
  var p=anchor+offset
  if p.distance_squared_to(threat)<pos.distance_squared_to(threat):continue
  if used.any(func(other):return p.distance_squared_to(other)<36.0*36.0):continue
  if not level.loaded.has(Vector2i(p/800)) or level.blocked(p,18):continue
  if not level.model.civilians.building_at(p).is_empty():continue
  if level.planner.clear_body(level,anchor,p):return p
 return Vector2.INF

func reuse(level,nav,pos:Vector2,goal:Vector2,group:Dictionary)->bool:
 if group.revision!=level.nav_revision or (nav.direct and nav.target==goal) or nav.detour_time>0:return false
 if nav.target==goal and not nav.awaiting_path and nav.index<nav.points.size():return false
 var points:PackedVector2Array=group.path
 if points.is_empty() or level.planner.revision!=level.nav_revision:return false
 # Only join a nearby waypoint that this particular resident can reach.
 # The cached suffix is immutable; every resident owns its own cursor.
 var limit=mini(points.size(),12)
 var order=range(limit)
 order.sort_custom(func(a,b):return pos.distance_squared_to(points[a])<pos.distance_squared_to(points[b]))
 for i in order:
  var p=points[i]
  var distance=pos.distance_squared_to(p)
  if distance>GROUP_RADIUS*GROUP_RADIUS:break
  if not level.planner.clear_body(level,pos,p) or level.blocked(pos.move_toward(p,24),18):continue
  nav.points=points.duplicate();nav.index=i;nav.clock=.35
  nav.target=goal;nav.revision=level.planner.revision;nav.direct=false;nav.awaiting_path=false
  shared_paths+=1
  return true
 return false

func remember(level,nav,group:Dictionary):
 if group.revision!=level.nav_revision or not group.path.is_empty() or nav.revision!=level.nav_revision or nav.target!=group.anchor:return
 if nav.direct:group.direct_known=true
 if nav.points.size()>1 and nav.points[-1].distance_squared_to(group.anchor)<=16.0*16.0:
  group.path=nav.points.duplicate()

func waits_for_route(level,group:Dictionary,resident:String)->bool:
 return group.owner!=resident and not group.direct_known and group.path.is_empty() and level.game.elapsed<group.ready_by

func opening_step(level,pos:Vector2,goal:Vector2,threat:Vector2)->Vector2:
 # Move now if there is safe room, even while the common A* job is pending.
 # The normal avoidance and final blocked-position test still run afterwards.
 for direction in [(goal-pos).normalized(),(pos-threat).normalized()]:
  if direction.is_zero_approx() or direction.dot(pos-threat)<0:continue
  var ready=clear_opening(level,pos,direction)
  if not ready.is_zero_approx():return ready
 return Vector2.ZERO

func clear_opening(level,pos:Vector2,direction:Vector2)->Vector2:
 var ahead=pos+direction*28
 if level.blocked(ahead,18) or not level.planner.clear_body(level,pos,ahead):return Vector2.ZERO
 return direction
