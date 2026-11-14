extends SceneTree
const Game=preload("res://scripts/game.gd")
const B=preload("res://scripts/balance.gd")
var game
var errors=0
var checks=0
var origin=Vector2.ZERO
func _initialize():call_deferred("run")
func check(ok,msg):
 checks+=1
 if ok:print("PASS ",msg)
 else:errors+=1;push_error("FAIL "+msg)
func frames(n):
 for i in range(n):await physics_frame
func clean():
 for a in game.combatants:
  if is_instance_valid(a):a.queue_free()
 for a in game.fields.get_children():a.queue_free()
 for s in game.shots.get_children():s.queue_free()
 game.level.active_enemies.clear();game.combatants.clear()
 game.player.hp=75;game.player.hit_grace=0;game.player.dead=false;game.mode="playing";game.player.set_physics_process(false)
 await frames(3)
func enemy(type,pos):
 var a=game.create_enemy(type,pos);a.alerted=true;a.last_seen=game.player.position;a.visible_target=true
 return a
func run():
 game=Game.new();root.add_child(game);game.start_level(42);game.view.panel.hide();game.sound.muted=true
 game.strategy.virtualize_all();game.strategy.clock=100000;game.strategy.state.tick_interval=1000000
 for a in game.strategy.state.FACTIONS:
  for b in game.strategy.state.FACTIONS:
   if a!=b:game.strategy.state.treaties[game.strategy.state.pair(a,b)]={"kind":"Military Access","until":1000000.0}

 origin=Vector2(5200,6040);game.player.position=origin;game.level.stream_at(origin,true);game.camera.reset_smoothing()
 # Empty a real chunk's geometry for isolated physics fixtures only.
 for node in game.level.loaded.values():
  for child in node.get_children():
   if child is StaticBody2D or child.has_method("blocked"):child.queue_free()
  node.props=[];node.buildings=[]
 await clean()
 check(B.FIRE_INTERVAL>.22 and B.FIRE_INTERVAL/(1+B.MAX_UPGRADES*B.RATE_STEP)>.35,"weapon and max shop rate remain deliberate")
 game.player.set_physics_process(true);game.player.aim=Vector2.RIGHT
 game.controls.right_id=1;game.controls.aiming=Vector2.RIGHT
 var before=game.player.position
 await frames(4);game.controls.reset()
 check(game.player.position.x<before.x and game.player.recoil>0,"real shot pushes beaver backward and animates recoil")
 game.player.set_physics_process(false);game.player.position=origin
 await clean()
 var lumber=enemy("lumberjack",origin+Vector2(180,0));lumber.set_physics_process(false)
 lumber.tactics.reflect_window=.3
 game.launch(origin,Vector2.RIGHT,"log",true);var log=game.shots.get_child(-1)
 await frames(20)
 check(is_instance_valid(log) and log.reflected and not log.friendly and log.direction.x<0,"counter changes real projectile team and reverses ordinary trajectory")
 await frames(18)
 check(game.player.hp==75-B.LOG_DAMAGE and lumber.hp==lumber.max_hp,"reflected log actually hits player without damaging reflector")
 game.launch(origin,Vector2.RIGHT,"log",true);await frames(20)
 check(lumber.dead,"reflection cooldown leaves lumberjack vulnerable to next log")
 await clean()
 var targets=[]
 for i in range(6):
  var a=enemy("lumberjack",origin+Vector2.from_angle(i*TAU/6)*210)
  a.tactics.evade_clock=0;targets.append(a)
 var points=[]
 for a in targets:points.append(a.tactics.target(.2))
 check(points[0].distance_to(points[1])>40 and points[2].distance_to(points[3])>40,"group chooses distinct varied flanking positions")
 var a=targets[0];a.set_physics_process(false);a.tactics.evade_clock=0;a.tactics.reflect_clock=10
 game.launch(a.position-Vector2(120,0),Vector2.RIGHT,"log",true)
 check(a.tactics.react(.1) and a.tactics.dash>0 and absf(a.velocity.y)>100,"approaching log triggers actual lateral evasion")
 a.charge_clock=0;a.visible_target=true;a.windup=0;a.tactics.dash=0
 a.update_enemy(.1)
 check(a.charge_phase==1 and a.velocity==Vector2.ZERO,"lethal charge has stationary readable warning")
 a.update_charge(B.CHARGE_WINDUP+.01)
 a.update_charge(.01)
 check(a.velocity.length()==B.CHARGE_SPEED,"charge uses finite fast motion instead of teleportation")
 a.update_charge(1)
 check(a.charge_phase==3,"missed charge enters vulnerable recovery")
 await clean()
 var victim=enemy("engineer",origin+Vector2(100,0));victim.hp=300;victim.max_hp=300;victim.set_physics_process(false)
 var other=enemy("engineer",origin+Vector2(160,0));other.hp=300;other.max_hp=300;other.cooldown=100
 victim.set_physics_process(true);victim.cooldown=100
 game.launch(origin,Vector2.RIGHT,"log",true)
 await frames(24)
 check(victim.position.x>origin.x+100 and other.hp<300,"physical log knockback transfers damage and impulse to second enemy")
 var hp=other.hp;victim.impacts.velocity=Vector2.ZERO;other.impacts.velocity=Vector2.ZERO
 await frames(10)
 check(other.hp==hp,"resting contact cannot repeatedly deal collision damage")
 await clean()
 var engineer=enemy("engineer",origin+Vector2(-220,0));engineer.set_physics_process(false)
 engineer.windup=.01;engineer.attack_direction=Vector2.RIGHT
 engineer.update_enemy(.02)
 check(game.shots.get_child_count()==3,"engineer releases three separate fan projectiles")
 var dirs=[]
 for s in game.shots.get_children():dirs.append(s.direction)
 check(dirs[0]!=dirs[1] and dirs[1]!=dirs[2],"fan has three distinct non-homing trajectories")
 # Real obstacle blocks every fan lane; hostility survives and the engineer repositions.
 for s in game.shots.get_children():s.queue_free()
 var wall=StaticBody2D.new();wall.position=origin+Vector2(-100,0);wall.collision_layer=1
 var shape=CollisionShape2D.new();var rectangle=RectangleShape2D.new();rectangle.size=Vector2(12,130);shape.shape=rectangle;wall.add_child(shape);game.world.add_child(wall)
 await frames(3)
 engineer.cooldown=0;engineer.windup=0;engineer.perception_clock=0;engineer.update_enemy(.2)
 check(game.shots.get_child_count()==0 and engineer.alerted and engineer.velocity.length()>0,"blocked engineer retains memory and moves instead of firing fan into wall")
 wall.queue_free();await frames(3);engineer.visible_target=true
 engineer.abilities.turret_clock=0;engineer.abilities.update(.01)
 engineer.abilities.turret_clock=0;engineer.abilities.update(.01)
 engineer.abilities.turret_clock=0;engineer.abilities.update(.01)
 check(game.fields.count("turret",engineer)==2,"engineer cannot exceed two active turrets")
 for s in game.shots.get_children():s.queue_free()
 await frames(190)
 check(game.fields.count("shell")>0 or game.fields.count("fire")>0,"deployed turret produces delayed explosive attacks")
 await clean()
 engineer=enemy("engineer",origin+Vector2(-220,0));engineer.set_physics_process(false)
 var ally=enemy("lumberjack",origin+Vector2(-80,0));ally.set_physics_process(false)
 var drone=game.fields.spawn("guard",engineer.position,engineer)
 await frames(50)
 check(ally.shield_time>0 and not is_instance_valid(drone),"support drone reaches ally and grants finite shield")
 var shield_hp=ally.hp
 game.launch(origin,Vector2.LEFT,"log",true);await frames(12)
 check(ally.hp==shield_hp and ally.shield_time==0,"one-hit shield consumes one real log without HP damage")
 game.launch(origin,Vector2.LEFT,"log",true);await frames(12)
 check(ally.hp<shield_hp,"next log passes broken personal shield")
 var electric=game.fields.spawn("electric",origin+Vector2(35,0),engineer)
 await frames(4)
 check(game.player.slow_time>0 and game.player.hp<75,"electric drone damages and applies bounded slow")
 electric.damage(999);game.player.set_physics_process(true);await frames(85);game.player.set_physics_process(false)
 check(game.player.slow_time<=0,"slow expires after drone is destroyed")
 var fire=game.fields.spawn("fire",game.player.position,engineer)
 var hp_before=game.player.hp;await frames(4)
 check(game.player.hp<hp_before,"temporary fire deals actual periodic damage")
 fire.age=B.FIRE_LIFETIME+.1;await frames(3)
 check(not is_instance_valid(fire),"fire expires and frees its object")
 engineer.damage(999);await frames(3)
 check(game.fields.count("turret")==0 and game.fields.count("electric")==0,"owner death removes dependent deployables")
 await clean()
 var musk=enemy("musk",origin+Vector2(-200,0));musk.set_physics_process(false)
 var area=game.fields.spawn("shield",musk.position,musk)
 game.launch(musk.position+Vector2(150,0),Vector2.LEFT,"log",true);await frames(15)
 check(musk.hp==musk.max_hp,"area shield intercepts incoming real log")
 area.age=area.lifetime+.1;await frames(3)
 check(not is_instance_valid(area),"orbital shield has finite lifetime")
 for pattern in range(3):
  game.fields.orbital(musk,pattern)
  check(game.fields.count("strike")==7,"orbital pattern %d creates seven telegraphed zones"%pattern)
  var hp_start=game.player.hp;await frames(25)
  check(game.player.hp==hp_start,"orbital pattern %d cannot deal damage before warning expires"%pattern)
  if pattern==0:
   game.player.hp=100000
   await frames(105)
   check(game.player.hp<100000 and game.fields.count("fire")>0,"orbital warning resolves into real area damage and finite fires")
   game.player.hp=75
  for field in game.fields.get_children():field.queue_free()
  await frames(2)
 # Route fixture on actual preserved crossroads, streamed neighboring chunks.
 game.player.position=Vector2(5200,6040);musk.last_seen=game.player.position
 var amount=game.fields.convoy(musk)
 check(amount==2,"Musk summons multiple validated routes from different directions")
 var s=game.strategy.state;var transport_ids=[];var passenger_ids={}
 for o in s.operations.values():
  if o.get("purpose","")=="reinforce" and o.status=="Traveling":
   transport_ids.append_array(o.vehicle_ids)
   for r in o.soldiers:passenger_ids[r.id]=r.hp
 check(transport_ids.size()>=2 and passenger_ids.size()>0,"Musk radio boards existing garrisons in finite transports")
 var fleet_size=s.fleet.vehicles.size();var total_before=0
 for o in s.operations.values():
  if o.get("purpose","")=="reinforce":total_before+=o.soldiers.size()
 for tick in range(800):s.advance(.5)
 var delivered=0
 for t in s.territories.values():
  for r in t.militia:
   if passenger_ids.has(r.id) and r.hp==passenger_ids[r.id]:delivered+=1
 check(delivered==total_before,"arriving radio reinforcements retain original IDs and wounds")
 check(s.fleet.vehicles.size()==fleet_size and transport_ids.all(func(id):return s.fleet.vehicles[id].status=="Parked"),"radio convoy returns the same finite vehicles for reuse")
 # Existing combat-car contact remains lethal; strategic fleet damage is covered separately.
 game.player.hp=75
 var car=game.fields.spawn("car",game.player.position-Vector2(150,0),musk)
 car.route=[car.position,car.position+Vector2(500,0),car.position+Vector2(1000,0)];car.route_index=1;car.age=1
 await frames(30)
 check(game.player.dead,"actual moving car collision is lethal")
 await clean()
 for i in range(80):game.fields.spawn("fire",origin,musk)
 check(game.fields.get_child_count()<=B.HAZARD_CAP,"global hazard budget prevents unbounded object growth")
 print("TACTICAL RESULT ",checks-errors,"/",checks)
 game.queue_free();await frames(4);await create_timer(.5).timeout;OS.delay_msec(250);await frames(3);quit(1 if errors else 0)
