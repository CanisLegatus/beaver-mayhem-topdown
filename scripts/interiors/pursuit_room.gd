extends RefCounted
## Local adapter for real outdoor actors. Their health, identity and art stay
## authoritative outside; only coordinates/cooldowns on the current floor live here.
const Proportions=preload("res://scripts/visual/actor_proportions.gd")
const House=preload("res://scripts/home/state.gd")
const Balance=preload("res://scripts/balance.gd")
const GREETING_SECONDS:=0.55
const SWING_RANGE:=29.0
const MIN_SPACING:=18.0
const ROUTE_INTERVAL:=0.32
const MAX_FRAME_ADVANCE:=0.10
const SHOT_RANGE:=245.0
const HIT_RADIUS:=15.0
const STAB_COLOR:=Color("#ffba6b")

var _room:WeakRef
var _household:=false
var _damage:Callable
var _inside:Dictionary={}
var _clock:=0.0
var trace:=PackedVector2Array()
var trace_time:=0.0

func mount(room:Control,household:bool,damage_player:Callable,preserve:=false)->void:
 if not preserve or _household!=household:clear()
 _room=weakref(room);_household=household;_damage=damage_player

func _live(actor)->bool:
 return is_instance_valid(actor) and actor.is_inside_tree() and not actor.is_queued_for_deletion() and not bool(actor.get("dead")) and float(actor.get("hp"))>0.0

func admit(actor)->bool:
 var room = _room.get_ref() if _room!=null else null
 if not is_instance_valid(room) or not _live(actor):return false
 var id:int=actor.get_instance_id()
 if _inside.has(id):return true
 var entry:Vector2i=House.ENTRY if _household else room.plan.entry
 var point:=_entry_position(room,entry,id)
 if not point.is_finite():return false
 var stats:Dictionary=Balance.ENEMIES.get(str(actor.get("kind")),Balance.ENEMIES.beaver)
 var scale:=float(room.get_script().get_script_constant_map().get("WORLD_PER_UNIT",2.0))
 _inside[id]={"actor":weakref(actor),"point":point,"angle":Vector2.DOWN,"speed":float(stats.speed)/scale,
  "damage":int(stats.get("melee",stats.damage)),"recovery":maxf(.55,float(stats.cooldown)),"charge":maxf(.45,float(stats.windup)),
  "wait":GREETING_SECONDS,"attack":0.0,"flash":0.0,"route":PackedVector2Array(),"retry":0.0,"moving":false}
 return true

func _entry_position(room,entry:Vector2i,id:int)->Vector2:
 var threshold:Vector2=room.cell_center(entry) if _household else room._centre(entry)
 if not _walkable(room,threshold) or not _separated(threshold,id):return Vector2.INF
 var player_at:Vector2=room.avatar
 if threshold.distance_squared_to(player_at)>=MIN_SPACING*MIN_SPACING:return threshold
 # A player who stopped exactly at the incoming threshold must not overlap
 # an entrant. Select a directly connected, visibly reachable porch/foyer
 # cell instead. If all sides are blocked, the original actor waits outside.
 for offset:Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
  var cell:=entry+offset
  if _household and not House.connects(entry,cell):continue
  var candidate:Vector2=room.cell_center(cell) if _household else room._centre(cell)
  if candidate.distance_squared_to(player_at)<MIN_SPACING*MIN_SPACING or not _separated(candidate,id):continue
  if _line(room,threshold,candidate):return candidate
 return Vector2.INF

func clear()->void:
 _inside.clear();_clock=0.0
 _room=null;_damage=Callable()

func occupants()->Array[Vector2]:
 var result:Array[Vector2]=[]
 for row:Dictionary in _inside.values():
  if _live(row.actor.get_ref()):result.append(row.point)
 return result

func _walkable(room,point:Vector2)->bool:
 return room._can_step(point) if _household else room._clear(point)

func _separated(point:Vector2,id:int)->bool:
 for r in _inside:
  if r!=id and _live(_inside[r].actor.get_ref()) and point.distance_squared_to(_inside[r].point)<MIN_SPACING*MIN_SPACING:return false
 return true

func _line(room,a:Vector2,b:Vector2)->bool:
 # Query the same furniture, floor and live door leaves as the avatar.
 var steps:=maxi(1,ceili(a.distance_to(b)/5.0))
 for i in range(1,steps+1):
  if not _walkable(room,a.lerp(b,float(i)/steps)):return false
 return true

func _house_route(room,from:Vector2i,to:Vector2i)->PackedVector2Array:
 var result:=PackedVector2Array()
 if not House.is_walkable(from) or not House.is_walkable(to):return result
 var found:Dictionary={from:from}
 var queue:Array[Vector2i]=[from]
 var head:=0
 while head<queue.size() and not found.has(to):
  var cell:=queue[head];head+=1
  for d:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
   var next:=cell+d
   if found.has(next) or not House.connects(cell,next):continue
   if next!=to and not _walkable(room,room.cell_center(next)):continue
   found[next]=cell;queue.append(next)
 if not found.has(to):return result
 var step:=to
 while step!=from:
  result.insert(0,room.cell_center(step));step=found[step]
 return result

func _approach(room,row:Dictionary,id:int,target:Vector2,step:float)->void:
 var point:Vector2=row.point
 var destination:=target
 if not _line(room,point,target):
  if row.retry<=0.0:
   var from:Vector2i=room._cell(point)
   var to:Vector2i=room._cell(target)
   row.route=_house_route(room,from,to) if _household else room._route(from,to)
   row.retry=ROUTE_INTERVAL
  var path:PackedVector2Array=row.route
  while not path.is_empty() and point.distance_squared_to(path[0])<4.0:path.remove_at(0)
  row.route=path
  if path.is_empty():return
  destination=path[0]
 var delta:=destination-point
 if delta.length_squared()<1.0:return
 row.angle=delta.normalized()
 var door:Dictionary=room._near_door(point)
 if not door.is_empty() and absf(float(door.goal))<=.01:
  var normal:Vector2=door.normal
  if row.angle.dot(normal)*(point-Vector2(door.mid)).dot(normal)<-.08:room._open_door(door,point)
 var next:=point.move_toward(destination,float(row.speed)*step)
 if not _line(room,point,next) or not _separated(next,id):return
 # A point-blank player is warned and can move away, but not clipped through.
 if next.distance_squared_to(target)<MIN_SPACING*MIN_SPACING:return
 row.moving=true;row.point=next

func advance(dt:float)->void:
 trace_time=maxf(0.0,trace_time-dt)
 if _room==null or _inside.is_empty() or not is_finite(dt) or dt<=0.0:return
 var room=_room.get_ref()
 if not is_instance_valid(room):return
 var step:=minf(dt,MAX_FRAME_ADVANCE)
 _clock+=step
 var target:Vector2=room.avatar
 for id in _inside.keys():
  var row:Dictionary=_inside.get(id,{})
  if row.is_empty():return # a lethal callback may synchronously close the room
  var actor=row.actor.get_ref()
  if not _live(actor):
   _inside.erase(id);continue
  var point:Vector2=row.point
  row.retry=maxf(0.0,float(row.retry)-step)
  row.flash=maxf(0.0,float(row.flash)-step)
  row.moving=false
  row.wait=maxf(0.0,float(row.wait)-step)
  if row.attack>0.0:
   row.attack=maxf(0.0,float(row.attack)-step)
   if row.attack<=0.0:
    row.wait=row.recovery
    # Committed swing hits only in range, unobstructed, and in its arc.
    if point.distance_to(target)<=SWING_RANGE and _line(room,point,target) and (point==target or row.angle.dot(point.direction_to(target))>=.5):
     row.flash=.14
     if _damage.is_valid():_damage.call(actor,row.damage)
   continue
  if point.distance_to(target)<=SWING_RANGE and _line(room,point,target):
   if row.wait<=0.0:
    if point!=target:row.angle=point.direction_to(target)
    row.attack=row.charge
   continue
  _approach(room,row,id,target,step)
 if not is_instance_valid(room):return
 room.queue_redraw()
 # Generic rooms render the floor-local sprites on a private CanvasItem.
 if not _household and is_instance_valid(room.layer):room.layer.queue_redraw()

## A miss consumes the same cooldown but can never hurt someone behind a wall.
## `hurt(actor,amount)` is the bridge to original HP and game death effects.
func shoot(room_point:Vector2,spend:Callable,hurt:Callable)->bool:
 var room=_room.get_ref() if _room!=null else null
 if not is_instance_valid(room) or not room_point.is_finite():return false
 return _shoot(room,room_point-Vector2(room.avatar),0.0,spend,hurt)

## A modest touch-stick cone (12°), still with strict floor/door occlusion.
func shoot_direction(direction:Vector2,spend:Callable,hurt:Callable)->bool:
 var room=_room.get_ref() if _room!=null else null
 if not is_instance_valid(room):return false
 return _shoot(room,direction,.213,spend,hurt)

func _shoot(room,aim:Vector2,cone:float,spend:Callable,hurt:Callable)->bool:
 if not aim.is_finite() or aim.length_squared()<.0001 or not spend.is_valid() or not hurt.is_valid():return false
 var origin:Vector2=room.avatar
 var direction:=aim.normalized()
 var best:=SHOT_RANGE*SHOT_RANGE
 var hit:Dictionary={}
 for row:Dictionary in _inside.values():
  if not _live(row.actor.get_ref()):continue
  var target:Vector2=row.point
  var dist:=origin.distance_squared_to(target)
  var projection:=(target-origin).dot(direction)
  if projection<0.0 or dist>best or (origin+direction*projection).distance_to(target)>maxf(HIT_RADIUS,projection*cone) or not _line(room,origin,target):continue
  best=dist;hit=row
 if not _household:
  for id in room.person_slots:
   var target:Vector2=room._centre(room.plan.anchors[room.person_slots[id]])
   var dist:=origin.distance_squared_to(target)
   var projection:=(target-origin).dot(direction)
   if projection<0.0 or dist>best or (origin+direction*projection).distance_to(target)>maxf(HIT_RADIUS,projection*cone) or not _line(room,origin,target):continue
   best=dist;hit={"point":target,"resident":id}
 if not spend.call():return false
 var end:=origin
 for i in range(1,51):
  var point:=origin+direction*(SHOT_RANGE*float(i)/50.0)
  if not _walkable(room,point):break
  end=point
 trace=PackedVector2Array([origin,hit.get("point",end)])
 trace_time=.105
 if hit.is_empty():return true
 if hit.has("resident"):
  room.assault(hit.resident)
  return true
 hit.attack=0.0;hit.wait=maxf(.32,float(hit.wait));hit.flash=.20
 hurt.call(hit.actor.get_ref(),Balance.LOG_DAMAGE)
 if not is_instance_valid(room):return true
 room.queue_redraw()
 if not _household and is_instance_valid(room.layer):room.layer.queue_redraw()
 return true

func draw(canvas:CanvasItem,basis:=Transform2D.IDENTITY)->void:
 if trace_time>0 and trace.size()==2:
  canvas.draw_set_transform_matrix(basis)
  canvas.draw_line(trace[0],trace[1],Color(1,.74,.34,trace_time*7),2.2,true)
  canvas.draw_circle(trace[1],3.7,Color("#ffe09c"))
 var rows:Array=_inside.values()
 rows.sort_custom(func(a,b):return a.point.y<b.point.y)
 for row:Dictionary in rows:
  var actor=row.actor.get_ref()
  if not _live(actor):continue
  var point:Vector2=row.point
  canvas.draw_set_transform_matrix(basis)
  canvas.draw_circle(point+Vector2(3.0,6.0),11.5,Color("#10141690"))
  if row.attack>0.0:
   var progress:=1.0-clampf(float(row.attack)/float(row.charge),0.0,1.0)
   var direction:Vector2=row.angle
   var angle:=direction.angle()
   canvas.draw_arc(point,SWING_RANGE,angle-PI/3.0,angle+PI/3.0,16,Color(STAB_COLOR,.5+progress*.5),2.0,true)
   canvas.draw_line(point+direction*9.0,point+direction*lerpf(9.0,SWING_RANGE,progress),Color(STAB_COLOR,.36),2.0,true)
  var frames:Variant=actor.get("frames")
  var tex:Texture2D=actor.get("outfit_texture")
  if tex==null and frames is Array and not frames.is_empty():
   var index:=3 if row.attack>0.0 else 4 if row.flash>0.0 else 1+int(_clock*9)%2 if row.moving else 0
   tex=frames[mini(index,frames.size()-1)]
  if tex==null:continue
  var heading:Vector2=row.angle
  var bob:=sin(_clock*15.0)*.05 if row.moving else 0.0
  var angle:=heading.angle()-PI*.5
  canvas.draw_set_transform_matrix(basis*Transform2D(angle,Vector2(1.0+bob,1.0-bob),0.0,point))
  var extent:=Proportions.target_extent(str(actor.get("kind")))/2.0
  canvas.draw_texture_rect(tex,Proportions.painted_rect(tex,extent),false,Color(1.4,.75,.6) if row.flash>0.0 else Color.WHITE)
 canvas.draw_set_transform_matrix(basis)
