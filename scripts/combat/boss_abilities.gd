extends RefCounted
const COOLDOWNS={"fireball":3.25,"seismic":6.5,"burrow":8.4,"giant_axe":3.0,"depression":7.5,"repentance":8.7}
const HEAVY_WINDUP=.72
const SHOT_WINDUP=.46
var actor
var cooldowns={}
var pending=""
var windup=0.0
var burrow_time=0.0
var burrow_target=Vector2.ZERO
var sequence=0
func setup(a):actor=a
func snapshot():return {"cooldowns":cooldowns.duplicate(),"pending":pending,"windup":windup,"burrow_time":burrow_time,"burrow_target":burrow_target,"sequence":sequence}
func restore(data):
 cooldowns=data.get("cooldowns",{});pending=data.get("pending","");windup=data.get("windup",0.0);burrow_time=data.get("burrow_time",0.0);burrow_target=data.get("burrow_target",Vector2.ZERO);sequence=data.get("sequence",0)
func update(dt)->bool:
 for key in cooldowns:cooldowns[key]=maxf(0,cooldowns[key]-dt)
 var a=actor;var g=a.game
 if burrow_time>0:
  burrow_time=maxf(0,burrow_time-dt);a.state="Burrow";a.visual.modulate.a=0.0;a.collision_layer=0
  if int((1.2-burrow_time)*8)!=int((1.2-burrow_time-dt)*8):g.fields.spawn("burrow_fx",a.position,a)
  var next=a.position.move_toward(burrow_target,570*dt)
  if not g.level.blocked(next,35) and g.strategy.state.security.may_chase(a.faction,next,a.operation_id):a.position=next
  a.velocity=Vector2.ZERO
  if burrow_time<=0:
   a.visual.modulate.a=1;a.collision_layer=4;var field=g.fields.spawn("seismic",a.position,a)
   if field:field.radius=95;field.delay=.5;field.lifetime=1.1
  return true
 if pending!="":
  a.velocity=a.attack_direction*34.0 if pending in ["fireball","giant_axe"] else Vector2.ZERO;a.state="BossWindup";windup-=dt
  if windup<=0:execute()
  return true
 if not is_instance_valid(a.combat_target) or a.combat_target.dead:return false
 var choices=["fireball","seismic","burrow"] if a.kind=="elder" else ["giant_axe","depression","repentance"]
 for offset in range(3):
  var name=choices[(sequence+offset)%3]
  if cooldowns.get(name,1.0)>0:
   if not cooldowns.has(name):cooldowns[name]=1.0
   continue
  if name in ["seismic","depression"] and a.position.distance_to(a.combat_target.position)>320:continue
  pending=name;windup=HEAVY_WINDUP if name in ["seismic","repentance","burrow"] else SHOT_WINDUP;sequence+=1
  a.attack_direction=(a.combat_target.position-a.position).normalized();a.state="BossWindup";a.velocity=Vector2.ZERO
  return true
 return false
func execute():
 var a=actor;var g=a.game;var name=pending;pending="";cooldowns[name]=COOLDOWNS[name]
 var target=a.combat_target
 if not is_instance_valid(target) or target.dead:return
 match name:
  "fireball","giant_axe":
   if not g.line_clear(a.position,a.position+a.attack_direction*52):return
   var f=g.fields.spawn(name,a.position+a.attack_direction*52,a)
   if f:f.direction=a.attack_direction
  "seismic","depression":g.fields.spawn(name,a.position,a)
  "burrow":
   burrow_target=target.position-target.body_direction*110 if target.get("body_direction")!=null else target.position-Vector2(0,110)
   if g.level.blocked(burrow_target,35):burrow_target=target.position
   burrow_time=1.2;g.fields.spawn("burrow_fx",a.position,a)
  "repentance":
   for i in range(10):
    var dir=Vector2.from_angle(i*TAU/10+a.age*.3)
    if not g.line_clear(a.position,a.position+dir*49):continue
    var f=g.fields.spawn("repentance",a.position+dir*49,a)
    if f:f.direction=dir
