extends RefCounted

const Contact=preload("res://scripts/combat/contact.gd")
const STAGING_RADIUS=105.0
const SLOT_REFRESH_SECONDS=.38
const DODGE_SPEED=310.0
const DODGE_TIME=.19
var evade_left=0.0
var evade_cooldown=0.0
var evade_direction=Vector2.ZERO
var threat_delay=0.0

func tick(actor,dt:float)->bool:
 evade_cooldown=maxf(0,evade_cooldown-dt)
 threat_delay=maxf(0,threat_delay-dt)
 if evade_left<=0:return false
 evade_left=maxf(0,evade_left-dt)
 actor.velocity=evade_direction*DODGE_SPEED
 actor.state="PackEvade"
 return true

func evade(actor)->bool:
 if evade_cooldown>0 or threat_delay>0:return false
 threat_delay=.13
 var game=actor.game
 var state=game.strategy.state
 for shot in game.nearby_projectiles(actor.position):
  if not is_instance_valid(shot) or shot.spent or shot.speed<130:continue
  var enemy=shot.faction=="player" if shot.friendly else state.hostile(actor.faction,shot.faction)
  if not enemy:continue
  var incoming:Vector2=shot.direction
  var relative:Vector2=actor.position-shot.position
  var seconds:float=relative.dot(incoming)/shot.speed
  if seconds<.055 or seconds>.28 or absf(relative.cross(incoming))>actor.hurt_radius+4:continue
  if not Contact.clear(game,shot.position,actor.position):continue
  var side=1.0 if posmod(actor.get_instance_id(),2)==0 else -1.0
  for turn in [side,-side]:
   var direction=incoming.orthogonal()*turn
   var landing:Vector2=actor.position+direction*DODGE_SPEED*DODGE_TIME
   if not game.level.loaded.has(Vector2i(landing/800)) or game.level.blocked(landing,actor.body_radius):continue
   if not state.security.may_move_actor(actor,landing) or not Contact.clear(game,actor.position,landing):continue
   evade_left=DODGE_TIME
   evade_cooldown=2.5+float(posmod(actor.get_instance_id(),7))*.12
   evade_direction=direction
   return tick(actor,0)
 return false

func slot(actor,target)->Vector2:
 # Use simulation time so headless combat and fast physics runs see the same formation.
 var frame=Engine.get_physics_frames()
 var cached:Dictionary=target.get_meta("outcast_slots",{})
 if not cached.is_empty() and frame<int(cached.until):
  return cached.directions.get(actor.get_instance_id(),Vector2.ZERO)
 var members=[actor]
 for member in actor.game.nearby_combatants(target.position,420):
  if member==actor or not is_instance_valid(member) or member.dead or member.kind!="outcast":continue
  if member.combat_target!=target or member.position.distance_squared_to(target.position)>420.0*420.0:continue
  members.append(member)
 var directions:Dictionary=cached.get("directions",{})
 var anchor:float=cached.get("anchor",(actor.position-target.position).angle())
 if directions.size()==members.size() and members.all(func(member):return directions.has(member.get_instance_id())):
  cached.until=frame+roundi(SLOT_REFRESH_SECONDS*Engine.physics_ticks_per_second)
  return directions.get(actor.get_instance_id(),Vector2.ZERO)
 directions={}
 if members.size()==1:anchor=(actor.position-target.position).angle()
 if members.size()>1:
  members.sort_custom(func(a,b):
   var angle_a=fposmod((a.position-target.position).angle()-anchor,TAU)
   var angle_b=fposmod((b.position-target.position).angle()-anchor,TAU)
   return angle_a<angle_b if not is_equal_approx(angle_a,angle_b) else a.get_instance_id()<b.get_instance_id()
  )
  for index in range(members.size()):
   directions[members[index].get_instance_id()]=Vector2.from_angle(anchor+TAU*index/members.size())
 target.set_meta("outcast_slots",{"until":frame+roundi(SLOT_REFRESH_SECONDS*Engine.physics_ticks_per_second),"anchor":anchor,"directions":directions})
 return directions.get(actor.get_instance_id(),Vector2.ZERO)
