extends RefCounted
## Local adapter for real outdoor actors. Their health, identity and art stay
## authoritative outside; only coordinates/cooldowns on the current floor live here.
const Proportions=preload("res://scripts/visual/actor_proportions.gd")
const House=preload("res://scripts/home/state.gd")
const Balance=preload("res://scripts/balance.gd")
const Contact=preload("res://scripts/combat/contact.gd")
const Projectile=preload("res://scripts/projectile.gd")
const RANGED={"beaver":"log","lumberjack":"axe","engineer":"blueprint","outcast_leader":"mist"}
const GREETING_SECONDS:=0.55
const SWING_RANGE:=29.0
const MIN_SPACING:=18.0
const ROUTE_INTERVAL:=0.32
const MAX_FRAME_ADVANCE:=0.10
const STAB_COLOR:=Color("#ffba6b")

var _room:WeakRef
var _household:=false
var _damage:Callable
var _inside:Dictionary={}
var _shots:WeakRef
var _scale:=1.0
var _marks:Array[Dictionary]=[]
var _clock:=0.0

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
  "wait":GREETING_SECONDS,"attack":0.0,"ranged":false,"flash":0.0,"route":PackedVector2Array(),"retry":0.0,"moving":false}
 # The exterior deflection window cannot carry its outdoor trajectory into
 # a room. Shields and HP remain on the same actor; no second actor is spawned.
 if _shots!=null and actor.get("tactics")!=null:actor.tactics.reflect_window=0.0
 return true

func attach_projectiles(canvas:Node2D,room_scale:float)->void:
 _shots=weakref(canvas);_scale=room_scale

func projectile_active(shot:Node2D)->bool:
 var room=_room.get_ref() if _room!=null else null
 var holder=_shots.get_ref() if _shots!=null else null
 return is_instance_valid(room) and is_instance_valid(holder) and shot.get_parent()==holder and room.game.indoor_field_room()==room

func discard_flight()->void:
 _marks.clear()
 var holder=_shots.get_ref() if _shots!=null else null
 if not is_instance_valid(holder):return
 for shot:Node2D in holder.get_children():
  shot.spent=true;shot.hide();shot.queue_free()

func launch(aim:Vector2,kind:String,friendly:bool,source,origin:Vector2)->Node2D:
 var room=_room.get_ref() if _room!=null else null
 var holder=_shots.get_ref() if _shots!=null else null
 if not is_instance_valid(room) or not is_instance_valid(holder) or holder.get_child_count()>=100:return null
 var muzzle:=origin+aim*(27.0 if friendly else 25.0)/_scale
 if _wall_fraction(room,origin,muzzle)<=1.0:return null
 var shot:=Projectile.new()
 shot.setup(room.game,muzzle,aim,kind,friendly)
 shot.source_actor=weakref(source)
 shot.faction="player" if friendly else str(source.faction)
 shot.set_room_context(self,_scale)
 shot.z_index=0 # Room and projectile art remain below the shared field HUD.
 holder.add_child(shot)
 if not friendly:room.game.sound.play_sfx(kind)
 return shot

func player_fire(direction:Vector2)->Node2D:
 var room=_room.get_ref() if _room!=null else null
 if not is_instance_valid(room):return null
 return launch(direction,"log",true,room.game.player,room.avatar)

func _wall_fraction(room,a:Vector2,b:Vector2)->float:
 # Backdrop and furniture use the same grid as locomotion, and swinging door
 # leaves use their current physical line, not merely the open-door flag.
 var steps:=maxi(1,ceili(a.distance_to(b)/.75))
 for i in range(steps+1):
  var r:=float(i)/steps
  if not room._projectile_clear(a.lerp(b,r)):return r
 return 2.0

func _circle_fraction(a:Vector2,b:Vector2,point:Vector2,radius:float)->float:
 if a.distance_squared_to(point)<=radius*radius:return 0.0
 var t:=Geometry2D.segment_intersects_circle(a,b,point,radius)
 return t if t>=0.0 else 2.0

func projectile_ray(shot:Node2D,a:Vector2,b:Vector2)->Dictionary:
 var room=_room.get_ref() if _room!=null else null
 if not is_instance_valid(room):return {}
 var t:=_wall_fraction(room,a,b)
 var hit:Dictionary={} if t>1.0 else {"position":a.lerp(b,t)}
 if shot.friendly:
  for row:Dictionary in _inside.values():
   var actor=row.actor.get_ref()
   if not _live(actor) or actor==shot.source_actor.get_ref() or not actor.targetable():continue
   var cross:=_circle_fraction(a,b,row.point,float(Contact.RADII.get(actor.kind,23.0))/_scale)
   if cross<t:
    t=cross;hit={"collider":actor,"position":a.lerp(b,t),"actor_id":actor.get_instance_id()}
  if not _household:
   for id:String in room.person_slots:
    if not room.game.indoor_civilian_targetable(id):continue
    var at:Vector2=room._centre(room.plan.anchors[room.person_slots[id]])
    var cross:=_circle_fraction(a,b,at,float(Contact.RADII.player)/_scale)
    if cross<t:
     t=cross;hit={"resident":id,"position":a.lerp(b,t)}
 elif room.game.player.targetable():
  var cross:=_circle_fraction(a,b,room.avatar,float(Contact.RADII.player)/_scale)
  if cross<t:hit={"collider":room.game.player,"position":a.lerp(b,cross)}
 return hit

func projectile_impact(shot:Node2D,hit:Dictionary)->void:
 var room=_room.get_ref() if _room!=null else null
 if not is_instance_valid(room):return
 if hit.has("resident"):
  var amount:int=shot.damage_override if shot.damage_override>0 else Balance.SHOT_DAMAGE[shot.kind]
  room.game.hit_indoor_civilian(str(hit.resident),int(amount*(1.0+room.game.damage_level*.25)),shot.faction)
  room._refresh_people()
 if hit.has("actor_id") and _inside.has(hit.actor_id):
  var row:Dictionary=_inside[hit.actor_id]
  row.attack=0.0;row.wait=maxf(.32,float(row.wait));row.flash=.20
 _marks.append({"point":hit.position,"life":.15})
 room.game.sound.play_sfx("wood" if shot.kind=="log" else "hit")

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
 discard_flight()
 _inside.clear();_shots=null;_clock=0.0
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
 for i in range(_marks.size()-1,-1,-1):
  _marks[i].life-=dt
  if _marks[i].life<=0.:_marks.remove_at(i)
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
    if row.ranged:
     if launch(row.angle,RANGED[str(actor.kind)],false,actor,point)==null:row.wait=.16
     else:row.flash=.15
     continue
    # Committed swing hits only in range, unobstructed, and in its arc.
    if point.distance_to(target)<=(Contact.MELEE_REACH/_scale if _shots!=null else SWING_RANGE) and _line(room,point,target) and (point==target or row.angle.dot(point.direction_to(target))>=.5):
     row.flash=.14
     if _damage.is_valid():_damage.call(actor,row.damage)
   continue
  var d:=point.distance_to(target)
  var cfg:Dictionary=Balance.ENEMIES.get(str(actor.kind),Balance.ENEMIES.beaver)
  var melee_reach:=Contact.MELEE_REACH/_scale if _shots!=null else SWING_RANGE
  var may_shoot:bool=_shots!=null and RANGED.has(str(actor.kind)) and d*_scale<=float(cfg.range) and (actor.kind!="lumberjack" or d*_scale>=105.0)
  if (d<=melee_reach or may_shoot) and _line(room,point,target):
   if row.wait<=0.0:
    if point!=target:row.angle=point.direction_to(target)
    row.ranged=may_shoot and d>melee_reach
    row.charge=Balance.AXE_WINDUP if row.ranged and actor.kind=="lumberjack" else float(cfg.windup) if _shots!=null else maxf(.45,float(cfg.windup))
    row.attack=row.charge
   continue
  _approach(room,row,id,target,step)
 if not is_instance_valid(room):return
 room.queue_redraw()
 # Generic rooms render the floor-local sprites on a private CanvasItem.
 if not _household and is_instance_valid(room.layer):room.layer.queue_redraw()

func draw(canvas:CanvasItem,basis:=Transform2D.IDENTITY)->void:
 canvas.draw_set_transform_matrix(basis)
 for mark:Dictionary in _marks:
  canvas.draw_arc(mark.point,2.+(1.-float(mark.life)/.15)*6.0,0.,TAU,10,Color(1.0,.73,.45,float(mark.life)/.15),1.5,true)
 var rows:Array=_inside.values()
 rows.sort_custom(func(a,b):return a.point.y<b.point.y)
 for row:Dictionary in rows:
  var actor=row.actor.get_ref()
  if not _live(actor):continue
  var point:Vector2=row.point
  canvas.draw_set_transform_matrix(basis)
  canvas.draw_circle(point+Vector2(3.0,6.0),11.5,Color("#10141690"))
  if row.attack>0.0 and not row.ranged:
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
