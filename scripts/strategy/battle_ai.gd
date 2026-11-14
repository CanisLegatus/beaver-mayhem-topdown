extends RefCounted
var runtime
func setup(r):runtime=r
func update(a,dt):
 var g=runtime.game;var s=runtime.state;var victim=null;var nearest=650.0
 var vehicles=runtime.vehicle_nodes.values()
 if is_instance_valid(runtime.convoy):vehicles.append(runtime.convoy)
 for other in [g.player]+g.combatants+vehicles:
  if not is_instance_valid(other) or other==a or other.dead or other.is_queued_for_deletion():continue
  var enemy=s.security.hostile_player(s.key(a.home_cell)) if other==g.player else s.hostile(a.faction,other.faction)
  if not enemy:continue
  if not s.security.may_chase(a.faction,other.position,a.operation_id):continue
  if other==g.player and not s.security.hostile_player(s.key(a.home_cell)):continue
  var d=a.position.distance_to(other.position)
  if d<nearest and g.line_clear(a.position,other.position):victim=other;nearest=d
 a.combat_target=victim;a.visible_target=victim!=null;a.alerted=victim!=null
 if victim==null:
  var o=s.operations.get(a.operation_id,{})
  var goal=a.patrol_origin
  if a.operation_id.begins_with("patrol:"):
   var id=a.operation_id.trim_prefix("patrol:")
   var t=s.territories[id]
   for record in t.militia:
    if record.id==a.strategic_id:goal=s.streets.goal(record,id,a.position);break
   if t.get("attack_last",-100.0)+20>s.time:goal=t.get("attack_position",t.control)
  if o.get("status","") in ["Traveling","Intercepting"]:goal=o.position
  elif o.get("status","")=="Assaulting":goal=s.territories[o.target].get("attack_position",s.territories[o.target].control)
  a.velocity=a.navigation.direction(g,a.position,goal,dt)*(120 if s.territories[s.key(a.home_cell)].get("attack_last",-100.0)+20>s.time else 70)
  if a.velocity.length()>2:a.aim=a.velocity.normalized()
  a.state="Patrol";a.abilities.update(dt)
  if o.get("status","")=="Assaulting" and s.territories[o.target].owner!=a.faction:
   var t=s.territories[o.target];var aim=t.base.rect.get_center()
   if runtime.structures.has(o.target) and s.fort_strength(t)>0:aim=runtime.structures[o.target].position+Vector2(-70,0)
   if a.position.distance_to(aim)<520 and a.cooldown<=0:
    var dir=(aim-a.position).normalized();g.launch(a.position+dir*28,dir,"log" if a.kind=="beaver" else "axe" if a.kind=="lumberjack" else "blueprint",false,a.faction);a.cooldown=1.5;a.fire_anim=.2
  return
 a.last_seen=victim.position;a.aim=(victim.position-a.position).normalized()
 # Existing special abilities now use an explicit hostile target, not an implicit player.
 if a.abilities.update(dt):return
 if a.tactics.react(dt):return
 if a.windup>0:
  a.windup-=dt;a.velocity=Vector2.ZERO;a.state="Windup"
  if a.windup<=0:fire(a,victim)
  return
 var range_value=280 if a.kind in ["beaver","lumberjack"] else 390
 if nearest<65 and a.kind=="lumberjack" and a.cooldown<=0:
  victim.record_attacker(a.faction);victim.damage(45);victim.receive_impulse(a.aim*250);a.cooldown=1.2;a.fire_anim=.2;return
 var flank=Vector2.from_angle(a.age*.25+float(a.strategic_id.hash()%20))*range_value
 var goal=victim.position+flank
 a.velocity=a.navigation.direction(g,a.position,goal,dt)*(100 if nearest>range_value else 65)
 a.velocity+=a.tactics.separation()*45
 if not s.security.may_chase(a.faction,a.position+a.velocity*.5,a.operation_id):
  a.velocity=Vector2.ZERO;a.state="ReturnToPost"
 if a.cooldown<=0 and g.line_clear(a.position,victim.position):a.windup=.45 if a.kind=="musk" else .28;a.attack_direction=a.aim
func fire(a,victim):
 var g=runtime.game
 if not is_instance_valid(victim) or victim.dead:return
 var kind={"beaver":"log","lumberjack":"axe","engineer":"blueprint","musk":"rocket"}.get(a.kind,"axe")
 var angles=[-.16,0,.16] if a.kind=="engineer" else [0]
 for angle in angles:
  if g.shots.get_child_count()>=100:break
  var dir=a.attack_direction.rotated(angle)
  g.launch(a.position+dir*28,dir,kind,false,a.faction)
  g.shots.get_child(-1).target_actor=victim
 a.fire_anim=.22;a.cooldown=(2.5 if a.kind=="musk" else 1.15)/(1+.12*runtime.state.factions[a.faction].tech)
