extends CharacterBody2D
const Balance = preload("res://scripts/balance.gd")
const Octants=preload("res://scripts/visual/octant_art.gd")
var octants:=Octants.new()
const Proportions=preload("res://scripts/visual/actor_proportions.gd")
const PORTAL_THRESHOLD_LAYER:=256
const Contact=preload("res://scripts/combat/contact.gd")
const PlayerMotion=preload("res://scripts/combat/player_motion.gd")
const Rage=preload("res://scripts/combat/rage.gd")
const Mist=preload("res://scripts/combat/outcast_abilities.gd")
var status=preload("res://scripts/combat/status_effects.gd").new()
var mist: Mist
var rage: Rage
var locomotion: PlayerMotion
var body_radius=17.0
var hurt_radius=22.0
var game
var strategic_id=""
var operation_id=""
var faction="player"
var last_attacker=""
var combat_target
var pursuit_id=""
var near_miss_owner
var near_miss_order=0
var near_miss_cell:=Vector2i.ZERO
var group_id=""
var stuck_time=0.0
var progress_position=Vector2.ZERO
var progress_clock=0.0
var kind = "player"
var hit_grace=0.0
var last_damage=0
var hp = 75
var max_hp = 75
var aim = Vector2.DOWN
var body_direction=Vector2.DOWN
var motion_velocity=Vector2.ZERO
var attack_distance=0.0
var observed_id=0
var observed_position=Vector2.ZERO
var observed_velocity=Vector2.ZERO
var draw_was_dynamic=true
var draw_hp=-1.0
var draw_max_hp=-1.0
var draw_faction=""
var strategic_ai_clock=0.0
var strategic_ai_dt=0.0
var cooldown = 0.0
var windup = 0.0
var attack_direction = Vector2.DOWN
var state = "Idle"
var flash = 0.0
var age = 0.0
var recoil = 0.0
var dead = false
var alerted = false
var patrol_origin = Vector2.ZERO
var visual: Sprite2D
var frames=[]
var _visual_anchor_texture:Texture2D
var _visual_size:=1.0
var fire_anim=0.0
var last_seen=Vector2.ZERO
var last_strategic_contact=-INF
var visible_target=false
var perception_clock=0.0
var route_clock=0.0
var steering=Vector2.ZERO
var navigation=preload("res://scripts/world/agent_route.gd").new()
var home_cell=Vector2i.ZERO
var melee_attack=false
var tactics=preload("res://scripts/combat/tactics.gd").new()
var abilities=preload("res://scripts/combat/abilities.gd").new()
var impacts=preload("res://scripts/combat/impacts.gd").new()
var shield_time=0.0
var slow_time=0.0
var confused_time=0.0
var boss=preload("res://scripts/combat/boss_abilities.gd").new()
var charge_clock=6.0
var charge_phase=0
var charge_time=0.0
var charge_direction=Vector2.ZERO


func setup(owner_game, type: String, pos: Vector2):
 game = owner_game
 kind = type
 faction="player" if kind=="player" else "redneck" if kind=="lumberjack" else "spacex"
 position = pos
 patrol_origin = pos
 progress_position=pos
 if kind != "player": hp = Balance.ENEMIES[kind].hp
 tactics.setup(self);abilities.setup(self);boss.setup(self)
 max_hp = hp
 collision_layer = 2 if kind == "player" else 4
 collision_mask = 1 | 2 | 4
 if kind=="player":collision_mask|=PORTAL_THRESHOLD_LAYER
 var shape = CollisionShape2D.new()
 var circle = CircleShape2D.new()
 body_radius = 15 if kind == "player" else 34 if kind in ["elder","raskolnikov"] else 21 if kind=="outcast_leader" else 17
 circle.radius=body_radius
 shape.shape = circle
 add_child(shape)
 hurt_radius=Contact.RADII[kind]
 var hurtbox=Area2D.new()
 hurtbox.collision_layer=Contact.PLAYER_HURT if kind=="player" else Contact.ENEMY_HURT
 hurtbox.collision_mask=0
 hurtbox.monitoring=false
 hurtbox.set_meta("hurt_owner",self)
 var hurt_shape=CollisionShape2D.new()
 var hurt_circle=CircleShape2D.new()
 hurt_circle.radius=hurt_radius
 hurt_shape.shape=hurt_circle
 hurtbox.add_child(hurt_shape)
 add_child(hurtbox)
 if kind=="player":locomotion=PlayerMotion.new()
 if kind=="lumberjack":rage=Rage.new()
 if kind in ["outcast","outcast_leader"]:mist=Mist.new();faction="outcast"
 if kind=="outcast":
  collision_mask=1|2
  motion_mode=MOTION_MODE_FLOATING
 visual = Sprite2D.new()
 var path = "res://assets/" + ("player" if kind=="beaver" else kind) + ".png"
 if ResourceLoader.exists(path):
  visual.texture = game.assets.get_texture("player" if kind=="beaver" else kind)
 for i in range(6):
  var frame_path="res://assets/"+("player" if kind=="beaver" else kind)+"_"+str(i)+".png"
  if ResourceLoader.exists(frame_path): frames.append(game.assets.get_texture(("player" if kind=="beaver" else kind)+"_"+str(i)))
 if frames.size()==6:
  visual.texture=frames[0]
  _update_visual_size()
 add_child(visual)
 _update_visual_size()
 if kind!="player" and Octants.animated(kind):octants.render_sprite(visual,kind,Proportions.target_extent(kind))
 if kind=="player":
  apply_player_look(game.player_look_id)
  kit_avatar=preload("res://scripts/equipment/avatar.gd").new();kit_avatar.actor=self;add_child(kit_avatar)
  visual.hide();_sync_kit()

var kit_avatar:Node2D
var outfit_texture:Texture2D
func apply_player_look(look_id:int)->void:
 if kind!="player" or not is_instance_valid(visual):return
 outfit_texture=null
 if look_id!=game.CLASSIC_LOOK:
  outfit_texture=game.assets.get_texture("family/sprites/%02d"%look_id)
 if outfit_texture:
  visual.texture=outfit_texture
 elif not frames.is_empty():
  visual.texture=frames[0]
 else:
  visual.texture=game.assets.get_texture("player")
 _update_visual_size()

func set_pedestrian_art_visible(on:bool)->void:
 if kind=="player" and is_instance_valid(kit_avatar):
  visual.hide()
  kit_avatar.visible=on
 else:visual.visible=on
 queue_redraw()

func _sync_kit()->void:
 if not is_instance_valid(kit_avatar):return
 if game.player_look_id==game.CLASSIC_LOOK and not outfit_texture:
  # The atlas is pre-rendered at eight yaw bearings. The body stays upright in screen space.
  kit_avatar.position=visual.position
  kit_avatar.rotation=visual.rotation if dead else 0.0
  kit_avatar.scale=Vector2.ONE*Proportions.target_extent("player")/126.0
 else:kit_avatar.transform=visual.transform
 kit_avatar.modulate=visual.modulate
 kit_avatar.queue_redraw()

func _update_visual_size()->void:
 if visual.texture==null or visual.texture==_visual_anchor_texture:return
 _visual_anchor_texture=visual.texture
 var measured:=visual.texture
 # Dissolve/phase effects are a separate layer of the appearance; do not magnify their smoke.
 if mist and frames.size()==6 and measured==frames[5]:measured=frames[0]
 _visual_size=Proportions.fit(measured,Proportions.target_extent(kind))
 visual.offset=Proportions.center(measured)
 visual.scale=Vector2.ONE*_visual_size

func _notification(what):
 if what!=NOTIFICATION_LOCAL_TRANSFORM_CHANGED and what!=NOTIFICATION_EXIT_TREE:return
 if not is_instance_valid(near_miss_owner):return
 # Local transform notifications are synchronous, unlike the global transform
 # notification. A vehicle shove or teleport is visible to the very next shot.
 if what==NOTIFICATION_LOCAL_TRANSFORM_CHANGED:near_miss_owner.move_near_miss_actor(self)
 elif what==NOTIFICATION_EXIT_TREE:
  near_miss_owner.forget_near_miss_actor(self)
  near_miss_owner=null
  set_notify_local_transform(false)

func _physics_process(dt):
 var timings=game.perf_timings if is_instance_valid(game) else null
 var started=Time.get_ticks_usec() if timings else 0
 _actor_step(dt)
 if timings:timings.record("actor",started)

func _actor_step(dt):
 if not game or not game.simulating() or is_queued_for_deletion() or get_parent()!=game.world:return
 if kind=="player" and not dead:collision_mask|=PORTAL_THRESHOLD_LAYER
 if kind=="player" and game.inventory.reviving>0:
  velocity=Vector2.ZERO;queue_redraw();return
 if dead:
  if impacts.velocity.length()>50:
   impacts.update(self,dt);velocity=impacts.velocity;move_and_slide()
  else:collision_layer=0;collision_mask=0
  return
 _advance_combat_clocks(dt)
 if kind=="player" and game.driving_personal_car():return
 if kind == "player":
  var speed:float=game.player_walk_speed()
  var exhausted:bool=game.jigota_charge.exhausted()
  if exhausted and locomotion.dodge_left>0:locomotion.stop_dodge()
  velocity=locomotion.advance(game.move_input(),speed,dt)
  var input_aim = game.aim_input()
  if input_aim.length() > 0.15: aim = input_aim.normalized()
  if confused_time>0:
   var candidate=null;var nearest=500.0
   for other in game.combatants:
    if not is_instance_valid(other) or other.dead or not game.line_clear(position,other.position):continue
    var distance=position.distance_to(other.position)
    var weighted=distance*(.25 if other.faction=="beaver" else 1.0)
    if weighted<nearest:candidate=other;nearest=weighted
   if candidate!=null:aim=(candidate.position-position).normalized()
  if game.firing(true) and commit_player_fire(func(dir:Vector2):
   return game.launch(global_position+dir*27.0,dir,"log",true,"player",self)):
   game.frontier_arrival_left=0.0
   game.camera.offset=-aim*5
 else:
  velocity=motion_velocity
  update_enemy(dt)
  if strategic_id!="" and visible_target and is_instance_valid(game.strategy) and last_strategic_contact!=game.strategy.state.time:
   last_strategic_contact=game.strategy.state.time
   game.strategy.sync_contact(self)
  motion_velocity=velocity
 if kind!="player" and slow_time>0:velocity*=.6
 if kind!="player" and is_instance_valid(game.strategy) and not game.strategy.state.security.may_move_actor(self,position+velocity*.25):
  velocity=Vector2.ZERO;state="ReturnToPost"
 if kind!="player" and is_instance_valid(game.strategy):velocity=game.strategy.traffic.pedestrian(str(get_instance_id()),position,velocity,dt)
 if mist:mist.phase_movement(self,dt)
 velocity+=impacts.velocity.limit_length(preload("res://scripts/strategy/war_balance.gd").IMPACT_LIMIT)
 var previous_position=position
 move_and_slide()
 var actual=position-previous_position
 if actual.length()>1.0:body_direction=actual.normalized()
 if kind=="player" and is_instance_valid(kit_avatar):kit_avatar.track_motion(actual,dt)
 if kind=="player" and locomotion.dodge_left<=0 and game.move_input().length_squared()>.04:game.footstep(actual.length())
 if kind=="player" and get_slide_collision_count()>0:
  if locomotion.dodge_left>0:locomotion.stop_dodge()
  else:locomotion.velocity=locomotion.velocity.slide(get_slide_collision(0).get_normal())
 if kind=="player":game.camera.offset=game.camera.offset.move_toward(Vector2.ZERO,dt*40)
 if kind!="player" and game.low_quality:
  visible=game.visible_actor(position)
  if not visible:return
 elif not visible:show()
 if visual:
  if kind!="player" and Octants.animated(kind):
   octants.advance(actual,dt,attack_direction,windup>0 or fire_anim>0 or (mist!=null and mist.phase in [Mist.Phase.BOLT,Mist.Phase.CLAW]),Octants.stride_for(kind,Proportions.target_extent(kind)))
   octants.render_sprite(visual,kind,Proportions.target_extent(kind))
   visual.position=-aim*recoil*5
  else:
   if frames.size()==6:
    var frame_index=0
    if velocity.length()>10: frame_index=1+int(age*9)%2
    if windup>0: frame_index=3
    if fire_anim>0: frame_index=4
    if mist:
     if mist.phase in [Mist.Phase.CLAW,Mist.Phase.BOLT]:frame_index=3
     if mist.phasing() or mist.phase in [Mist.Phase.DISSOLVE,Mist.Phase.REFORM]:frame_index=5
    visual.texture=outfit_texture if outfit_texture else frames[frame_index]
   visual.rotation = body_direction.angle() if mist else body_direction.angle()-PI/2
   if kind=="player" and game.player_look_id==game.CLASSIC_LOOK and not outfit_texture:visual.rotation=0.0
   if mist and (fire_anim>0 or mist.phase in [Mist.Phase.BOLT,Mist.Phase.CLAW]):visual.rotation=attack_direction.angle()
   var bob = sin(age*15)*0.05 if velocity.length()>10 else sin(age*3)*0.018
   _update_visual_size()
   visual.scale=Vector2(_visual_size*(1+bob),_visual_size*(1-bob-recoil*.1))
   visual.position = -aim * recoil*5
   if outfit_texture and velocity.length_squared()>100:
    # Different sprite, same movement/collision; give the cutout a soft alternating stride.
    visual.position+=body_direction.orthogonal()*sin(age*18)*1.5
    visual.rotation+=sin(age*18)*0.035
  visual.modulate = Color(3,1.2,1.0) if flash>0 else Color.WHITE
  if state in ["Rage","RageWindup"]:visual.modulate=Color(1.85,.29,.27)
  if mist:
   if mist.phasing():visual.modulate.a=.58
   if mist.phase==Mist.Phase.DISSOLVE:visual.modulate.a=clampf(mist.clock/Mist.DISSOLVE,.16,1)
   if mist.hidden():visual.modulate.a=0
   if mist.phase==Mist.Phase.REFORM:visual.modulate.a=1-clampf(mist.clock/Mist.REFORM,0,1)
  if state=="Burrow":visual.modulate.a=0.0
 z_index = int(position.y/(64. if game.level.model.generation==12 else 32.))+20
 if kind=="player":_sync_kit()
 update_combat_draw()

func update_combat_draw():
 var dynamic=kind=="player" or mist!=null or game.debug_hitboxes or boss.pending!="" or confused_time>0 or shield_time>0 or slow_time>0 or tactics.dash>0 or tactics.reflect_window>0 or charge_phase in [1,3] or windup>0 or state in ["Rage","RageWindup","Radio"]
 if dynamic or draw_was_dynamic or draw_hp!=hp or draw_max_hp!=max_hp or draw_faction!=faction:
  queue_redraw()
  draw_hp=hp
  draw_max_hp=max_hp
  draw_faction=faction
 draw_was_dynamic=dynamic


func update_enemy(dt):
 if strategic_id!="":
  charge_clock=maxf(0,charge_clock-dt)
  tactics.tick(dt)
  abilities.tick(dt)
  if mist and mist.attack_tick(self,dt):return
  if rage and rage.tick(self,combat_target,dt):return
  if charge_phase>0:update_charge(dt);return
  if tactics.dash>0:
   velocity=tactics.dash_direction*preload("res://scripts/strategy/war_balance.gd").UNIT_MOTION[kind].dodge;state="Evade";return
  if windup>0:
   if tactics.react(dt):
    windup=0.0
    return
   windup=maxf(0,windup-dt);velocity=Vector2.ZERO;state="Windup"
   if windup<=0:game.strategy.battle.fire(self,combat_target)
   return
  if abilities.channel>0 and abilities.update(dt,false):return
  tick_strategic_ai(dt)
  return
 if mist:
  combat_target=game.player
  if not mist.attack_tick(self,dt):mist.choose(self,combat_target,dt)
  return
 if is_instance_valid(game.strategy) and not game.strategy.state.hostile(faction,"player"):
  visible_target=false;alerted=false;windup=0
  velocity=navigation.direction(game,position,patrol_origin,dt)*40 if position.distance_to(patrol_origin)>40 else Vector2.ZERO
  return
 if faction=="bandits" and game.frontier_arrival_settles(self):
  # Keep the existing body and pursuit record, but don't resume a frozen
  # pre-aimed axe/charge on the first frame back at a public doorway.
  visible_target=false;alerted=false;windup=0.0;charge_phase=0
  charge_clock=maxf(charge_clock,.3)
  cooldown=maxf(cooldown,.2)
  state="Patrol"
  var waiting:Vector2=game.pursuit.patrol_target(self)
  velocity=navigation.direction(game,position,waiting,dt)*Balance.PATROL_SPEED if position.distance_to(waiting)>30.0 else Vector2.ZERO
  return
 var cfg=Balance.ENEMIES[kind]
 tactics.observe(dt)
 if alerted and pursuit_id=="":game.pursuit.register(self)
 if rage and rage.tick(self,game.player if alerted else null,dt):return
 charge_clock=maxf(0,charge_clock-dt)
 if charge_phase>0:
  update_charge(dt);return
 if flash>0:
  state="Hit";velocity=Vector2.ZERO;return
 if not alerted:
  state="Patrol"
  var patrol=game.pursuit.patrol_target(self)
  steering=navigation.direction(game,position,patrol,dt)
  velocity=(steering+tactics.separation()*.65).limit_length()*Balance.PATROL_SPEED if position.distance_to(patrol)>30 else Vector2.ZERO
  if velocity.length()>4:aim=velocity.normalized()
  return
 var delta=last_seen-position
 var distance=delta.length()
 if distance>2:aim=delta.normalized()
 progress_clock+=dt
 if progress_clock>=.6:
  if velocity.length()>30 and position.distance_to(progress_position)<10:stuck_time+=progress_clock;route_clock=0;navigation.clock=0;navigation.points.clear();tactics.position_clock=0
  else:stuck_time=maxf(0,stuck_time-progress_clock)
  progress_position=position;progress_clock=0
 var return_fire=visible_target and game.allows_visible_ranged_attack(self,game.player)
 if not return_fire and (game.pursuit.sprinting(self) or game.pursuit.target(self)!=last_seen) and position.distance_to(game.player.position)>180:
  windup=0;state="Sprint"
  steering=navigation.direction(game,position,game.pursuit.target(self),dt)
  velocity=(steering+tactics.separation()*.45).limit_length()*preload("res://scripts/strategy/war_balance.gd").UNIT_MOTION[kind].sprint
  return
 if state=="Sprint":
  cooldown=maxf(cooldown,Balance.SPRINT_ATTACK_RECOVERY)
  charge_clock=maxf(charge_clock,Balance.SPRINT_ATTACK_RECOVERY)
 if tactics.react(dt):return
 if windup<=0 and abilities.update(dt):return
 if kind=="lumberjack" and visible_target and distance>100 and distance<330 and charge_clock<=0:
  charge_phase=1;charge_time=Balance.CHARGE_WINDUP;charge_direction=aim;windup=0
  game.sound.play_sfx("charge");update_charge(0);return
 var target=last_seen if kind=="lumberjack" else tactics.target(dt)
 steering=navigation.direction(game,position,target,dt)
 velocity=(steering+tactics.separation()*.85).limit_length()*(170 if kind=="beaver" else cfg.speed)
 if windup>0:
  velocity*=.55;windup-=dt;state="Attack"
  if windup<=0:
   var fired=false
   if melee_attack:
    fired=true
    if Contact.melee(self,game.player,cfg.melee):game.burst(position+attack_direction*28,Color.ORANGE,12)
   elif tactics.trajectory(position,position+attack_direction*distance):
    var type={"beaver":"log","lumberjack":"axe","engineer":"blueprint","musk":"rocket"}[kind]
    if kind=="engineer":
     var angles=abilities.engineer_angles()
     for angle in angles:
      var dir=attack_direction.rotated(angle)
      if not tactics.trajectory(position,position+dir*attack_distance):continue
      var shot=game.launch(position+dir*27,dir,type,false,faction,self)
      if shot!=null:
       fired=true
       shot.target_actor=game.player
       if angles.size()>1:shot.damage_override=Balance.BLUEPRINT_FAN_DAMAGE
     if fired and angles.size()>1:abilities.commit_fan()
    else:
     var direction=Vector2(-attack_direction.y,attack_direction.x) if kind=="musk" else attack_direction
     var shot=game.launch(position+direction*25,direction,type,false,faction,self)
     if shot!=null:
      fired=true
      shot.target_actor=game.player

   if fired:fire_anim=.18;recoil=.6
   cooldown=cfg.cooldown if fired else .16;state="Recover"
  return
 if visible_target and (distance<cfg.range or return_fire) and (kind!="lumberjack" or distance<=Contact.MELEE_REACH or ((distance>=105 or return_fire) and charge_phase==0)) and cooldown<=0 and tactics.trajectory(position,last_seen) and (kind in ["engineer","lumberjack"] or game.pursuit.attack_window(self)):
  melee_attack=kind=="lumberjack" and distance<=Contact.MELEE_REACH
  windup=Balance.AXE_WINDUP if kind=="lumberjack" and not melee_attack else cfg.windup
  var solver=preload("res://scripts/combat/aim_solution.gd")
  solver.observe(self,game.player,dt)
  var solution=solver.plan(self,game.player,windup);attack_direction=solution.direction;attack_distance=solution.distance
  if melee_attack:attack_direction=aim
  state="Attack";game.sound.play_sfx("windup");return
 state="Flank" if kind=="lumberjack" and visible_target else "Reposition" if visible_target else "Search"

func tick_strategic_ai(dt):
 strategic_ai_clock-=dt;strategic_ai_dt+=dt
 if strategic_ai_clock<=0:
  var budget=preload("res://scripts/strategy/war_balance.gd")
  var fraction=smoothstep(budget.NEAR_RADIUS,budget.MID_RADIUS,position.distance_to(game.player.position))
  strategic_ai_clock=lerpf(.1,budget.MID_AI_INTERVAL,fraction)
  game.strategy.combat(self,strategic_ai_dt);strategic_ai_dt=0.0

func update_charge(dt):
 charge_time-=dt
 if charge_phase==1:
  state="ChargeWarning";velocity=Vector2.ZERO
  if charge_time<=0:charge_phase=2;charge_time=Balance.CHARGE_TIME
 elif charge_phase==2:
  state="Charge";velocity=charge_direction*Balance.CHARGE_SPEED
  var victim=combat_target if strategic_id!="" else game.player
  if is_instance_valid(victim) and not victim.dead and position.distance_to(victim.position)<42 and Contact.clear(game,position,victim.position) and game.strategy.state.security.permits_hit(faction,position,operation_id,victim,game.strategy.battle.home_zone(self)):
   Contact.apply(self,victim,Balance.ENEMIES.lumberjack.melee if victim==game.player else Balance.TROOP_LUMBER_CHARGE);charge_time=0
  if charge_time<=0 or is_on_wall():charge_phase=3;charge_time=Balance.CHARGE_RECOVER
 else:
  state="Exhausted";velocity=Vector2.ZERO
  if charge_time<=0:charge_phase=0;charge_clock=Balance.CHARGE_COOLDOWN

func _advance_combat_clocks(dt:float)->void:
 age += dt
 status.advance(dt)
 hit_grace=maxf(0,hit_grace-dt)
 shield_time=maxf(0,shield_time-dt);slow_time=maxf(0,slow_time-dt);confused_time=maxf(0,confused_time-dt)
 impacts.update(self,dt)

 cooldown = maxf(0,cooldown-dt)
 flash = maxf(0,flash-dt)
 recoil = move_toward(recoil,0,dt*10)
 fire_anim=maxf(0,fire_anim-dt)

# Same weapon owner, cooldown, exhaustion and recoil in both physical spaces.
# The scene supplies only the muzzle/collision domain.
func commit_player_fire(spawn:Callable)->bool:
 if not game.equipment.combat or cooldown>0.0 or dead or game.inventory.reviving>0.0:return false
 var id:String=game.equipment.held_id()
 if not game.equipment.uses_classic():
  var fx=preload("res://scripts/equipment/relic_driver.gd").for_player(self)
  if not fx.cast(id,aim):return false
  cooldown=fx.adjust_recovery(id,Balance.RATE_STEP,game.rate_level,game.jigota_charge.SPENT_FIRE_CYCLE if game.jigota_charge.exhausted() else 1.0)
  recoil=.65;fire_anim=.14;return true
 var shot=spawn.call(aim)
 if shot!=null:game.sound.play_sfx("shot")
 var exhausted:bool=game.jigota_charge.exhausted()
 cooldown=Balance.FIRE_INTERVAL/(1.0+game.rate_level*Balance.RATE_STEP)*(game.jigota_charge.SPENT_FIRE_CYCLE if exhausted else 1.0)
 impacts.velocity=-aim*Balance.RECOIL_IMPULSE
 recoil=1.0;fire_anim=.14
 return true

func tick_room_player(dt:float,aim_dir:Vector2,trigger:bool,spawn:Callable)->void:
 if dead or game.inventory.reviving>0.0:return
 _advance_combat_clocks(dt)
 if aim_dir.length()>.15:aim=aim_dir.normalized()
 if trigger:commit_player_fire(spawn)

func receive_impulse(force:Vector2):
 var mass=.45 if kind in ["elder","raskolnikov","musk"] else .85 if kind=="engineer" else 1.0
 impacts.velocity=(impacts.velocity+force*mass).limit_length(preload("res://scripts/strategy/war_balance.gd").IMPACT_LIMIT)
 if kind!="player" and charge_phase==2:charge_phase=3;charge_time=Balance.CHARGE_RECOVER

func receive_log(shot)->bool:
 if tactics.reflect(shot):return false
 if shield_time>0:
  shield_time=0;game.sound.play_sfx("shield");game.burst(position,Color("7ce4ff"),20);return true
 receive_impulse(shot.direction*preload("res://scripts/strategy/war_balance.gd").LOG_KNOCKBACK)
 damage(int(Balance.LOG_DAMAGE*(1.0+game.damage_level*.25)))
 return true

func targetable()->bool:
 return not dead and not has_meta("inside_station_return") and (not mist or not (mist.hidden() or mist.phasing())) and boss.burrow_time<=0 and not (kind=="player" and game.inventory.reviving>0)

func can_take_hit(amount:int)->bool:
 if not targetable() or (rage and rage.protected()):return false
 if kind=="player":
  return not game.immortal and locomotion.invulnerable<=0 and (hit_grace<=0 or amount>=Balance.ENEMIES.lumberjack.melee)
 return true

func damage(amount):
 if not can_take_hit(amount):return
 if kind=="player":hit_grace=Balance.PLAYER_HIT_GRACE
 if kind!="player" and not game.uses_indoor_hud() and is_instance_valid(game.strategy) and game.strategy.state.hostile(last_attacker,faction):
  game.strategy.state.report_attack(game.strategy.state.key(Vector2i(position/800)),position,last_attacker)
 last_damage=amount
 if kind!="player" and not game.uses_indoor_hud() and strategic_id=="" and not mist and is_instance_valid(game.pursuit):
  var observed=visible_target and position.distance_to(game.player.position)<Balance.ENEMIES[kind].vision and game.line_clear(position,game.player.position)
  var where=game.player.position if observed else last_seen if alerted else position
  game.pursuit.alert(self,where,observed)
 hp=maxi(0,hp-amount)
 if kind=="player": game.update_hud()
 elif strategic_id!="" and is_instance_valid(game.strategy):game.strategy.sync_damage(self)
 flash=0.13
 game.burst(position,Color("e7ae62"),10)
 game.sound.play_sfx("hit",position if kind!="player" else Vector2.INF)
 if hp==0:
  if kind=="player" and game.inventory.lethal():return
  boss.pending="";boss.burrow_time=0
  dead=true
  queue_redraw()
  if mist:mist.cancel(self)
  game.sound.play_sfx("death",position if kind!="player" else Vector2.INF)
  state="Dead"
  if kind=="player":collision_layer=0;collision_mask=0
  game.actor_died(self)
  if outfit_texture or kind=="player":
   visual.rotation+=PI*.38
   visual.modulate=Color(.75,.65,.60)
  elif frames.size()==6 and not mist: visual.texture=frames[5]
  if kind=="player":_sync_kit()
  if kind!="player":
   var tween=create_tween()
   tween.tween_property(visual,"rotation",visual.rotation+0.1,0.2)
   tween.parallel().tween_property(visual,"modulate",Color(0.35,0.28,0.26,0.55),0.25)
   tween.tween_interval(2.0)
   tween.tween_callback(queue_free)

func _draw():
 if kind in ["elder","raskolnikov"] and boss.pending!="":
  var radius=230 if boss.pending in ["seismic","depression"] else 80
  draw_arc(Vector2.ZERO,radius,0,TAU,48,Color("c78bff"),4)
  draw_line(Vector2.ZERO,attack_direction*150,Color("ffca7e"),5)
 if confused_time>0:draw_arc(Vector2.ZERO,38,age,age+PI,24,Color("c78bff"),4)
 if kind=="player" and game.inventory.reviving>0:
  var tex=game.assets.get_texture("item_resurrection")
  if tex:draw_texture_rect(tex,Rect2(-48,-65,96,96),false,Color(1,1,1,.65))
  draw_arc(Vector2.ZERO,42,0,TAU*(1-game.inventory.reviving/5),40,Color("ffe18b"),5)
 if dead: return
 if mist:
  mist.draw_effects(self)
  if mist.hidden():return
 if game.debug_hitboxes:
  draw_arc(Vector2.ZERO,body_radius,0,TAU,32,Color("5bd4ff") if collision_mask&1 else Color(.36,.83,1,.32),1.75)
  draw_arc(Vector2.ZERO,hurt_radius,0,TAU,32,Color("f67bcf"),1.75)
 if state in ["Rage","RageWindup"]:
  var effect=game.assets.get_texture("fx_rage")
  if effect:draw_texture_rect(effect,Rect2(-52,-54,104,104),false,Color(1,1,1,.62+sin(age*19)*.18))
 if melee_attack and windup>0:
  var angle=attack_direction.angle()
  draw_arc(Vector2.ZERO,Contact.MELEE_REACH,angle-Contact.MELEE_ANGLE,angle+Contact.MELEE_ANGLE,24,Color("ffc088"),3)
 if kind!="player" and is_instance_valid(game.strategy):
  draw_circle(Vector2(0,-45),5,game.strategy.State.COLORS.get(faction,Color.WHITE))
 draw_ellipse_shadow()
 if shield_time>0:
  draw_arc(Vector2.ZERO,35,0,TAU,32,Color("83dfff"),3)
  draw_circle(Vector2.ZERO,34,Color(.3,.7,1,.12))
 if slow_time>0:draw_arc(Vector2.ZERO,26,age*8,age*8+PI,20,Color("9ceaff"),3)
 if tactics.dash>0:
  draw_line(-tactics.dash_direction*45,-tactics.dash_direction*15,Color(.6,.85,.8,.5),9)
  draw_arc(Vector2.ZERO,26,0,TAU,20,Color(.6,.9,.9,.5),2)
 if tactics.reflect_window>0:
  draw_arc(aim*18,22,-PI/2,PI/2,20,Color("99eeff"),5)
 if charge_phase==1:
  draw_line(Vector2.ZERO,charge_direction*300,Color(1,.35,.15,.6),6)
  draw_arc(Vector2.ZERO,38,0,TAU,28,Color("ffdf94"),3)
 if charge_phase==3:draw_arc(Vector2.ZERO,32,age,age+PI,16,Color("afc1bf"),2)
 if state=="Radio":
  draw_line(Vector2(19,-26),Vector2(19,-45),Color("c2e3de"),3)
  draw_arc(Vector2(19,-45),16,PI,TAU,12,Color("7de8f2"),2)
 if kind=="player" and game.equipment.combat and fire_anim>0:
  var tex=game.assets.get_texture("fx_muzzle")
  draw_set_transform(aim*35,aim.angle())
  if tex:draw_texture_rect(tex,Rect2(-5,-22,44,44),false,Color(1,1,1,minf(1,fire_anim*10)))
  draw_set_transform(Vector2.ZERO)
 if kind=="player":
  if locomotion.dodge_left>0:
   var effect=game.assets.get_texture("fx_dodge")
   if effect:
    draw_set_transform(-locomotion.last_direction*28,locomotion.last_direction.angle())
    draw_texture_rect(effect,Rect2(-43,-34,86,68),false,Color(1,1,1,.72))
    draw_set_transform(Vector2.ZERO)
  if game.equipment.combat:draw_line(aim*22,aim*38,Color("f8d67a"),3)
 elif windup>0:
  draw_arc(Vector2.ZERO,29,0,TAU,28,Color("ff735b"),3)
  draw_line(Vector2.ZERO,attack_direction*48,Color(1,0.3,0.2,0.5),3)
 if hp<max_hp:
  draw_rect(Rect2(-22,-47,44,4),Color("17272b"))
  draw_rect(Rect2(-22,-47,44*float(hp)/max_hp,4),Color("e5ae64"))

func draw_ellipse_shadow():
 draw_set_transform(Vector2(0,8),0,Vector2(1,0.5))
 draw_circle(Vector2.ZERO,23,Color(0,0,0,.3))
 draw_set_transform(Vector2.ZERO)

func record_attacker(allegiance):
 last_attacker=allegiance
 if allegiance=="player" and is_instance_valid(game.strategy):
  if game.strategy.territorial_opponent(self,true):return
  var law_zone:String=game.strategy.state.key(Vector2i(position/800))
  var handled:bool=game.record_civic_offense(self,law_zone,"attack_police" if has_meta("civic_officer") else "assault",faction)
  if not handled:
   game.strategy.state.aggression(faction)
   game.strategy.state.security.assault(game.strategy.state.key(home_cell),game.player.position,faction)
  # A police incident is not an invading army. Preserve actual capture fights.
  if not game.uses_indoor_hud() and strategic_id!="" and (not handled or not game.strategy.state.assault_at(law_zone).is_empty() or game.strategy.held==law_zone):
   game.strategy.state.report_attack(law_zone,position,"player")
