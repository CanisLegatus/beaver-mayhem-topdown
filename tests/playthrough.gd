extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
var ticks=0
var visited_keeper=false
var attempts=1
var finishing=false
var last_hp=75
var nav:AStarGrid2D
var nav_revision=-1
var nav_time=-100.0
var path_points=PackedVector2Array()
var path_index=0
var path_goal=Vector2.INF
var progress_position=Vector2.ZERO
var progress_time=0.0
var stuck_time=0.0
var escape_until=0.0
var previous_move=Vector2.ZERO
var body_shape=CircleShape2D.new()
var seed_list=[42,66,60,1,26,30,23,79,64,72,2,3,4]
func _initialize():call_deferred("start")
func start():
 body_shape.radius=15
 game=Game.new();root.add_child(game)
 if game.world_seed!=seed_list[0]:game.start_level(seed_list[0])
 game.resume();game.view.panel.hide();game.sound.muted=true
 game.controls.left_origin=Vector2(117,820);game.controls.right_origin=Vector2(423,820)
 physics_frame.connect(step)
func step():
 if finishing:return
 ticks+=1
 if game.mode=="victory":
  print("INPUT PLAYTHROUGH WIN seed=",game.world_seed," seconds=",game.elapsed," hp=",game.player.hp," kills=",game.kills," explored=",game.level.explored.size()," attempts=",attempts)
  end(0);return
 if game.mode=="dead":
  print("BOT DEATH at=",game.player.position," time=",game.elapsed," kills=",game.kills," previous_hp=",last_hp," lethal_amount=",game.player.last_damage)
  for actor in game.combatants:
   if is_instance_valid(actor) and not actor.dead and actor.position.distance_to(game.player.position)<150:print("LETHAL NEAR kind=",actor.kind," distance=",actor.position.distance_to(game.player.position)," charge=",actor.charge_phase," windup=",actor.windup," melee=",actor.melee_attack)
  attempts+=1
  if attempts>seed_list.size():end(1);return
  game.start_level(seed_list[attempts-1]);visited_keeper=false
 if ticks>120000:print("BOT TIMEOUT pos=",game.player.position," seed=",game.world_seed," visited_keeper=",visited_keeper);end(1);return
 if game.mode=="comic":game.finale.advance();return
 if game.mode=="cutscene":return
 if game.mode in ["greet","strategy","notice","dialogue"]:game.resume();return
 if game.mode=="trade":
  var seller=game.level.model.investigation.people.get(game.merchant.case_id,{})
  var service=seller.get("service","")
  if service=="tavern" and game.inventory.counts.heal==0 and game.money>=game.Trade.price(game,"heal"):
   game.purchase("heal")
  if service=="armory":
   for item in ["damage","rate"]:
    if game.inventory.quantity(item)<4 and game.money>=game.Trade.price(game,item):game.purchase(item);break
  visited_keeper=true;game.resume()
  if game.player.hp<game.player.max_hp:game.inventory.use("heal")
  return
 if game.mode!="playing":return
 last_hp=game.player.hp
 if game.elapsed<progress_time:progress_time=0;stuck_time=0;escape_until=0;progress_position=game.player.position
 if game.elapsed-progress_time>1:
  if game.player.position.distance_to(progress_position)<20:stuck_time+=game.elapsed-progress_time
  else:stuck_time=0
  progress_time=game.elapsed;progress_position=game.player.position
  if stuck_time>2:
   escape_until=game.elapsed+1.2;path_points.clear();nav_revision=-1;stuck_time=0
 var npc=game.trump if visited_keeper else game.keeper
 if not visited_keeper or (game.player.hp<64 and game.money>=15):
  var best=INF if not visited_keeper else 1800.0
  var traders=[game.keeper]
  for chunk in game.level.loaded.values():traders.append_array(chunk.npcs)
  for trader in traders:
   var dist=trader.position.distance_to(game.player.position)
   if trader.role=="merchant" and dist<best:best=dist;npc=trader

 if game.nearby_npc()==npc:game.interact();return
 var goal=npc.position+Vector2(0,50)
 # Pick up confirmed kill rewards before leaving a cleared local encounter.
 var nearby_hostile=false
 for actor in game.combatants:
  if is_instance_valid(actor) and not actor.dead and game.strategy.state.hostile(actor.faction,"player") and actor.alerted and actor.position.distance_to(game.player.position)<650:nearby_hostile=true;break
 if game.money<40 and game.player.position.distance_to(goal)>160:
  var loot_distance=240.0
  for coin in game.coins:
   var dist=coin.distance_to(game.player.position)
   if dist>=loot_distance or not game.line_clear(game.player.position,coin):continue
   var safe=true
   for actor in game.combatants:
    if is_instance_valid(actor) and not actor.dead and actor.position.distance_to(coin)<145:safe=false;break
   if safe:loot_distance=dist;goal=coin

 var route_move=safe_direction(goal)
 var move=route_move
 var threat=null
 var distance=INF
 for enemy in game.level.active_enemies:
  if not is_instance_valid(enemy) or enemy.dead or not game.strategy.state.hostile(enemy.faction,"player"):continue
  if not enemy.alerted and enemy.position.distance_to(game.player.position)>180:continue
  var d=enemy.position.distance_to(game.player.position)*(.3 if enemy.charge_phase in [1,2] else 0.65 if enemy.kind=="lumberjack" else 1.0)
  if d<distance and game.line_clear(game.player.position,enemy.position):distance=d;threat=enemy
 game.controls.aiming=Vector2.ZERO
 var deployable=null
 var deployable_distance=310.0
 for field in game.fields.get_children():
  if field.kind not in ["electric","turret"] or field.is_queued_for_deletion():continue
  var d=field.position.distance_to(game.player.position)
  if d<deployable_distance and game.line_clear(game.player.position,field.position):deployable=field;deployable_distance=d
 if threat and distance<600:
  var delta=threat.position-game.player.position
  game.controls.aiming=(delta+threat.velocity*(delta.length()/720.0)).normalized()
  if distance<165:move=(-delta.normalized()+move*.35).normalized()
  elif (threat.windup>0 or threat.charge_phase>0) and distance<360:
   var side=delta.normalized().orthogonal()
   if side.dot(move)<0:side=-side
   move=(move*.35+side).normalized()
 if deployable and (not threat or threat.kind!="lumberjack" or threat.position.distance_to(game.player.position)>180):
  game.controls.aiming=(deployable.position-game.player.position).normalized()
 for a in game.combatants:
  if not is_instance_valid(a) or a.kind!="lumberjack" or a.charge_phase not in [1,2]:continue
  var rel=game.player.position-a.position
  if rel.length()<430 and absf(rel.cross(a.charge_direction))<65:
   var side=a.charge_direction.orthogonal()
   if side.dot(move)<0:side=-side
   if not game.level.blocked(game.player.position+side*65,18):move=side
 for field in game.fields.get_children():
  if field.kind not in ["fire","strike","shell","car"]:continue
  var rel=game.player.position-field.position
  if field.kind=="car":
   if rel.length()<300 and absf(rel.cross(field.direction))<65:move=field.direction.orthogonal()
  elif rel.length()<field.radius+45:
   var escape=rel.normalized() if rel.length()>1 else Vector2.UP
   if not game.level.blocked(game.player.position+escape*60,18):move=escape
 for car in game.pursuit.vehicles:
  if not is_instance_valid(car):continue
  var rel=game.player.position-car.position
  if rel.length()<400 and absf(rel.cross(car.direction))<100:move=car.direction.orthogonal()*(1 if rel.cross(car.direction)<0 else -1)
 for shot in game.shots.get_children():
  if shot.friendly:continue
  if shot.kind!="rocket" and not game.line_clear(shot.position,game.player.position):continue
  var rel=game.player.position-shot.position
  if rel.length()<250 and shot.direction.dot(rel.normalized())>.8:
   var side=shot.direction.rotated(PI/2)
   if side.dot(move)<0:side=-side
   move=(move*.1+side).normalized()
 # Predictive controller: evaluate movement against real incoming projectiles and telegraphs.
 var best_move=Vector2.ZERO
 var best_score=-INF
 var desired=(goal-game.player.position).normalized() if game.elapsed<escape_until else route_move
 for i in range(34):
  var candidate=Vector2.from_angle(i*TAU/32) if i<32 else desired.normalized() if i==32 else Vector2.ZERO
  var predicted_velocity=candidate*225+game.player.impacts.velocity*.25
  var fraction=travel_fraction(game.player.position,game.player.position+predicted_velocity*.35,1|4)
  predicted_velocity*=fraction
  var next=game.player.position+predicted_velocity*.26
  var probe=game.player.position+candidate*8
  if not can_step(probe) or not game.line_clear(game.player.position,probe):continue
  var score=candidate.dot(desired)*3*fraction+candidate.dot(previous_move)*.25-(1.0 if candidate==Vector2.ZERO else 0.0)
  if not can_step(next):score-=8
  for enemy in game.combatants:
   if not is_instance_valid(enemy) or enemy.dead or not game.strategy.state.hostile(enemy.faction,"player"):continue
   var rel=next-enemy.position
   if game.line_clear(enemy.position,next):
    if rel.length()<160:score-=(160-rel.length())*(.25 if enemy.kind=="lumberjack" else .08)
    var separation=game.player.position-enemy.position
    var closing=enemy.velocity-predicted_velocity
    var future=clampf(separation.dot(closing)/maxf(1,closing.length_squared()),0,.55)
    var contact=(separation-closing*future).length()
    if enemy.kind=="lumberjack" and contact<105:score-=(105-contact)*.4
   if enemy.windup>0 and game.line_clear(enemy.position,next):
    for angle in ([-.19,0,.19] if enemy.kind=="engineer" else [0]):
     var direction=enemy.attack_direction.rotated(angle)
     var along=rel.dot(direction)
     if along>0 and along<650:score-=maxf(0,65-absf(rel.cross(direction)))*.16
   if enemy.kind=="lumberjack" and enemy.windup>0 and enemy.melee_attack:
    var at_release=game.player.position+predicted_velocity*enemy.windup
    if at_release.distance_to(enemy.position)<110:score-=150
   if enemy.charge_phase in [1,2]:
    var delay=enemy.charge_time if enemy.charge_phase==1 else 0.0
    for j in range(1,15):
     var future=j*.05
     var enemy_next=enemy.position+enemy.charge_direction*750*clampf(future-delay,0,.4)
     var player_next=game.player.position+predicted_velocity*future
     var contact=player_next.distance_to(enemy_next)
     if contact<85:score-=(85-contact)*4
   if enemy.charge_phase in [1,2] and rel.dot(enemy.charge_direction)>0 and rel.dot(enemy.charge_direction)<400:
    score-=maxf(0,140-absf(rel.cross(enemy.charge_direction)))*.6
  for shot in game.shots.get_children():
   if shot.friendly:continue
   if shot.kind!="rocket" and not game.line_clear(shot.position,next):continue
   var rel=game.player.position-shot.position
   var relative=shot.direction*shot.speed-predicted_velocity
   var t=clampf(rel.dot(relative)/maxf(1,relative.length_squared()),0,.6)
   var miss=(rel-relative*t).length()
   if miss<55:score-=(55-miss)*(2.0 if shot.reflected else 1.0)
  for car in game.pursuit.vehicles:
   if not is_instance_valid(car):continue
   var direction=(car.route[car.index]-car.position).normalized() if car.index<car.route.size() else car.direction
   score-=vehicle_risk(car.position,direction,440,predicted_velocity,maxf(0,1.2-car.age))
  for field in game.fields.get_children():
   if field.kind=="car":
    var direction=(field.route[field.route_index]-field.position).normalized() if field.route_index<field.route.size() else field.direction
    score-=vehicle_risk(field.position,direction,400,predicted_velocity,maxf(0,.9+field.wave_slot*1.5-field.age))
   if field.kind=="electric":
    var miss=next.distance_to(field.position)
    if miss<150:score-=(150-miss)*.4
   if field.kind in ["fire","strike","shell"]:
    var miss=next.distance_to(field.position)
    if miss<field.radius+28:score-=(field.radius+28-miss)*.14
  if score>best_score:best_score=score;best_move=candidate
 move=best_move;previous_move=move
 # Recoil is a real movement cost. Hold fire during imminent evasive movement.
 var hold_fire=false
 for shot in game.shots.get_children():
  if shot.friendly or (shot.kind!="rocket" and not game.line_clear(shot.position,game.player.position)):continue
  var rel=game.player.position-shot.position
  var relative=shot.direction*shot.speed-move*230
  var t=clampf(rel.dot(relative)/maxf(1,relative.length_squared()),0,.22)
  if (rel-relative*t).length()<60:hold_fire=true
 if threat and threat.kind=="lumberjack" and threat.position.distance_to(game.player.position)<160:hold_fire=false
 if threat and threat.tactics.reflect_window>0:hold_fire=true
 for car in game.pursuit.vehicles:
  if is_instance_valid(car) and car.position.distance_to(game.player.position)<350:hold_fire=true
 for field in game.fields.get_children():
  if field.kind=="car" and field.position.distance_to(game.player.position)<350:hold_fire=true
 game.controls.left_id=0;game.controls.right_id=-1 if hold_fire else 1;game.controls.movement=move
 if ticks%1800==0:
  var bodies=[]
  for i in range(game.player.get_slide_collision_count()):
   var other=game.player.get_slide_collision(i).get_collider()
   bodies.append(str(other.get_path())+" layer="+str(other.collision_layer)+" pos="+str(other.global_position))
  print("PLAYER BODY physics=",game.player.is_physics_processing()," mode=",game.mode," parent=",game.player.get_parent()==game.world," velocity=",game.player.velocity," impacts=",game.player.impacts.velocity," bodies=",bodies)
  print("BOT time=",game.elapsed," pos=",game.player.position," hp=",game.player.hp," money=",game.money," upgrades=",game.damage_level," objective=",npc.kind," seed=",game.world_seed," goal=",goal," move=",move," desired=",desired," waypoint=",path_points[path_index] if path_index<path_points.size() else Vector2.ZERO)
func vehicle_risk(pos:Vector2,direction:Vector2,speed:float,velocity:Vector2,delay:float)->float:
 var risk=0.0
 for j in range(1,13):
  var future=j*.05
  var rel=game.player.position+velocity*future-pos-direction*speed*maxf(0,future-delay)
  var across=absf(rel.cross(direction))
  if across<70 and absf(rel.dot(direction))<100:risk=maxf(risk,1000+(70-across)*10)
 return risk
func can_step(pos:Vector2)->bool:
 var query=PhysicsShapeQueryParameters2D.new();query.shape=body_shape;query.transform=Transform2D(0,pos);query.collision_mask=1|4
 return game.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty()
func travel_fraction(from:Vector2,to:Vector2,mask=1)->float:
 var query=PhysicsShapeQueryParameters2D.new();query.shape=body_shape;query.transform=Transform2D(0,from);query.motion=to-from;query.collision_mask=mask
 var result=game.get_world_2d().direct_space_state.cast_motion(query)
 return result[0]
func can_travel(from:Vector2,to:Vector2)->bool:return travel_fraction(from,to)>.999
func safe_direction(goal:Vector2)->Vector2:
 var planner=game.level.planner;planner.rebuild(game.level)
 if planner.grid==null:return game.navigate_to(game.player.position,goal)
 if nav==null or nav_revision!=game.level.nav_revision or game.elapsed-nav_time>.8 or game.elapsed<nav_time:
  if nav==null or nav_revision!=game.level.nav_revision or game.elapsed<nav_time:path_points.clear()
  path_points.clear()
  nav_time=game.elapsed;nav_revision=game.level.nav_revision
  var original=planner.grid
  nav=AStarGrid2D.new();nav.region=original.region;nav.cell_size=original.cell_size;nav.offset=original.offset;nav.diagonal_mode=original.diagonal_mode;nav.update()
  for y in range(nav.region.position.y,nav.region.end.y):
   for x in range(nav.region.position.x,nav.region.end.x):
    var cell=Vector2i(x,y)
    if original.is_point_solid(cell):nav.set_point_solid(cell,true)
  # Persistent scheduled civilians can stand at work posts; plan around their bodies.
  var civilians=[game.keeper]
  for chunk in game.level.loaded.values():civilians.append_array(chunk.npcs)
  for civilian in civilians:
   if not is_instance_valid(civilian) or not civilian.visible or civilian.position.distance_to(goal)<100:continue
   var base=planner.cell_at(civilian.position)
   for y in range(-2,3):
    for x in range(-2,3):
     var cell=base+Vector2i(x,y)
     if nav.is_in_boundsv(cell) and planner.center(cell).distance_to(civilian.position)<36:nav.set_point_solid(cell,true)
  for actor in game.combatants:
   if not is_instance_valid(actor) or actor.dead or actor.position.distance_to(game.player.position)>700 or not game.line_clear(game.player.position,actor.position):continue
   var base=planner.cell_at(actor.position)
   for y in range(-16,17):
    for x in range(-16,17):
     var cell=base+Vector2i(x,y)
     if not nav.is_in_boundsv(cell) or nav.is_point_solid(cell):continue
     var distance=planner.center(cell).distance_to(actor.position)
     if distance<310:nav.set_point_weight_scale(cell,maxf(nav.get_point_weight_scale(cell),1+(1-distance/310.0)*12))
 if game.player.position.distance_to(goal)<50 and can_travel(game.player.position,goal):return (goal-game.player.position).normalized()
 if path_points.is_empty() or goal.distance_to(path_goal)>60 or (path_index<path_points.size() and path_points[path_index].distance_to(game.player.position)>120):
  path_goal=goal
  var source_cell=planner.cell_at(game.player.position)
  var from=planner.free_cell(source_cell)
  if from!=source_cell:
   var best=INF
   for y in range(-5,6):
    for x in range(-5,6):
     var cell=source_cell+Vector2i(x,y)
     if not nav.is_in_boundsv(cell) or nav.is_point_solid(cell):continue
     var distance=game.player.position.distance_squared_to(planner.center(cell))
     if distance<best and can_travel(game.player.position,planner.center(cell)):from=cell;best=distance
   if best==INF:return Vector2.ZERO
  var to=planner.free_cell(planner.cell_at(goal).clamp(nav.region.position,nav.region.end-Vector2i.ONE))
  if from.x==-999 or to.x==-999:return game.navigate_to(game.player.position,goal)
  path_points=nav.get_point_path(from,to,true);path_index=0
  if path_points.size()<=1:
   var best=INF
   var recovered=PackedVector2Array()
   for y in range(-5,6):
    for x in range(-5,6):
     var cell=source_cell+Vector2i(x,y)
     if not nav.is_in_boundsv(cell) or nav.is_point_solid(cell):continue
     var dist=game.player.position.distance_squared_to(planner.center(cell))
     if dist>=best or not can_travel(game.player.position,planner.center(cell)):continue
     var candidate_path=nav.get_point_path(cell,to,true)
     if candidate_path.size()>1:best=dist;recovered=candidate_path
   if not recovered.is_empty():path_points=recovered
  if path_points.size()>1 and can_travel(game.player.position,path_points[1]):path_index=1
 while path_index<path_points.size() and game.player.position.distance_to(path_points[path_index])<7:path_index+=1
 if path_index<path_points.size():return (path_points[path_index]-game.player.position).normalized()
 path_points.clear()
 return game.navigate_to(game.player.position,goal)

func end(code):
 finishing=true;physics_frame.disconnect(step);game.queue_free();call_deferred("close",code)
func close(code):
 await create_timer(.6).timeout;OS.delay_msec(250);await process_frame;quit(code)
