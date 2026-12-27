extends RefCounted
const BContact=preload("res://scripts/combat/contact.gd")
const B=preload("res://scripts/balance.gd")
const Aim=preload("res://scripts/combat/aim_solution.gd")
const W=preload("res://scripts/strategy/war_balance.gd")
var runtime
var vehicle_targets=preload("res://scripts/strategy/vehicle_target_index.gd").new()
func setup(r):runtime=r
func update(a,dt):
 var timings=runtime.game.perf_timings
 var started=Time.get_ticks_usec() if timings else 0
 _battle_ai_step(a,dt)
 if timings:timings.record("battle_ai",started)

func _battle_ai_step(a,dt):
 var g=runtime.game;var s=runtime.state;var victim=null;var nearest=650.0 if a.status.blind<=0 else a.status.BLIND_VISION
 var profile=W.UNIT_MOTION[a.kind]
 var record=runtime.soldier_records.get(a.strategic_id,{})
 if record.get("policing",false) and s.Dispatch.approach(runtime,a,dt,profile.sprint):return
 if record.get("boarding_vehicle","")!="":
  var car=s.fleet.vehicles.get(record.boarding_vehicle,{})
  if not car.is_empty() and car.status=="Loading":
   a.velocity=a.navigation.direction(g,a.position,s.boarding_point(car),dt)*profile.sprint;a.state="Boarding";return
 if a.operation_id.begins_with("march:") or a.operation_id.begins_with("retreat:"):
  a.combat_target=null
  var point:Vector2=s.leaders.goal(record)
  a.velocity=a.navigation.direction(g,a.position,point,dt)*profile.sprint
  a.state="MarchWithRaid"
  return
 var camp_order:Dictionary=s.operations.get(a.operation_id,{})
 if camp_order.get("camp_phase","")=="return":
  a.combat_target=null;a.alerted=false;a.visible_target=false
  var retreat_goal:Vector2=s.Outcasts.return_goal(camp_order,record)
  a.velocity=a.navigation.direction(g,a.position,retreat_goal,dt)*profile.sprint
  if a.velocity.length()>2:a.aim=a.velocity.normalized()
  a.state="Returning";return
 var nearest_squared=nearest*nearest
 var home=home_zone(a)
 var picked=find_enemy(a,g,s,home,[g.player]+g.nearby_combatants(a.position,665),victim,nearest_squared)
 # A visible ranged attack on the player can expand the normal radius; use the actual
 # threshold left by the existing player/combatant search, never a fixed vehicle radius.
 var vehicles=vehicle_targets.nearby(runtime.vehicle_nodes,a.position,picked[1],Engine.get_physics_frames())
 if is_instance_valid(runtime.convoy):vehicles.append(runtime.convoy)
 if not vehicles.is_empty():picked=find_enemy(a,g,s,home,vehicles,picked[0],picked[1])
 victim=picked[0];nearest_squared=picked[1]
 if a.kind=="musk" and a.get_meta("leader",false):
  if victim!=null and Vector2i(victim.position/800)!=Vector2i(a.position/800):victim=null
 nearest=sqrt(nearest_squared)
 a.combat_target=victim;a.visible_target=victim!=null;a.alerted=victim!=null
 if a.kind in ["elder","raskolnikov"] and a.boss.update(dt):return
 if a.mist and victim!=null:
  if a.kind=="outcast_leader":
   a.last_seen=victim.position
   a.set_meta("search_until",s.time+6.0)
  a.mist.choose(a,victim,dt)
  return
 if victim==null and record.get("stranded",false) and s.operations.has(a.operation_id):
  var destination=s.territories[s.operations[a.operation_id].target]
  a.velocity=a.navigation.direction(g,a.position,destination.control,dt)*profile.sprint;a.state="OnFoot";return
 if victim==null and not a.get_meta("leader",false) and guard_duty(a,dt):return
 if victim==null:
  var o=s.operations.get(a.operation_id,{})
  var goal=a.patrol_origin
  var rally=record.get("rally_until",0.0)>s.time
  var urgent=rally or o.get("status","")=="Assaulting"
  if a.get_meta("leader",false):
   for r in s.leaders.records.values():
    if r.id==a.strategic_id:goal=s.leaders.goal(r);break
  if a.operation_id.begins_with("patrol:") and not record.get("returning",false):
   var id=a.operation_id.trim_prefix("patrol:")
   var t=s.territories[id]
   for member in t.militia:
    if member.id==a.strategic_id:goal=s.streets.goal(member,id,a.position);break
   if t.get("attack_last",-100.0)+20>s.time or rally:
    goal=t.get("attack_position",t.control);urgent=true
  if record.get("frontier_pack",false):goal=s.Outcasts.patrol_goal(s,record)
  if o.get("camp_phase","")=="assemble":goal=o.position
  elif o.get("status","") in ["Traveling","Intercepting"]:goal=o.position
  elif o.get("status","")=="Assaulting":goal=s.territories[o.target].get("attack_position",s.territories[o.target].control)
  if a.operation_id.begins_with("patrol:") and not s.territories[home_zone(a)].bounds.has_point(a.position):
   goal=a.patrol_origin
  elif a.get_meta("search_until",0.0)>s.time:
   goal=search_goal(a,s,g)
   urgent=true
  elif rally and a.position.distance_to(goal)<100.0:
   record.erase("rally_until")
  if not s.security.may_chase(a.faction,goal,a.operation_id) and a.operation_id.begins_with("patrol:"):
   var boundary=s.territories[home_zone(a)].bounds.grow(-35)
   goal=goal.clamp(boundary.position,boundary.end)
  a.velocity=a.navigation.direction(g,a.position,goal,dt)*(profile.sprint if urgent else profile.patrol)
  if a.velocity.length()>2:a.aim=a.velocity.normalized()
  if record.get("returning",false) and a.position.distance_to(goal)<50:record.erase("returning")
  a.state="Search" if urgent else "Patrol"
  if o.get("status","")=="Assaulting" and s.territories[o.target].owner!=a.faction and not a.mist and a.kind not in ["elder","raskolnikov"]:
   var t=s.territories[o.target];var aim=t.base.rect.get_center()
   if runtime.structures.has(o.target) and s.fort_strength(t)>0:aim=runtime.structures[o.target].position+Vector2(-70,0)
   if a.position.distance_to(aim)<520 and a.cooldown<=0:
    var dir=(aim-a.position).normalized();g.launch(a.position+dir*28,dir,"log" if a.kind=="beaver" else "axe" if a.kind=="lumberjack" else "blueprint",false,a.faction,a);a.cooldown=1.5;a.fire_anim=.2
  return
 a.set_meta("search_until",s.time+14.0)
 a.set_meta("search_step",0)
 if a.has_meta("sweep_point"):a.remove_meta("sweep_point")
 a.last_seen=victim.position;a.aim=(victim.position-a.position).normalized()
 # Existing special abilities now use an explicit hostile target, not an implicit player.
 if a.tactics.react(dt):return
 if a.abilities.update(0.0,false):return
 Aim.observe(a,victim,dt)
 if a.kind=="lumberjack" and nearest>100 and nearest<330 and a.charge_clock<=0:
  a.charge_phase=1;a.charge_time=B.CHARGE_WINDUP if victim==g.player else B.TROOP_CHARGE_WINDUP;a.charge_direction=a.aim
  g.sound.play_sfx("charge");a.update_charge(0);return
 if a.kind in ["elder","raskolnikov"]:
  var desired=200.0 if a.kind=="elder" else 155.0
  var direct:Vector2=a.aim
  var bias=-.74 if a.strategic_id.hash()%2==0 else .74
  var goal:Vector2=victim.position if nearest>desired+42 else a.position+direct.rotated(bias)*85-direct*36
  a.velocity=a.navigation.direction(g,a.position,goal,dt)*profile.combat
  a.state="BossPress"
  return
 var range_value=280 if a.kind in ["beaver","lumberjack"] else 390
 var flank=Vector2.from_angle(a.age*.25+float(a.strategic_id.hash()%20))*range_value
 var goal=victim.position if a.kind=="lumberjack" else victim.position+flank
 if home!="" and victim==g.player and not s.security.may_chase(a.faction,victim.position,a.operation_id):
  var safe_bounds=s.territories[home].bounds.grow(-35)
  goal=goal.clamp(safe_bounds.position,safe_bounds.end)
 a.velocity=a.navigation.direction(g,a.position,goal,dt)*(profile.combat if nearest>range_value or a.kind in ["lumberjack","beaver"] else profile.patrol)
 a.velocity+=a.tactics.separation()*45
 if not s.security.may_move_actor(a,a.position+a.velocity*.5):
  a.velocity=Vector2.ZERO;a.state="ReturnToPost"
 var return_fire=g.allows_visible_ranged_attack(a,victim)
 if a.kind=="lumberjack" and nearest>BContact.MELEE_REACH and nearest<105 and not return_fire:return
 if (nearest<B.ENEMIES[a.kind].range or return_fire) and a.cooldown<=0 and g.line_clear(a.position,victim.position) and g.clear_fire_lane(a,a.position,victim.position,victim):
  a.melee_attack=a.kind=="lumberjack" and nearest<=BContact.MELEE_REACH
  a.windup=B.AXE_WINDUP if a.kind=="lumberjack" and not a.melee_attack else B.ENEMIES[a.kind].windup
  var solution=Aim.plan(a,victim,a.windup);a.attack_direction=a.aim if a.melee_attack else solution.direction;a.attack_distance=solution.distance
func find_enemy(a,g,s,home,candidates:Array,victim,nearest_squared:float)->Array:
 for other in candidates:
  if not is_instance_valid(other) or other==a or other.dead or other.is_queued_for_deletion():continue
  var distance=a.position.distance_squared_to(other.position)
  if distance>=nearest_squared and not (victim==null and other==g.player and g.allows_visible_ranged_attack(a,other)):continue
  var enemy=(a.get_meta("policing",false) and s.civic_law.level(a.faction)>0 or (a.faction=="outcast" and (s.hostile(a.faction,"player") or s.Outcasts.camp_hostile(s,runtime.soldier_records.get(a.strategic_id,{}),g.player.position))) or s.security.hostile_faction(a.faction) or s.operations.get(a.operation_id,{}).get("ambush",false)) if other==g.player else s.hostile(a.faction,other.faction)
  if other==g.player and not enemy:enemy=runtime.territorial_opponent(a)
  if a.confused_time>0:enemy=other!=a
  if not enemy or not s.security.permits_hit(a.faction,a.position,a.operation_id,other,home):continue
  if a.kind=="outcast" or g.line_clear(a.position,other.position):victim=other;nearest_squared=distance
 return [victim,nearest_squared]

func search_goal(a,s,g)->Vector2:
 var center:Vector2=a.last_seen
 if not s.security.may_chase(a.faction,center,a.operation_id):return a.patrol_origin
 if a.position.distance_to(center)>100 and not a.has_meta("sweep_point"):return center
 var phase=int(a.get_meta("search_step",0))
 var last:Vector2=a.get_meta("sweep_point",Vector2.INF)
 if last.is_finite() and a.position.distance_to(last)>40 and s.time<a.get_meta("sweep_retry",0.0):return last
 var start_angle=float(posmod(a.strategic_id.hash(),360))*TAU/360.0
 for i in range(6):
  var angle=start_angle+float(phase+i)*1.17
  var point=center+Vector2.from_angle(angle)*(145.0+55.0*float((phase+i)%3))
  if not g.level.loaded.has(Vector2i(point/800)) or not s.security.may_chase(a.faction,point,a.operation_id):continue
  if g.level.blocked(point,22):continue
  a.set_meta("search_step",phase+i+1);a.set_meta("sweep_point",point);a.set_meta("sweep_retry",s.time+1.9)
  return point
 return center

func fire(a,victim):
 var g=runtime.game
 if a.kind in ["elder","raskolnikov"]:return
 if not is_instance_valid(victim) or victim.dead:return
 var s=runtime.state
 if victim!=g.player and a.confused_time<=0 and not s.hostile(a.faction,victim.faction):return
 if not s.security.permits_hit(a.faction,a.position,a.operation_id,victim,home_zone(a)):return
 if a.melee_attack:
  if BContact.melee(a,victim,B.ENEMIES.lumberjack.melee if victim==g.player else B.TROOP_LUMBER_MELEE):victim.receive_impulse(a.attack_direction*250)
  a.cooldown=B.ENEMIES.lumberjack.cooldown;a.fire_anim=.2
  return
 var kind={"beaver":"log","lumberjack":"axe","engineer":"blueprint","musk":"rocket"}.get(a.kind,"axe")
 var angles=a.abilities.engineer_angles() if a.kind=="engineer" else [0.0]
 var fired=false
 for angle in angles:
  if g.shots.get_child_count()>=100:break
  var dir=a.attack_direction.rotated(angle)
  if not a.tactics.trajectory(a.position,a.position+dir*a.attack_distance):continue
  if not g.clear_fire_lane(a,a.position,a.position+dir*a.attack_distance,victim):continue
  var shot=g.launch(a.position+dir*28,dir,kind,false,a.faction,a)
  if shot!=null:
   fired=true
   shot.target_actor=victim
   if angles.size()>1:shot.damage_override=B.BLUEPRINT_FAN_DAMAGE
 if fired:
  a.fire_anim=.22
  if angles.size()>1:a.abilities.commit_fan()
 var recovery=2.5 if a.kind=="musk" else B.ENEMIES[a.kind].cooldown
 if a.kind=="beaver" and victim!=g.player:recovery*=1.12
 a.cooldown=recovery/(1+.12*runtime.state.factions[a.faction].tech) if fired else .16

func home_zone(a)->String:
 return a.operation_id.trim_prefix("patrol:") if a.operation_id.begins_with("patrol:") else ""

func guard_duty(a,dt)->bool:
 var g=runtime.game;var s=runtime.state
 var r=s.security.memory(a.faction)
 var seen=a.position.distance_to(g.player.position)<preload("res://scripts/balance.gd").ENEMIES[a.kind].vision and g.line_clear(a.position,g.player.position)
 if seen:s.security.observe(a.faction,a.strategic_id,a.position)
 if not r.active or r.guard!=a.strategic_id:return false
 if not a.has_meta("guard_progress"):a.set_meta("guard_progress",a.position);a.set_meta("guard_progress_at",s.time)
 if a.position.distance_to(a.get_meta("guard_progress"))>25 or a.position.distance_to(g.player.position)<150:
  a.set_meta("guard_progress",a.position);a.set_meta("guard_progress_at",s.time)
 if s.time-a.get_meta("guard_progress_at",s.time)>8 or s.time-r.last_contact>12:
  r.guard="";a.remove_meta("guard_progress");return false
 r.guard_contact=s.time
 if seen:r.last_seen=g.player.position;r.last_contact=s.time
 var goal=g.player.position if seen else r.last_seen
 if not s.security.may_chase(a.faction,goal,a.operation_id):a.velocity=Vector2.ZERO;return true
 var distance=a.position.distance_to(goal)
 a.velocity=a.navigation.direction(g,a.position,goal,dt)*(W.UNIT_MOTION[a.kind].sprint if r.deadline<=0 else W.UNIT_MOTION[a.kind].combat) if distance>(70 if r.deadline<=0 else 120) else Vector2.ZERO
 a.state="WarningApproach" if r.deadline<=0 else "EscortOut"
 if seen:a.aim=(g.player.position-a.position).normalized()
 a.windup=0;return true
