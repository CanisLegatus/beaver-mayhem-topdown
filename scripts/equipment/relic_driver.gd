extends Node
## A player-owned effect controller. Never inserts non-projectiles in a shots bucket.
const Core=preload("res://scripts/equipment/relic_field.gd")
const Painter=preload("res://scripts/equipment/relic_paint.gd")
var core:=Core.new()
var actor
var g
var room
var paint:Node2D
var domain_id:=-1
var recent:Array=[]
var circle:=CircleShape2D.new()
var query:=PhysicsShapeQueryParameters2D.new()

static func for_player(owner_actor):
 var driver=owner_actor.get_node_or_null("FieldRelics")
 if driver==null:
  driver=new();driver.process_mode=Node.PROCESS_MODE_ALWAYS;driver.name="FieldRelics";driver.actor=owner_actor;driver.g=owner_actor.game
  owner_actor.add_child(driver)
 return driver

func _ready():
 query.shape=circle;query.collide_with_bodies=true;query.collide_with_areas=true
 query.collision_mask=4|64
 set_physics_process(false)

func _exit_tree():
 if is_instance_valid(paint):paint.queue_free()

func _sync()->bool:
 if not is_instance_valid(actor) or actor.dead:return false
 var r=g.indoor_field_room()
 if not is_instance_valid(r) and g.mode!="playing":return false
 var id:int=r.get_instance_id() if is_instance_valid(r) else 0
 if id!=domain_id:
  core.reset();recent.clear()
  if is_instance_valid(paint):paint.queue_free()
  paint=null;domain_id=id
 room=r
 return true

func cast(id:String,dir:Vector2)->bool:
 if not _sync():return false
 if is_instance_valid(room) and not is_instance_valid(g.indoor_room_shots):return false
 if not core.cast(id,dir,self):return false
 if not is_instance_valid(paint):
  paint=Painter.new();paint.driver=self
  if is_instance_valid(room):
   g.indoor_room_shots.get_parent().add_child(paint)
  else:g.world.add_child(paint)
  paint.z_index=8
 _align()
 paint.queue_redraw()
 set_physics_process(true)
 if not is_instance_valid(room) and is_instance_valid(g.strategy):
  g.strategy.state.streets.gunfire(actor.position,actor.faction)
  if is_instance_valid(g.strategy.local_crowd):g.strategy.local_crowd.hear_shot(actor.position)
 g.sound.play_sfx("shot")
 return true

func adjust_recovery(id:String,rate_step:float,level:int,exhaustion:float)->float:
 var delay:=float(core.GAP.get(id,0.4))*maxf(1.0,exhaustion)/maxf(1.0,1.0+rate_step*level)
 core.ready_at[id]=core.clock+delay
 return delay

func _align():
 if is_instance_valid(room) and is_instance_valid(g.indoor_room_shots):
  paint.transform=g.indoor_room_shots.transform*Transform2D(0.0,Vector2.ONE/float(room.WORLD_PER_UNIT),0.0,Vector2.ZERO)
 else:paint.transform=Transform2D.IDENTITY

func _physics_process(dt):
 if get_tree().paused:return
 if not _sync():
  core.reset();recent.clear();domain_id=-1
  if is_instance_valid(paint):paint.hide();paint.queue_free();paint=null
  set_physics_process(false);return
 if not is_instance_valid(paint):set_physics_process(false);return
 if not is_instance_valid(room) and not g.simulating():return
 core.step(dt,self)
 for i in range(recent.size()-1,-1,-1):
  recent[i].left-=dt
  if recent[i].left<=0:recent.remove_at(i)
 _align();paint.queue_redraw()
 if core.active.is_empty() and core.marks.is_empty() and core.anchor==null and core.heat<=0 and recent.is_empty():
  var latest:=0.0
  for v in core.ready_at.values():latest=maxf(latest,float(v))
  if latest<=core.clock:set_physics_process(false)

func origin()->Vector2:
 return Vector2(room.avatar)*float(room.WORLD_PER_UNIT) if is_instance_valid(room) else Vector2(actor.global_position)

func targets(o:Vector2,r:float)->Array:
 var out:Array=[]
 if is_instance_valid(room):
  var enc=g.indoor_encounter
  if enc==null:return out
  var factor:=float(room.WORLD_PER_UNIT)
  for row in enc._inside.values():
   var pawn=row.actor.get_ref()
   if is_instance_valid(pawn) and enc._live(pawn) and pawn.targetable():
    var at:Vector2=row.point*factor
    if at.distance_to(o)<=r+30:out.append({"obj":pawn,"at":at,"key":pawn.get_instance_id(),"radius":pawn.hurt_radius})
  if g.mode=="building":
   for id in room.person_slots:
    if not g.indoor_civilian_targetable(id):continue
    var at:Vector2=room._centre(room.plan.anchors[room.person_slots[id]])*factor
    if at.distance_to(o)<=r+25:out.append({"person":id,"at":at,"key":id,"radius":22.0})
 else:
  circle.radius=maxf(r,1);query.transform=Transform2D(0,o)
  var seen:Dictionary={}
  for row in g.physics_space().intersect_shape(query,96):
   var pawn=row.collider
   for meta in ["hurt_owner","civilian","field_object"]:
    if pawn.has_meta(meta):pawn=pawn.get_meta(meta);break
   if not is_instance_valid(pawn) or pawn==actor or pawn.is_queued_for_deletion() or not pawn.has_method("damage"):continue
   if pawn.has_method("targetable") and not pawn.targetable():continue
   var token:int=pawn.get_instance_id()
   if seen.has(token):continue
   seen[token]=true
   var rad=pawn.get("hurt_radius")
   out.append({"obj":pawn,"at":pawn.global_position,"key":token,"radius":float(rad) if rad!=null else 20.0})
 return out
func resolve_echo(token,at:Vector2):
 for candidate in targets(at,224):
  if candidate.key==token:return candidate
 return null
func key(t):return t.key
func where(t)->Vector2:return t.at
func radius(t)->float:return t.radius
func clear(a:Vector2,b:Vector2)->bool:
 if a.is_equal_approx(b):return true
 if is_instance_valid(room):
  var factor:=float(room.WORLD_PER_UNIT)
  return g.indoor_encounter._wall_fraction(room,a/factor,b/factor)>1.0
 return g.line_clear(a,b,true)
func clip(a:Vector2,b:Vector2)->Vector2:
 if a.is_equal_approx(b):return b
 if is_instance_valid(room):
  var factor:=float(room.WORLD_PER_UNIT)
  var t:float=g.indoor_encounter._wall_fraction(room,a/factor,b/factor)
  return a.lerp(b,clampf(t-.001,0,1)) if t<=1. else b
 var ray:=PhysicsRayQueryParameters2D.create(a,b,1)
 ray.hit_from_inside=true
 var result:Dictionary=g.physics_space().intersect_ray(ray)
 return result.get("position",b)

func pull(delta:Vector2)->bool:
 if is_instance_valid(room):
  var dest:Vector2=Vector2(room.avatar)+delta/float(room.WORLD_PER_UNIT)
  if not g.indoor_encounter._walkable(room,dest):return false
  room.avatar=dest;room.queue_redraw();return true
 return actor.move_and_collide(delta)==null

func hit(t,base:int,impulse:Vector2)->bool:
 var dmg:=maxi(1,roundi(base*(1.0+float(g.damage_level)*.25)))
 if t.has("person"):
  var row:Dictionary=g.hit_indoor_civilian(t.person,dmg,"player")
  if row.get("accepted",false):room._refresh_people();return true
  return false
 var pawn=t.obj
 if not is_instance_valid(pawn) or pawn.is_queued_for_deletion():return false
 if pawn.has_method("targetable") and not pawn.targetable():return false
 if not is_instance_valid(room) and is_instance_valid(g.strategy) and not g.strategy.state.security.permits_hit("player",actor.position,actor.operation_id,pawn,""):return false
 if pawn.has_method("can_take_hit") and not pawn.can_take_hit(dmg):return false
 if pawn.has_method("record_attacker"):pawn.record_attacker("player")
 pawn.damage(dmg)
 if not impulse.is_zero_approx() and is_instance_valid(pawn):
  if not is_instance_valid(room) and pawn.has_method("receive_impulse"):pawn.receive_impulse(impulse)
  elif is_instance_valid(room) and g.indoor_encounter._inside.has(t.key):
   var row:Dictionary=g.indoor_encounter._inside[t.key]
   var start:Vector2=row.point
   var to:=start+impulse*.12/float(room.WORLD_PER_UNIT)
   if g.indoor_encounter._line(room,start,to):row.point=to
   row.attack=0.;row.wait=maxf(.32,float(row.wait));row.flash=.2
 return true
func fx(kind:String,o:Vector2,v:Vector2,r:float,life:float):
 if recent.size()>=48:recent.pop_front()
 recent.append({"kind":kind,"o":o,"v":v,"r":r,"life":life,"left":life})

