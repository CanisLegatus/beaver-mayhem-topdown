extends RefCounted

const Balance=preload("res://scripts/balance.gd")
const Contact=preload("res://scripts/combat/contact.gd")
const Pack=preload("res://scripts/combat/outcast_pack.gd")
const CLAW_REACH=Balance.ENEMIES.outcast.range
const CLAW_ANGLE=.93
const CLAW_WINDUP=.23
const CLAW_RUN_SPEED=255.0
const CLAW_AIM_LOCK=.085
const CLAW_TURN_RATE=5.0
const CLAW_RECOVERY=Balance.ENEMIES.outcast.cooldown
const BOLT_WINDUP=Balance.ENEMIES.outcast_leader.windup
const BOLT_COOLDOWN=Balance.ENEMIES.outcast_leader.cooldown
const DISSOLVE=.32
const TRAP_WARNING=.92
const TRAP_RADIUS=93.0
const TRAP_DAMAGE=68
const TRAP_COOLDOWN=8.5
const TRAP_OFFSET=49.0
const REFORM=.35
const PHASE_SPEED=310.0
const PHASE_LIMIT=2.5

enum Phase { FREE, CLAW, BOLT, DISSOLVE, TRAP, REFORM }
var phase=Phase.FREE
var clock=0.0
var trap_at=Vector2.ZERO
var return_at=Vector2.ZERO
var ambush_cooldown=4.0
var phase_direction=Vector2.ZERO
var phase_origin=Vector2.ZERO
var phase_time=0.0
var pack=Pack.new()
var ground_probe=PhysicsShapeQueryParameters2D.new()
var ground_circle=CircleShape2D.new()

func hidden()->bool:return phase==Phase.TRAP
func phasing()->bool:return phase_time>0

func valid_ground(a,p:Vector2,padding:float)->bool:
 var g=a.game
 if not g.level.loaded.has(Vector2i(p/800)) or g.level.blocked(p,padding):return false
 ground_circle.radius=padding
 ground_probe.shape=ground_circle
 ground_probe.transform=Transform2D(0,p)
 ground_probe.collision_mask=1
 return a.get_world_2d().direct_space_state.intersect_shape(ground_probe,1).is_empty()

func prepare_trap(a,target)->bool:
 var facing=target.get("body_direction")
 if facing==null or facing.length_squared()<.01:facing=(a.position-target.position).normalized()
 if facing==Vector2.ZERO:facing=Vector2.DOWN
 for turn in [0.0,-.45,.45,-.9,.9]:
  var offset:Vector2=-facing.rotated(turn)
  var point:Vector2=target.position+offset*TRAP_OFFSET
  if not valid_ground(a,point,10) or not Contact.clear(a.game,target.position,point):continue
  for direction in [offset,offset.orthogonal(),-offset.orthogonal(),-offset]:
   var materialize:Vector2=point+direction*112.0
   if not valid_ground(a,materialize,a.body_radius+4) or not Contact.clear(a.game,point,materialize):continue
   trap_at=point
   return_at=materialize
   return true
 return false

func can_target(a,target)->bool:
 if not is_instance_valid(target) or target.dead or target==a:return false
 var strategy=a.game.strategy
 var hostile=strategy.state.hostile(a.faction,target.faction) or (target==a.game.player and strategy.state.security.hostile_faction(a.faction))
 if target==a.game.player and (strategy.territorial_opponent(a) or strategy.state.Outcasts.camp_hostile(strategy.state,strategy.soldier_records.get(a.strategic_id,{}),target.position)):hostile=true
 return hostile and strategy.state.security.permits_hit(a.faction,a.position,a.operation_id,target,strategy.battle.home_zone(a))

func attack_tick(a,dt:float)->bool:
 ambush_cooldown=maxf(0,ambush_cooldown-dt)
 if phasing():return true
 if a.kind=="outcast" and pack.tick(a,dt):return true
 if phase==Phase.FREE:return false
 var target=a.combat_target
 if phase==Phase.CLAW and is_instance_valid(target) and target==a.game.player:
  if clock>CLAW_AIM_LOCK and can_target(a,target):
   var toward:Vector2=target.position-a.position
   var turn=clampf(a.attack_direction.angle_to(toward),-CLAW_TURN_RATE*dt,CLAW_TURN_RATE*dt)
   a.attack_direction=a.attack_direction.rotated(turn)
  a.velocity=a.attack_direction*CLAW_RUN_SPEED
 else:a.velocity=Vector2.ZERO
 clock-=dt
 if a.flash>0 and phase in [Phase.CLAW,Phase.BOLT,Phase.DISSOLVE]:
  cancel(a)
  a.velocity=Vector2.ZERO
  a.cooldown=.35
  return true
 if clock>0:return true
 var g=a.game
 match phase:
  Phase.CLAW:
   if can_target(a,target):
    var damage=Balance.ENEMIES.outcast.damage if target==g.player else Balance.TROOP_OUTCAST_CLAW
    Contact.melee(a,target,damage,claw_range(target),CLAW_ANGLE)
   a.cooldown=CLAW_RECOVERY
   a.fire_anim=.17
   phase=Phase.FREE
  Phase.BOLT:
   if can_target(a,target):
    var shot=g.launch(a.position+a.attack_direction*27,a.attack_direction,"mist",false,a.faction,a,false)
    if shot:shot.target_actor=target
   a.cooldown=BOLT_COOLDOWN
   a.fire_anim=.18
   phase=Phase.FREE
  Phase.DISSOLVE:
   phase=Phase.TRAP
   clock=TRAP_WARNING
   a.collision_layer=0
   a.state="MistTrap"
   g.sound.play_sfx("shield")
  Phase.TRAP:
   for victim in [g.player]+g.nearby_combatants(trap_at,TRAP_RADIUS):
    if not can_target(a,victim) or victim.position.distance_squared_to(trap_at)>TRAP_RADIUS*TRAP_RADIUS:continue
    if Contact.clear(g,trap_at,victim.position):Contact.apply(a,victim,TRAP_DAMAGE)
   if valid_ground(a,return_at,a.body_radius+4):a.position=return_at
   else:
    for i in range(8):
     var alternate=trap_at+Vector2.from_angle(i*TAU/8)*112.0
     if valid_ground(a,alternate,a.body_radius+4) and Contact.clear(g,trap_at,alternate):a.position=alternate;break
   a.collision_layer=4
   a.state="MistReform"
   phase=Phase.REFORM
   clock=REFORM
   g.sound.play_sfx("explosion")
  Phase.REFORM:
   phase=Phase.FREE
   a.cooldown=.45
 return true

func choose(a,target,dt:float):
 var offset:Vector2=target.position-a.position
 var distance=offset.length()
 a.aim=offset.normalized()
 if a.kind=="outcast_leader":
  var clear:bool=Contact.clear(a.game,a.position,target.position)
  if a.flash<=0 and ambush_cooldown<=0 and distance<445 and clear and trap_available(a,target) and prepare_trap(a,target):
   phase=Phase.DISSOLVE;clock=DISSOLVE;ambush_cooldown=TRAP_COOLDOWN
   a.state="MistDissolve";a.velocity=Vector2.ZERO
   a.game.sound.play_sfx("charge")
  elif a.flash<=0 and a.cooldown<=0 and (distance<Balance.ENEMIES.outcast_leader.range or a.game.allows_visible_ranged_attack(a,target)) and clear:
   phase=Phase.BOLT;clock=BOLT_WINDUP
   a.attack_direction=(target.position+target_motion(target)*.28-a.position).normalized();a.state="MistBolt";a.velocity=Vector2.ZERO
   a.game.sound.play_sfx("windup")
  else:
   var side=1.0 if posmod(a.strategic_id.hash(),2)==0 else -1.0
   var approach=clampf((distance-255)/90,-1,1)
   var goal:Vector2=a.position+a.aim*180*approach+a.aim.orthogonal()*side*130
   if not clear:goal=target.position
   a.velocity=a.navigation.direction(a.game,a.position,goal,dt)*Balance.ENEMIES.outcast_leader.speed
   a.state="MistCircle"
  return
 if pack.evade(a):return
 var slot=pack.slot(a,target)
 var aligned=slot==Vector2.ZERO or slot.dot(-a.aim)>.83
 if aligned and a.flash<=0 and distance<=claw_range(target) and a.cooldown<=0 and Contact.clear(a.game,a.position,target.position):
  phase=Phase.CLAW;clock=CLAW_WINDUP
  a.state="ClawWindup";a.attack_direction=a.aim
  a.velocity=a.attack_direction*CLAW_RUN_SPEED if target==a.game.player else Vector2.ZERO
  a.game.sound.play_sfx("windup")
  return
 var goal:Vector2=target.position
 if not aligned:
  var radial:Vector2=-a.aim
  var turn=clampf(radial.angle_to(slot),-.68,.68)
  goal=target.position+radial.rotated(turn)*Pack.STAGING_RADIUS
 var steer:Vector2=(goal-a.position).normalized()
 if aligned and distance<=claw_range(target)-8:
  steer=Vector2.ZERO
 else:
  steer=(steer+a.tactics.separation()*.22).normalized()
 a.velocity=steer*Balance.ENEMIES.outcast.speed
 a.state="PackChase"

func claw_range(target)->float:
 var radius=target.get("hurt_radius")
 return CLAW_REACH+minf(14.0,float(radius)*.6) if radius!=null else CLAW_REACH

func target_motion(target)->Vector2:
 var movement=target.get("velocity")
 return movement.limit_length(260) if movement is Vector2 else Vector2.ZERO

func trap_available(a,target)->bool:
 for other in a.game.nearby_combatants(target.position,470):
  if other==a or not is_instance_valid(other) or other.dead or other.kind!="outcast_leader":continue
  if other.mist.phase in [Phase.DISSOLVE,Phase.TRAP] and other.mist.trap_at.distance_squared_to(target.position)<220.0*220.0:return false
 return true

func phase_movement(a,dt:float):
 if a.kind!="outcast":return
 var g=a.game
 if phase_time>0:
  if valid_ground(a,a.position,a.body_radius):
   phase_time=0
   a.collision_mask=1|2
   a.collision_layer=4
   return
  phase_time+=dt
  var next:Vector2=a.position+phase_direction*PHASE_SPEED*dt
  var world=Rect2(Vector2.ZERO,Vector2.ONE*g.level.model.world_size()).grow(-a.body_radius)
  if phase_time>=PHASE_LIMIT or not world.has_point(next) or not g.level.loaded.has(Vector2i(next/800)) or g.level.river_blocked(next,a.body_radius) or not g.strategy.state.security.may_move_actor(a,next):
   a.position=phase_origin
   a.collision_mask=1|2
   a.collision_layer=4
   a.velocity=Vector2.ZERO
   phase_time=0
   return
  a.velocity=phase_direction*PHASE_SPEED
 elif a.state=="PackChase" and a.is_on_wall() and a.velocity.length_squared()>100 and valid_ground(a,a.position,2):
  phase_origin=a.position
  phase_direction=a.velocity.normalized()
  phase_time=dt
  a.collision_mask=2
  a.collision_layer=0
  g.sound.play_sfx("phase",a.position)
  a.velocity=phase_direction*PHASE_SPEED

func cancel(a):
 phase=Phase.FREE
 clock=0
 if not a.dead:a.collision_layer=4

func draw_effects(a):
 match phase:
  Phase.CLAW:
   var angle:float=a.attack_direction.angle()
   a.draw_arc(Vector2.ZERO,CLAW_REACH,angle-CLAW_ANGLE,angle+CLAW_ANGLE,16,Color("94f3df"),2,true)
  Phase.TRAP:
   var center:Vector2=trap_at-a.position
   var progress=1.0-clampf(clock/TRAP_WARNING,0,1)
   draw_texture(a,"fx_mist_trap",center,TRAP_RADIUS*2,.48+progress*.47)
   a.draw_arc(center,TRAP_RADIUS,0,TAU,40,Color(.48,1,.9,.8),2.5,true)
   a.draw_arc(center,TRAP_RADIUS-5,-PI/2,-PI/2+TAU*progress,32,Color("fff0bf"),3,true)
  Phase.REFORM:
   draw_texture(a,"fx_mist_blast",trap_at-a.position,TRAP_RADIUS*(1.7+.5*(1-clock/REFORM)),clampf(clock/REFORM,0,1))
 if phasing():draw_texture(a,"fx_blind",-phase_direction*26,88,.45)

func draw_texture(a,name:String,center:Vector2,size:float,alpha:float):
 var tex=a.game.assets.get_texture(name)
 if tex:a.draw_texture_rect(tex,Rect2(center-Vector2.ONE*size*.5,Vector2.ONE*size),false,Color(1,1,1,alpha))

func snapshot()->Dictionary:
 return {"ambush":ambush_cooldown,"phase":phase,"clock":clock,"trap":trap_at,"return":return_at,"phase_time":phase_time,"phase_direction":phase_direction,"phase_origin":phase_origin,"evade_left":pack.evade_left,"evade_direction":pack.evade_direction,"evade_cooldown":pack.evade_cooldown}

func restore(data:Dictionary):
 ambush_cooldown=data.get("ambush",4.0)
 phase=data.get("phase",Phase.FREE)
 clock=data.get("clock",0.0)
 trap_at=data.get("trap",Vector2.ZERO)
 return_at=data.get("return",Vector2.ZERO)
 phase_time=data.get("phase_time",0.0)
 phase_direction=data.get("phase_direction",Vector2.ZERO)
 phase_origin=data.get("phase_origin",Vector2.ZERO)
 pack.evade_left=data.get("evade_left",0.0)
 pack.evade_direction=data.get("evade_direction",Vector2.ZERO)
 pack.evade_cooldown=data.get("evade_cooldown",0.0)
