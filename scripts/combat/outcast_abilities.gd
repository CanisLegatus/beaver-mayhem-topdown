extends RefCounted

const Balance=preload("res://scripts/balance.gd")
const Contact=preload("res://scripts/combat/contact.gd")
const CLAW_REACH=46.0
const CLAW_ANGLE=.93
const CLAW_WINDUP=.23
const CLAW_RECOVERY=.57
const BOLT_WINDUP=.38
const BOLT_COOLDOWN=1.65
const DISSOLVE=.38
const TRAP_WARNING=.92
const TRAP_RADIUS=93.0
const TRAP_DAMAGE=68
const TRAP_COOLDOWN=10.0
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
var pack_clock=0.0
var pack_offset=Vector2.ZERO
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
 return hostile and strategy.state.security.permits_hit(a.faction,a.position,a.operation_id,target,strategy.battle.home_zone(a))

func attack_tick(a,dt:float)->bool:
 ambush_cooldown=maxf(0,ambush_cooldown-dt)
 if phase==Phase.FREE:return false
 a.velocity=Vector2.ZERO
 clock-=dt
 var target=a.combat_target
 if a.flash>0 and phase in [Phase.CLAW,Phase.BOLT,Phase.DISSOLVE]:
  cancel(a)
  a.cooldown=.35
  return true
 if clock>0:return true
 var g=a.game
 match phase:
  Phase.CLAW:
   if can_target(a,target):Contact.melee(a,target,Balance.ENEMIES.outcast.damage,CLAW_REACH,CLAW_ANGLE)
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
  if a.flash<=0 and ambush_cooldown<=0 and distance<430 and clear and prepare_trap(a,target):
   phase=Phase.DISSOLVE;clock=DISSOLVE;ambush_cooldown=TRAP_COOLDOWN
   a.state="MistDissolve";a.velocity=Vector2.ZERO
   a.game.sound.play_sfx("charge")
  elif a.flash<=0 and a.cooldown<=0 and distance<460 and clear:
   phase=Phase.BOLT;clock=BOLT_WINDUP
   a.attack_direction=a.aim;a.state="MistBolt";a.velocity=Vector2.ZERO
   a.game.sound.play_sfx("windup")
  else:
   var side=1.0 if posmod(a.strategic_id.hash(),2)==0 else -1.0
   var approach=clampf((distance-255)/90,-1,1)
   var goal:Vector2=a.position+a.aim*180*approach+a.aim.orthogonal()*side*130
   if not clear:goal=target.position
   a.velocity=a.navigation.direction(a.game,a.position,goal,dt)*Balance.ENEMIES.outcast_leader.speed
   a.state="MistCircle"
  return
 if a.flash<=0 and distance<=CLAW_REACH and a.cooldown<=0 and Contact.clear(a.game,a.position,target.position):
  phase=Phase.CLAW;clock=CLAW_WINDUP
  a.state="ClawWindup";a.attack_direction=a.aim;a.velocity=Vector2.ZERO
  a.game.sound.play_sfx("windup")
 else:
  pack_clock-=dt
  if pack_clock<=0:
   pack_clock=.24
   pack_offset=a.tactics.separation()*67.0
  var id=a.strategic_id.hash() if a.strategic_id!="" else a.get_instance_id()
  var lane=Vector2.from_angle(float(posmod(id,64))*TAU/64.0)
  var steer:Vector2=offset+lane*clampf((distance-55)*.45,0,105)+pack_offset
  a.velocity=steer.normalized()*Balance.ENEMIES.outcast.speed if distance>32 else Vector2.ZERO
  a.state="PackChase"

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
 return {"ambush":ambush_cooldown,"phase":phase,"clock":clock,"trap":trap_at,"return":return_at,"phase_time":phase_time,"phase_direction":phase_direction,"phase_origin":phase_origin}

func restore(data:Dictionary):
 ambush_cooldown=data.get("ambush",4.0)
 phase=data.get("phase",Phase.FREE)
 clock=data.get("clock",0.0)
 trap_at=data.get("trap",Vector2.ZERO)
 return_at=data.get("return",Vector2.ZERO)
 phase_time=data.get("phase_time",0.0)
 phase_direction=data.get("phase_direction",Vector2.ZERO)
 phase_origin=data.get("phase_origin",Vector2.ZERO)
