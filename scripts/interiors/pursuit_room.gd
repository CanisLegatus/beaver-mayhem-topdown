extends RefCounted
const Octants=preload("res://scripts/visual/octant_art.gd")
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
const Motion=preload("res://scripts/strategy/war_balance.gd")
const DEVICE_ART={"turret":"turret_base","guard":"guard_drone","electric":"electric_drone"}
const ROOM_DEVICE_CAP:=3

var _room:WeakRef
var _household:=false
var _damage:Callable
var _inside:Dictionary={}
var _shots:WeakRef
var _scale:=1.0
var _marks:Array[Dictionary]=[]
var _clock:=0.0
var _devices:Dictionary={}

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
  "wait":GREETING_SECONDS,"attack":0.0,"ranged":false,"flash":0.0,"route":PackedVector2Array(),"retry":0.0,"moving":false,"octants":Octants.new(),"octant_prev":point,"dash":0.0,"dash_dir":Vector2.ZERO,"probe":0.0,"charge_phase":0,"charge_left":0.0}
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
  for id in _devices:
   var device:Dictionary=_devices[id]
   var cross:=_circle_fraction(a,b,device.point,17.0/_scale)
   if cross<t:
    t=cross;hit={"position":a.lerp(b,t),"device_id":id}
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
 if hit.has("device_id") and _devices.has(hit.device_id):
  var device:Dictionary=_devices[hit.device_id]
  var amount:int=shot.damage_override if shot.damage_override>0 else Balance.SHOT_DAMAGE[shot.kind]
  device.hp-=int(amount*(1.0+room.game.damage_level*.25))
  if device.hp<=0:_devices.erase(hit.device_id)
 if hit.has("resident"):
  var amount:int=shot.damage_override if shot.damage_override>0 else Balance.SHOT_DAMAGE[shot.kind]
  room.game.hit_indoor_civilian(str(hit.resident),int(amount*(1.0+room.game.damage_level*.25)),shot.faction)
  room._refresh_people()
 if hit.has("actor_id") and _inside.has(hit.actor_id):
  var row:Dictionary=_inside[hit.actor_id]
  row.attack=0.0;row.wait=maxf(.32,float(row.wait));row.flash=.20
  if row.charge_phase==2:row.charge_phase=3;row.charge_left=Balance.CHARGE_RECOVER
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
 _inside.clear();_devices.clear();_shots=null;_clock=0.0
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

func _dodge(room,row:Dictionary,id:int,actor,step:float)->bool:
 row.probe=maxf(0.0,float(row.probe)-step)
 if row.dash<=0.0 and actor.tactics.evade_clock<=0.0 and row.probe==0.0:
  row.probe=.08
  var holder=_shots.get_ref() if _shots!=null else null
  if is_instance_valid(holder):
   for shot in holder.get_children():
    if not shot.friendly or shot.spent or shot.kind!="log":continue
    var offset:Vector2=(row.point-shot.position)*_scale
    var ahead:=offset.dot(shot.direction)
    if ahead<20.0 or ahead>200.0 or absf(offset.cross(shot.direction))>32.0:continue
    var side:Vector2=shot.direction.orthogonal()*actor.tactics.side
    var distance:=float(Motion.UNIT_MOTION[actor.kind].dodge)*Balance.DASH_TIME/_scale
    for direction:Vector2 in [side,-side]:
     var end:Vector2=row.point+direction*distance
     if not _line(room,row.point,end) or not _separated(end,id) or end.distance_to(room.avatar)<MIN_SPACING:continue
     row.dash=Balance.DASH_TIME;row.dash_dir=direction;row.attack=0.0
     actor.tactics.evade_clock=Balance.EVADE_COOLDOWN+actor.tactics.rng.randf()
     break
    if row.dash>0.0:break
 if row.dash<=0.0:return false
 var next:Vector2=row.point+Vector2(row.dash_dir)*float(Motion.UNIT_MOTION[actor.kind].dodge)*minf(step,float(row.dash))/_scale
 row.dash=maxf(0.0,float(row.dash)-step)
 if _line(room,row.point,next) and _separated(next,id) and next.distance_to(room.avatar)>=MIN_SPACING:
  row.point=next;row.moving=true
 else:row.dash=0.0
 return true

func _charge(room,row:Dictionary,id:int,actor,target:Vector2,step:float)->bool:
 if actor.kind!="lumberjack" or actor.strategic_id=="":return false
 actor.charge_clock=maxf(0.0,float(actor.charge_clock)-step)
 var point:Vector2=row.point
 if row.charge_phase==0:
  var distance:=point.distance_to(target)*_scale
  if actor.charge_clock>0.0 or row.attack>0.0 or distance<=100.0 or distance>=330.0 or not _line(room,point,target):return false
  row.charge_phase=1;row.charge_left=Balance.CHARGE_WINDUP
  row.angle=point.direction_to(target)
  room.game.sound.play_sfx("charge")
  return true
 row.charge_left=maxf(0.0,float(row.charge_left)-step)
 match int(row.charge_phase):
  1:
   if row.charge_left<=0.0:row.charge_phase=2;row.charge_left=Balance.CHARGE_TIME
  2:
   var next:=point+Vector2(row.angle)*Balance.CHARGE_SPEED*step/_scale
   if not _line(room,point,next) or not _separated(next,id):row.charge_left=0.0
   else:
    var contact:=Geometry2D.get_closest_point_to_segment(target,point,next)
    if contact.distance_to(target)*_scale<42.0 and _line(room,point,target):
     row.charge_left=0.0
     if _damage.is_valid():_damage.call(actor,Balance.ENEMIES.lumberjack.melee)
    else:row.point=next;row.moving=true
   if row.charge_left<=0.0:row.charge_phase=3;row.charge_left=Balance.CHARGE_RECOVER
  3:
   if row.charge_left<=0.0:row.charge_phase=0;actor.charge_clock=Balance.CHARGE_COOLDOWN
 return true

func _deploy(room,row:Dictionary,id:int,actor,target:Vector2)->bool:
 if _shots==null or actor.kind!="engineer" or actor.abilities.turret_clock>0.0 or actor.abilities.deployed() or _devices.has(id) or _devices.size()>=ROOM_DEVICE_CAP:return false
 var kind:String=actor.abilities.engineer_device_kind()
 var point:Vector2=row.point
 if kind=="turret":
  var side:=point.direction_to(target).orthogonal()*26.0
  var found:=false
  for candidate:Vector2 in [point+side,point-side]:
   if candidate.distance_to(target)<MIN_SPACING or not _separated(candidate,id) or not _line(room,point,candidate) or not _line(room,candidate,target):continue
   point=candidate;found=true;break
  if not found:actor.abilities.turret_clock=1.0;return false
 _devices[id]={"kind":kind,"point":point,"clock":1.4,"age":0.0,"hp":48 if kind=="turret" else 24,
  "target":Vector2.INF,"wind":0.0}
 actor.abilities.drone_type+=1;actor.abilities.turret_clock=Balance.TURRET_COOLDOWN
 row.wait=maxf(float(row.wait),.35);row.flash=.12
 room.game.sound.play_sfx("deploy")
 return true

func _advance_devices(room,target:Vector2,step:float)->void:
 for id in _devices.keys():
  var row:Dictionary=_inside.get(id,{})
  var actor=row.actor.get_ref() if not row.is_empty() else null
  if not _live(actor):_devices.erase(id);continue
  var device:Dictionary=_devices[id]
  device.age+=step;device.clock-=step
  var point:Vector2=device.point
  if device.kind=="turret":
   if device.wind>0.0:
    device.wind=maxf(0.0,float(device.wind)-step)
    if device.wind<=0.0:
     var impact:Vector2=device.target
     device.target=Vector2.INF
     if impact.distance_to(target)*_scale<38.0 and _line(room,point,impact) and _line(room,impact,target) and _damage.is_valid():
      _damage.call(actor,10)
      if _room==null:return
   elif device.clock<=0.0 and point.distance_to(target)*_scale<Balance.TURRET_RANGE and _line(room,point,target):
    device.target=target;device.wind=1.1;device.clock=2.7
    room.game.sound.play_sfx("turret")
   continue
  if device.age>9.0:_devices.erase(id);continue
  if device.kind=="guard":
   for ally_id in _inside:
    if ally_id==id:continue
    var ally:Dictionary=_inside[ally_id]
    var recipient=ally.actor.get_ref()
    if not _live(recipient) or recipient.faction!=actor.faction or recipient.shield_time>0.0 or not _line(room,point,ally.point):continue
    var next:=point.move_toward(ally.point,210.0*step/_scale)
    device.point=next
    if next.distance_to(ally.point)*_scale<24.0:
     recipient.shield_time=6.0;_devices.erase(id);room.game.sound.play_sfx("shield")
    break
   continue
  if not _line(room,point,target):continue
  if point.distance_to(target)*_scale>58.0:
   device.point=point.move_toward(target,190.0*step/_scale)
  elif device.clock<=0.0 and _damage.is_valid():
   device.clock=1.5
   room.game.sound.play_sfx("electric")
   _damage.call(actor,5)
   if _room==null:return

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
 _advance_devices(room,target,step)
 if _room==null:return
 for id in _inside.keys():
  var row:Dictionary=_inside.get(id,{})
  if row.is_empty():return # a lethal callback may synchronously close the room
  var actor=row.actor.get_ref()
  if not _live(actor):
   _inside.erase(id);continue
  var point:Vector2=row.point
  row.octants.advance((point-Vector2(row.octant_prev))*_scale,step,row.angle,row.attack>0.,Octants.stride_for(str(actor.kind),Proportions.target_extent(str(actor.kind))))
  row.octant_prev=point
  row.retry=maxf(0.0,float(row.retry)-step)
  row.flash=maxf(0.0,float(row.flash)-step)
  row.moving=false
  row.wait=maxf(0.0,float(row.wait)-step)
  actor.abilities.tick(step)
  actor.tactics.tick(step)
  actor.shield_time=maxf(0.0,float(actor.shield_time)-step)
  if row.charge_phase==0 and _dodge(room,row,id,actor,step):continue
  if _charge(room,row,id,actor,target,step):continue
  if row.attack>0.0:
   row.attack=maxf(0.0,float(row.attack)-step)
   if row.attack<=0.0:
    row.wait=row.recovery
    if row.ranged:
     var angles:Array=actor.abilities.engineer_angles() if actor.kind=="engineer" and not _devices.has(id) else [0.0]
     var fired:=false
     for angle:float in angles:
      var shot:=launch(Vector2(row.angle).rotated(angle),RANGED[str(actor.kind)],false,actor,point)
      if shot==null:continue
      fired=true
      if angles.size()>1:shot.damage_override=Balance.BLUEPRINT_FAN_DAMAGE
     if not fired:row.wait=.16
     else:
      row.flash=.15
      if angles.size()>1:actor.abilities.commit_fan()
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
    if _deploy(room,row,id,actor,target):continue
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
 var room=_room.get_ref() if _room!=null else null
 if is_instance_valid(room):
  for device:Dictionary in _devices.values():
   var art:Texture2D=room.game.assets.get_texture(DEVICE_ART[device.kind])
   var width:=56.0/_scale
   var point:Vector2=device.point
   if art!=null:canvas.draw_texture_rect(art,Rect2(point-Vector2.ONE*width*.5,Vector2.ONE*width),false)
   if device.wind>0.0:
    var radius:=38.0/_scale
    canvas.draw_circle(device.target,radius,Color(1.0,.48,.18,.17))
    canvas.draw_arc(device.target,radius,0.,TAU,20,Color(1.0,.63,.24,.8),2.0,true)
 var rows:Array=_inside.values()
 rows.sort_custom(func(a,b):return a.point.y<b.point.y)
 for row:Dictionary in rows:
  var actor=row.actor.get_ref()
  if not _live(actor):continue
  var point:Vector2=row.point
  canvas.draw_set_transform_matrix(basis)
  canvas.draw_circle(point+Vector2(3.0,6.0),11.5,Color("#10141690"))
  if row.charge_phase==1:
   canvas.draw_line(point,point+Vector2(row.angle)*70.0,Color(1.0,.48,.18,.7),2.0,true)
  if actor.shield_time>0.0:canvas.draw_arc(point,15.0,0.,TAU,20,Color(.48,.88,1.0,.65),2.0,true)
  if row.attack>0.0 and not row.ranged:
   var progress:=1.0-clampf(float(row.attack)/float(row.charge),0.0,1.0)
   var direction:Vector2=row.angle
   var angle:=direction.angle()
   canvas.draw_arc(point,SWING_RANGE,angle-PI/3.0,angle+PI/3.0,16,Color(STAB_COLOR,.5+progress*.5),2.0,true)
   canvas.draw_line(point+direction*9.0,point+direction*lerpf(9.0,SWING_RANGE,progress),Color(STAB_COLOR,.36),2.0,true)
  if Octants.animated(str(actor.kind)):
   var painter= row.octants
   var extent:=Proportions.target_extent(str(actor.kind))/2.0
   var art:=Octants.texture(str(actor.kind),painter.bearing,painter.frame_for(str(actor.kind)))
   var size:=Vector2.ONE*Octants.CELL*extent/Octants.CONTENT
   canvas.draw_set_transform_matrix(basis*Transform2D(0.,Vector2(-1. if painter.bearing>4 else 1.,1.),0.,point))
   canvas.draw_texture_rect(art,Rect2(-size*.5,size),false,Color(1.4,.75,.6) if row.flash>0.0 else Color.WHITE)
   continue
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
