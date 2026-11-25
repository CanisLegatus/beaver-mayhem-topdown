extends RefCounted
const B=preload("res://scripts/balance.gd")
var actor
var rng=RandomNumberGenerator.new()
var slot=0.0
var side=1.0
var evade_clock=1.0
var reflect_clock=0.0
var reflect_window=0.0
var dash=0.0
var dash_direction=Vector2.ZERO
var phase_clock=0.0
var position_clock=0.0
var chosen=Vector2.ZERO
var cover=Vector2.ZERO
var spacing=Vector2.ZERO
var spacing_clock=0.0
var threat_clock=0.0
func setup(a):
 actor=a;rng.seed=absi(int(a.position.x*31+a.position.y*17)+a.game.world_seed)
 slot=rng.randf()*TAU;side=1 if rng.randf()<.5 else -1
 evade_clock=rng.randf_range(.3,2.0)
func observe(dt):
 actor.perception_clock-=dt
 if actor.perception_clock>0:return
 actor.perception_clock=.12+rng.randf()*.04
 var rel=actor.game.player.position-actor.position
 var vision=actor.status.BLIND_VISION if actor.status.blind>0 else B.ENEMIES[actor.kind].vision
 var return_fire=actor.game.allows_visible_ranged_attack(actor,actor.game.player)
 var within=rel.length()<vision or return_fire
 var facing=actor.aim.dot(rel.normalized())>-.12 or rel.length()<100 or actor.alerted or return_fire
 actor.visible_target=within and facing and actor.game.line_clear(actor.position,actor.game.player.position)
 if actor.visible_target:
  actor.game.pursuit.alert(actor,actor.game.player.position)
func separation()->Vector2:
 if actor.age<spacing_clock:return spacing
 spacing_clock=actor.age+.15
 var result=Vector2.ZERO
 for ally in actor.game.nearby_combatants(actor.position,105.0):
  if not is_instance_valid(ally) or ally==actor or ally.dead:continue
  var rel=actor.position-ally.position
  if rel.length_squared()<8100 and rel.length_squared()>1:result+=rel.normalized()*(1-rel.length()/90)
 for field in actor.game.fields.get_children():
  if field.kind not in ["turret","guard","electric"] or field.is_queued_for_deletion():continue
  var rel=actor.position-field.position
  if rel.length_squared()<8100 and rel.length_squared()>1:result+=rel.normalized()*(1-rel.length()/90)
 spacing=result.limit_length(1.0)
 return spacing
func trajectory(from:Vector2,target:Vector2)->bool:
 var dir=(target-from).normalized()
 return actor.game.line_clear(from+dir*25,target)
func tick(dt):
 evade_clock=maxf(0,evade_clock-dt);reflect_clock=maxf(0,reflect_clock-dt);reflect_window=maxf(0,reflect_window-dt)
 dash=maxf(0,dash-dt)
 threat_clock-=dt
func react(dt)->bool:
 if actor.strategic_id=="":tick(dt)
 if dash>0:
  actor.velocity=dash_direction*preload("res://scripts/strategy/war_balance.gd").UNIT_MOTION[actor.kind].dodge;actor.state="Evade"
  return true
 if not actor.alerted or evade_clock>0:return false
 if threat_clock>0:return false
 threat_clock=.08
 for shot in actor.game.nearby_projectiles(actor.position):
  if not is_instance_valid(shot) or not shot.friendly or shot.kind!="log" or shot.spent:continue
  var rel=actor.position-shot.position
  var ahead=rel.dot(shot.direction)
  var miss=absf(rel.cross(shot.direction))
  if ahead<20 or ahead>200 or miss>32:continue
  evade_clock=(rng.randf_range(1.5,1.8) if actor.kind=="beaver" else B.EVADE_COOLDOWN+rng.randf())
  if actor.kind=="lumberjack" and reflect_clock<=0 and rng.randf()<B.REFLECT_CHANCE:
   reflect_window=.28;actor.fire_anim=.28;actor.state="Counter";return false
  dash_direction=shot.direction.orthogonal()*side
  if actor.game.level.blocked(actor.position+dash_direction*110,20):dash_direction=-dash_direction
  if actor.game.level.blocked(actor.position+dash_direction*110,20):return false
  dash=B.DASH_TIME;actor.velocity=dash_direction*preload("res://scripts/strategy/war_balance.gd").UNIT_MOTION[actor.kind].dodge;actor.state="Evade"
  actor.game.burst(actor.position,Color("85bdb7"),5)
  return true
 return false
func reflect(shot)->bool:
 if actor.kind!="lumberjack" or reflect_window<=0 or reflect_clock>0:return false
 reflect_window=0;reflect_clock=B.REFLECT_COOLDOWN
 shot.friendly=false;shot.reflected=true;shot.faction=actor.faction
 shot.direction=(actor.game.player.position-actor.position).normalized()
 shot.position=actor.position
 shot.source_rid=actor.get_rid()
 shot.source_actor=weakref(actor)
 shot.source_position=actor.position
 shot.operation_id=actor.operation_id
 shot.source_home=actor.operation_id.trim_prefix("patrol:") if actor.operation_id.begins_with("patrol:") else ""
 actor.fire_anim=.22
 actor.game.burst(actor.position+shot.direction*25,Color("77edff"),20)
 actor.game.sound.play_sfx("reflect")
 return true
func target(dt)->Vector2:
 phase_clock+=dt;position_clock-=dt
 if not actor.visible_target:
  if actor.position.distance_to(actor.last_seen)<75:
   var search=actor.last_seen+Vector2.from_angle(slot+phase_clock*.5)*170
   if not actor.game.level.blocked(search,22):return search
  return actor.last_seen
 if actor.kind=="musk":
  for field in actor.game.fields.get_children():
   if field.kind=="shield" and field.owner_actor==actor and field.age<field.lifetime-.5:return field.position
 var distance=actor.position.distance_to(actor.last_seen)
 if actor.kind=="lumberjack":
  slot+=dt*side*(.23+.1*sin(phase_clock+slot))
  var radius=235+sin(phase_clock*.6+slot)*45
  return actor.last_seen+Vector2.from_angle(slot)*radius
 if position_clock<=0:
  position_clock=1.0+rng.randf()*.5
  var best=-INF
  for i in range(8):
   var angle=slot+i*TAU/8
   var p=actor.last_seen+Vector2.from_angle(angle)*(300 if actor.kind=="engineer" else 390)
   if actor.game.level.blocked(p,24):continue
   var can_attack=trajectory(p,actor.last_seen)
   # Prefer a firing lane close to a real obstacle that can shelter a retreat.
   var shelter=Vector2.ZERO
   for j in range(4):
    var q=p+Vector2.from_angle(j*PI/2)*70
    if not actor.game.level.blocked(q,20) and not actor.game.line_clear(q,actor.last_seen):shelter=q;break
   var score=(210 if can_attack else -100)-p.distance_to(actor.position)*.35
   if shelter!=Vector2.ZERO:score+=55
   if score>best:best=score;chosen=p;cover=shelter
 if actor.cooldown>.65 and cover!=Vector2.ZERO and actor.stuck_time<1:return cover
 if distance<150:return actor.position+(actor.position-actor.last_seen).normalized()*140
 return chosen if chosen!=Vector2.ZERO else actor.last_seen
