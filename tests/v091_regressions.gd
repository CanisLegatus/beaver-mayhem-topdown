extends SceneTree
const Game=preload("res://scripts/game.gd")
const W=preload("res://scripts/strategy/war_balance.gd")
const Aim=preload("res://scripts/combat/aim_solution.gd")
const Store=preload("res://scripts/investigation/save_store.gd")
var game
var failures=0
func _initialize():call_deferred("run")
func frames(n):
 for i in range(n):await physics_frame
func check(ok,msg):
 if ok:print("PASS ",msg)
 else:failures+=1;push_error("FAIL "+msg)
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true
 game.level.set_process(false);game.strategy.set_process(false)
 var rt=game.strategy;var s=rt.state
 game.set_immortal(true);var hp=game.player.hp;game.player.damage(10000)
 check(game.player.hp==hp and not game.player.dead,"menu immortality blocks lethal damage")
 game.set_immortal(false);game.player.hit_grace=0;game.player.damage(1)
 check(game.player.hp==hp-1,"immortality can be switched off")
 game.set_immortal(true);game.grant_test_money();check(game.money==1000000,"test cash sets one million")
 game.view.open_test_options("paused");check(game.mode=="test_options" and game.view.panel.get_child_count()>4,"test options menu is wired")
 game.resume();game.player.position=Vector2(2000,11640);game.level.stream_at(game.player.position,true)
 rt.update_presence();rt.update_transport();await frames(2)
 for a in game.combatants:a.set_physics_process(false)
 var a=game.create_enemy("engineer",Vector2(1900,11640));a.strategic_id="impulse-regression";a.strategic_ai_clock=100;a.motion_velocity=Vector2.ZERO;a.set_physics_process(false)
 a.receive_impulse(Vector2.RIGHT*W.LOG_KNOCKBACK);var origin=a.position;var fastest=0.0
 for i in range(12):
  a._physics_process(1.0/60);fastest=maxf(fastest,a.velocity.length())
 check(fastest<=W.IMPACT_LIMIT+1 and a.position.distance_to(origin)<55,"one log impulse decays without accumulating between AI decisions")
 a.receive_impulse(Vector2.RIGHT*10000);check(a.impacts.velocity.length()<=W.IMPACT_LIMIT+1,"stacked impulses have a hard bound")
 a.impacts.velocity=Vector2.ZERO;a.tactics.dash=.22;a.tactics.dash_direction=Vector2.RIGHT;a.strategic_ai_clock=100
 for i in range(15):a._physics_process(1.0/60)
 check(a.tactics.dash==0 and fastest<W.UNIT_MOTION.engineer.dodge,"engineer dodge timer advances every physics frame")
 var lumber=game.create_enemy("lumberjack",Vector2(2000,11540));lumber.strategic_id="charge-regression";lumber.home_cell=Vector2i(2,14);lumber.operation_id="patrol:zone-0-4";lumber.charge_clock=0;lumber.set_physics_process(false)
 # An enemy visible in open street gives the real strategic combat motor a charge opportunity.
 var enemy=game.create_enemy("engineer",Vector2(2000,11740));enemy.faction="spacex";enemy.set_physics_process(false)
 lumber.faction="redneck"
 var crowd=game.combatants;var cars=rt.vehicle_nodes
 game.combatants=[lumber,enemy];rt.vehicle_nodes={}
 rt.battle.update(lumber,.1)
 game.combatants=crowd;rt.vehicle_nodes=cars
 check(lumber.charge_phase==1,"provincial lumberjack can start the charge")
 lumber.combat_target=enemy
 for i in range(100):lumber._physics_process(1.0/60)
 check(lumber.charge_phase!=1,"charge warning progresses independently of AI cadence")
 check(W.UNIT_MOTION.engineer.sprint<preload("res://scripts/balance.gd").PLAYER_SPEED,"engineer running speed stays below the player")
 a.queue_free();lumber.queue_free();enemy.queue_free();await frames(2)
 rt.sync();var ids=rt.soldiers.keys();var nodes={};var wounds={}
 for id in ids:nodes[id]=rt.soldiers[id].get_instance_id();wounds[id]=rt.soldiers[id].hp
 var shot=game.launch(game.player.position+Vector2(0,-30),Vector2.UP,"axe",false,"spacex");var shot_age=shot.age
 game.mode="map";rt._process(.5);rt.update_presence();rt.update_transport();await frames(4)
 var same=true
 for id in ids:
  if not is_instance_valid(rt.soldiers.get(id)) or rt.soldiers[id].get_instance_id()!=nodes[id]:same=false
 check(same and not ids.is_empty(),"opening the live map retains the exact physical soldier nodes")
 check(is_instance_valid(shot) and shot.age>shot_age,"projectiles keep simulating in the live map")
 game.mode="strategy";rt.update_presence();check(ids.all(func(id):return is_instance_valid(rt.soldiers.get(id))),"command panel retains physical soldiers")
 game.resume();rt.set_process(false)
 var record=rt.soldier_records[ids[0]];var body=rt.soldiers[ids[0]];body.position=Vector2(2020,11640);body.hp=maxi(1,body.hp-3);body.cooldown=.73;body.charge_clock=2.3;body.tactics.dash=.12;body.motion_velocity=Vector2(10,0);rt.sync()
 var exact=body.position;var saved_hp=body.hp
 rt.virtualize_all();await frames(2);rt.update_presence()
 var restored=rt.soldiers.get(record.id)
 check(is_instance_valid(restored) and restored.position==exact and record.position==exact and restored.hp==saved_hp and is_equal_approx(restored.cooldown,.73) and is_equal_approx(restored.tactics.dash,.12),"stream reentry restores exact position, wounds and motor phase inside the camera")
 for actor in game.combatants:actor.set_physics_process(false)
 var zone=s.key(Vector2i(game.player.position/800));var territory=s.territories[zone]
 var extras=[]
 for i in range(15):
  var extra=s.soldier(territory.owner,"reserve-regression",game.player.position+Vector2((i-7)*40,-100));territory.militia.append(extra);extras.append(extra)
 s.report_attack(zone,game.player.position);rt.update_presence()
 var reserve_nodes={};var reserves=0
 for r in extras:
  var actor=rt.soldiers.get(r.id)
  if is_instance_valid(actor):reserve_nodes[r.id]=actor.get_instance_id();actor.set_physics_process(false)
  if is_instance_valid(actor) and actor.get_meta("reserve",false):reserves+=1
 check(reserve_nodes.size()==extras.size() and reserves==0 and extras.all(func(r):return s.battles.battles["patrol:"+zone].active.has(r.id)),"all physically present soldiers can join battle regardless of the old cap")
 s.battles.battles["patrol:"+zone].status="Ended";rt.update_presence()
 check(extras.all(func(r):return is_instance_valid(rt.soldiers.get(r.id)) and rt.soldiers[r.id].get_instance_id()==reserve_nodes[r.id]),"ending a battle returns the same bodies to patrol")
 var far={"id":"far-motion","kind":"lumberjack","position":Vector2.ZERO,"cooldowns":{},"motion":{"charge_phase":2,"charge_time":.1,"charge_clock":0.0,"charge_direction":Vector2.RIGHT,"age":10.0,"windup":0.0}}
 s.motion.age(far,.2)
 check(is_equal_approx(far.position.x,preload("res://scripts/balance.gd").CHARGE_SPEED*.1) and far.motion.age==10.2 and far.motion.charge_phase==3,"offscreen motion advances the saved charge continuously instead of resetting its phase")
 var transfer_state=preload("res://scripts/strategy/world_state.gd").new();transfer_state.setup(game.level.model)
 var transfer_zone=transfer_state.territories.values().filter(func(t):return t.id!="frontier")[0]
 var survivor=transfer_zone.militia[0]
 var completed={"id":"transfer-regression","status":"Assaulting","target":transfer_zone.id,"faction":"spacex","soldiers":[],"defenders":[survivor],"paid":false}
 survivor["physical"]=true;completed["physical"]=false
 var survivor_hp=survivor.hp;transfer_state.resolve_offscreen(completed)
 check(completed.status=="Assaulting" and survivor.hp==survivor_hp,"a physical participant independently vetoes abstract casualty resolution")
 survivor.physical=false
 transfer_state.finish(completed);survivor.hp-=2
 check(transfer_zone.militia[0].hp==survivor.hp and completed.defenders.is_empty(),"operation completion transfers the canonical soldier record without cloning it")
 var rel=Vector2(300,0);var target_v=Vector2(0,100);var t=Aim.intercept_time(rel,target_v,600)
 check(t>0 and absf((rel+target_v*t).length()-600*t)<.01,"predictive aim solves the interception equation")
 var shooter=restored;shooter.kind="beaver";shooter.position=game.player.position-Vector2(250,0);shooter.observed_velocity=Vector2(0,100)
 var variants={};var lead=true
 for i in range(200):
  var plan=Aim.plan(shooter,game.player,.3);variants[plan.variant]=true
  if plan.direction.y<=0:lead=false
 check(lead and variants.size()==3,"throws lead a moving target and include aimed, short and long variants")
 shooter.kind=record.kind;shooter.position=exact
 var finite=game.launch(Vector2(2000,11600),Vector2.RIGHT,"axe",false,"redneck");finite.max_distance=32;finite.set_physics_process(false);finite._physics_process(.2)
 check(finite.spent and is_equal_approx(finite.travelled,32),"short throws really land at their planned distance")
 var civ=game.level.model.civilians;var indoor=true;var residential=true
 for person in game.level.model.investigation.people.values():
  if not person.has("home_building"):continue
  if civ.buildings[person.home_building].type not in ["house","cabin","mansion"]:residential=false
  var point=civ.home_point(person)
  if not civ.buildings[person.home_building].rect.has_point(point):indoor=false
  if person.get("service","")!="" and not civ.buildings[person.workplace].rect.has_point(civ.work_point(person)):indoor=false
 check(residential and indoor,"resident homes are residential and home/service destinations are indoors")
 var reachable=true;var destinations=0
 for person in game.level.model.investigation.people.values():
  if not person.has("home_building"):continue
  var point=civ.home_point(person)
  if not game.level.loaded.has(Vector2i(point/800)):continue
  var entrance=civ.door(civ.buildings[person.home_building])
  if not game.level.planner.clear_body(game.level,entrance,point) and game.level.planner.path(game.level,entrance,point).is_empty():reachable=false
  destinations+=1
 check(reachable and destinations>0,"loaded homes have a real navigable route through their door")
 # Use an actual persistent fleet asset and a wounded soldier owned by an operation.
 var vehicle=s.fleet.vehicles.values().filter(func(v):return v.status=="Parked" and v.role=="infantry")[0]
 var unit=s.soldier(vehicle.faction,"boarding-regression",s.boarding_point(vehicle)+Vector2(150,0));unit.hp=23
 var operation={"id":"boarding-regression","source":vehicle.home,"target":vehicle.home,"faction":vehicle.faction,"soldiers":[unit],"defenders":[],"purpose":"reinforce","status":"Traveling","route":[],"route_index":0,"position":vehicle.position}
 s.operations[operation.id]=operation
 s.bind_troop_vehicles(operation,[s.territories[vehicle.home].base.road_entry]);vehicle=s.fleet.vehicles[unit.boarding_vehicle]
 var parked=vehicle.position;s.fleet.advance(3)
 check(not unit.aboard and vehicle.status=="Loading" and vehicle.position==parked,"truck waits for the real soldier to walk to its boarding point")
 var previous=unit.position;var bounded=true
 for i in range(1200):
  s.advance_motors(.1)
  if unit.position.distance_to(previous)>W.UNIT_MOTION[unit.kind].sprint*.1+.01:bounded=false
  previous=unit.position
  if unit.aboard:break
 check(unit.aboard and bounded and unit.hp==23 and operation.soldiers[0].id==unit.id,"boarding preserves the same wounded soldier after bounded walking")
 s.fleet.advance(3);check(vehicle.status=="Traveling","loaded truck departs only after actual boarding")
 vehicle.physical=false
 for i in range(1200):
  s.fleet.advance(.1)
  if operation.status=="Completed":break
 var delivered=s.territories[vehicle.home].militia.filter(func(r):return r.id==unit.id)
 check(operation.status=="Completed" and delivered.size()==1 and delivered[0].hp==23 and not delivered[0].aboard,"actual vehicle arrival unloads each original soldier once")
 game.mode="paused";rt.sync();var path="user://v091-regression-save.dat";var store=Store.new()
 check(store.save_game(game,path)==OK,"save persists updated motor records and test options atomically")
 var file=FileAccess.open(path,FileAccess.READ);var data=file.get_var(false);file.close()
 check(data.test_options.immortal and data.money==1000000 and Store.VERSION==4,"test options use backward-compatible save format 4")
 check(store.load_game(game,path)==OK and game.immortal and game.money==1000000,"save reload restores cheats and persistent world")
 DirAccess.remove_absolute(path)
 print("V091_REGRESSIONS failures=",failures)
 game.queue_free();await frames(3);quit(failures)
