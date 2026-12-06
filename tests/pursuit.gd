extends SceneTree
const Game=preload("res://scripts/game.gd")
const B=preload("res://scripts/balance.gd")
var game
var errors=0
var passed=0
var origin=Vector2(5200,6040)
func _initialize():call_deferred("run")
func frames(n):
 for i in range(n):await physics_frame
func check(value,msg):
 if value:passed+=1;print("PASS ",msg)
 else:errors+=1;push_error("FAIL "+msg)
func clear_fixture():
 for a in game.combatants:
  if is_instance_valid(a):a.queue_free()
 game.combatants.clear();game.level.active_enemies.clear()
 for car in game.pursuit.vehicles:
  if is_instance_valid(car):car.queue_free()
 game.pursuit.vehicles.clear();game.pursuit.groups.clear();game.pursuit.members.clear();game.pursuit.trail.clear()
 for field in game.fields.get_children():field.queue_free()
 for shot in game.shots.get_children():shot.queue_free()
func open_area():
 for chunk in game.level.loaded.values():
  for node in chunk.get_children():node.queue_free()
  chunk.props.clear();chunk.buildings.clear();chunk.npcs.clear()
  chunk.nav.fill_solid_region(chunk.nav.region,false)
 game.level.nav_revision+=1
func enemy(type,pos,group="test"):
 var a=game.create_enemy(type,pos);a.home_cell=Vector2i(pos/800)
 game.level.active_enemies.append(a);game.pursuit.register(a,group)
 a.charge_clock=100;a.abilities.turret_clock=100;a.abilities.drone_clock=100;a.abilities.radio_clock=100;a.abilities.orbital_clock=100
 return a
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.start_level(73421);game.resume();game.sound.muted=true
 game.strategy.virtualize_all();game.strategy.clock=100000;game.strategy.state.tick_interval=1000000
 for a in game.strategy.state.FACTIONS:
  for b in game.strategy.state.FACTIONS:
   if a!=b:game.strategy.state.treaties[game.strategy.state.pair(a,b)]={"kind":"Military Access","until":1000000.0}

 game.player.position=origin;game.level.stream_at(origin,true);game.camera.reset_smoothing();game.player.set_physics_process(false);game.player.hp=100000;game.player.max_hp=100000
 game.level.set_process(false) # Isolate fixtures from unrelated new populations during scripted camera moves.
 clear_fixture();open_area();await frames(3)
 var a=enemy("engineer",origin-Vector2(650,0));game.pursuit.alert(a,origin)
 await frames(10)
 check(a.state=="Sprint" and a.velocity.length()>B.PLAYER_SPEED,"lost-screen enemy sprints faster than player with weapon lowered")
 check(a.windup==0 and game.shots.get_child_count()==0,"sprint does not fire while closing distance")
 var before=a.position.distance_to(origin);await frames(100)
 check(a.position.distance_to(origin)<before-160,"sprint physically closes distance")
 check(a.state!="Sprint","enemy returns to tactical combat on reaching screen")
 clear_fixture();await frames(2)
 a=enemy("lumberjack",origin+Vector2(60,0),"sprint-melee")
 a.set_physics_process(false);game.pursuit.alert(a,origin);a.state="Sprint";a.charge_clock=0
 game.pursuit.groups["sprint-melee"].pickup=origin+Vector2(700,0)
 a.update_enemy(.016)
 check(a.state!="Sprint" and a.windup==0 and a.charge_phase==0 and a.cooldown>=B.SPRINT_ATTACK_RECOVERY,"pickup sprint ends before close combat and cannot immediately start melee or charge")
 clear_fixture();await frames(2)
 a=enemy("lumberjack",origin-Vector2(180,0),"leader");a.aim=Vector2.RIGHT
 var ally=enemy("engineer",origin-Vector2(700,0),"neighbors");ally.aim=Vector2.LEFT
 await frames(16)
 check(a.alerted and not ally.alerted,"sighting does not warn a nearby different squad")
 check(not game.pursuit.groups["neighbors"].alerted and game.pursuit.groups["neighbors"].contact< -99,"neighbor gets neither contact nor player trail")
 var squadmate=enemy("engineer",origin+Vector2(800,0),"leader");squadmate.set_physics_process(false)
 game.pursuit.alert(a,origin)
 check(squadmate.alerted and squadmate.last_seen==origin,"same squad shares contact even beyond former alarm radius")
 clear_fixture();await frames(2)
 a=enemy("engineer",origin+Vector2(-250,0),"volley");ally=enemy("engineer",origin+Vector2(250,0),"volley")
 a.set_physics_process(false);ally.set_physics_process(false);game.pursuit.alert(a,origin)
 a.update_enemy(.2);ally.update_enemy(.2)
 check(a.windup>0 and ally.windup==0,"squad staggers first ranged windups instead of releasing an unreadable simultaneous volley")
 await frames(22);ally.update_enemy(.2)
 check(ally.windup>0,"waiting squad member gets its attack opportunity after short coordination interval")
 clear_fixture();await frames(2)
 a=enemy("engineer",origin+Vector2(250,80));a.aim=Vector2.RIGHT;a.set_physics_process(false)
 game.launch(origin,Vector2.RIGHT,"log",true);await frames(38)
 check(a.alerted and a.hp==a.max_hp,"near-miss swept projectile alerts an unhit unaware enemy")
 clear_fixture();await frames(2)
 # A single step crosses the screen edge: no collision/alarm beyond it.
 var view=game.get_viewport_rect()
 var canvas=game.shots.get_viewport_transform()
 var edge=game.shots.to_local(canvas.affine_inverse()*(view.get_center()+Vector2(view.size.x*.5,0)))
 a=enemy("engineer",edge+Vector2(150,0),"offscreen");a.set_physics_process(false)
 game.launch(edge-Vector2(20,0),Vector2.RIGHT,"log",true)
 var shot=game.shots.get_child(game.shots.get_child_count()-1)
 shot._physics_process(.5)
 check(shot.spent and shot.is_queued_for_deletion(),"player projectile disappears in the step it crosses camera edge")
 check(not a.alerted and a.hp==a.max_hp,"clipped shot cannot hit or alert enemy beyond camera edge")
 clear_fixture();await frames(2)
 game.launch(edge+Vector2(20,0),Vector2.LEFT,"log",true)
 shot=game.shots.get_child(game.shots.get_child_count()-1)
 shot._physics_process(.016)
 check(shot.spent and shot.is_queued_for_deletion(),"already offscreen player shot disappears even when flying back into view")
 clear_fixture();await frames(2)
 a=enemy("engineer",origin+Vector2(350,0),"hidden-alarm");a.set_physics_process(false)
 game.level.solid(Rect2(origin+Vector2(100,-180),Vector2(35,360)))
 var alarm_wall=game.level.get_child(game.level.get_child_count()-1)
 await frames(2)
 game.pursuit.near_miss(a.position-Vector2(40,30),a.position+Vector2(40,-30))
 check(a.alerted and a.last_seen.distance_to(origin)>200 and game.pursuit.groups["hidden-alarm"].contact< -99,"unseen near-miss raises local alarm without revealing player behind wall")
 var local_alarm=a.last_seen;game.pursuit.update_groups(.25)
 check(a.last_seen==local_alarm and game.pursuit.groups["hidden-alarm"].contact< -99,"unconfirmed alarm cannot bootstrap omniscient recorded-trail tracking")
 a.damage(1)
 check(a.last_seen==local_alarm and game.pursuit.groups["hidden-alarm"].contact< -99,"unseen damage preserves local last-known information instead of hidden current player position")
 alarm_wall.queue_free();game.level.nav_revision+=1
 clear_fixture();await frames(2)
 a=enemy("engineer",origin+Vector2(600,0));a.set_physics_process(false)
 ally=enemy("lumberjack",origin+Vector2(750,0),"other");ally.set_physics_process(false)
 a.damage(1)
 check(a.alerted and not ally.alerted,"damage wakes only target squad outside visual detection")
 var id=a.pursuit_id;var hp=a.hp;var money=game.money;var kills=game.kills
 a.abilities.waves=1;a.abilities.radio_clock=19;a.cooldown=.8;a.charge_clock=7.0;a.tactics.reflect_clock=3.0
 game.pursuit.virtualize(a);await frames(2)
 check(game.pursuit.members[id].hp==hp and game.pursuit.members[id].waves==1,"unloaded record retains health and finite reinforcement budget")
 check(game.money==money and game.kills==kills and game.coins.is_empty(),"virtualization awards no money kills or loot")
 var restored=game.pursuit.materialize(id,origin+Vector2(700,0))
 check(is_instance_valid(restored) and restored.pursuit_id==id and restored.hp==hp,"same identity and health return outside viewport")
 check(restored.cooldown==.8 and restored.charge_clock==7.0 and restored.tactics.reflect_clock==3.0,"streaming retains attack charge and counter vulnerability cooldowns")
 check(restored.abilities.waves==1 and restored.abilities.radio_clock==19,"rematerialization preserves ability cooldown and budget")
 restored.damage(9999);await frames(2)
 check(game.pursuit.members[id].dead and game.pursuit.materialize(id,origin+Vector2(700,0))==null,"confirmed kill cannot respawn or duplicate its reward")
 clear_fixture();await frames(2)
 a=enemy("engineer",origin-Vector2(260,0));a.set_physics_process(false)
 var target=origin+Vector2(260,0)
 game.level.solid(Rect2(origin+Vector2(-20,-220),Vector2(40,440)))
 var wall=game.level.get_child(game.level.get_child_count()-1)
 var planned=game.level.planner.path(game.level,a.position,target)
 var valid=planned.size()>20
 for point in planned:
  if game.level.blocked(point,17):valid=false
 check(valid and planned[-1].distance_to(target)<35,"shared multi-chunk navigation plans a complete clear detour around long physical wall")
 game.player.position=target;a.position=origin-Vector2(130,0);game.pursuit.alert(a,target);a.aim=Vector2.RIGHT
 a.update_enemy(.2)
 check(a.windup==0,"enemy refuses attack through blocking wall")
 game.pursuit.groups[a.group_id].car_cooldown=1000;a.set_physics_process(true)
 var acquired=false
 for tick in range(360):
  await frames(1)
  if a.visible_target:acquired=true
 check(acquired and a.position.distance_to(origin-Vector2(130,0))>100,"physical enemy follows cached route around wall and reacquires a firing lane")
 a.set_physics_process(false)
 wall.queue_free();game.level.nav_revision+=1
 await frames(2)
 game.level.solid(Rect2(origin+Vector2(-70,-240),Vector2(40,480)))
 var narrow_left=game.level.get_child(game.level.get_child_count()-1)
 game.level.solid(Rect2(origin+Vector2(30,-240),Vector2(40,480)))
 var narrow_right=game.level.get_child(game.level.get_child_count()-1)
 var narrow_path=game.level.planner.path(game.level,origin+Vector2(0,-180),origin+Vector2(0,180))
 check(narrow_path.size()>10,"fine navigation resolves a physically clear 60-unit corridor between coarse raster centers")
 narrow_left.queue_free();narrow_right.queue_free();game.level.nav_revision+=1
 await frames(2)
 var turret=game.fields.spawn("turret",origin,a)
 var turret_path=game.level.planner.path(game.level,origin-Vector2(140,0),origin+Vector2(140,0))
 var avoids=turret_path.size()>2
 for point in turret_path:
  if point.distance_to(origin)<35:avoids=false
 check(avoids,"deployed turret invalidates navigation and is routed around as a real obstacle")
 turret.queue_free()
 clear_fixture();await frames(3)
 game.player.position=origin-Vector2(500,600)
 a=enemy("lumberjack",origin+Vector2(500,100));a.aim=Vector2.RIGHT
 ally=enemy("engineer",origin+Vector2(540,140));ally.aim=Vector2.RIGHT
 var start=a.position;await frames(120)
 check(a.position.distance_to(start)>35 and not a.alerted,"unaware squad patrols real waypoints instead of standing at spawn")
 check(a.group_id==ally.group_id and game.pursuit.patrol_target(a).distance_to(game.pursuit.patrol_target(ally))>20,"squad shares route with distinct formation slots")
 clear_fixture();await frames(2)
 # A real finite transport carries existing identities, with no reinforcements minted.
 game.player.position=origin+Vector2(1600,180);game.camera.reset_smoothing()
 game.level.stream_at(game.player.position,true);open_area()
 var ids=[]
 for i in range(3):
  var passenger=enemy("engineer" if i==0 else "lumberjack",origin+Vector2(i*20,0),"riders")
  passenger.hp-=3;ids.append(passenger.pursuit_id);game.pursuit.alert(passenger,game.player.position)
 var total=game.pursuit.members.size();game.pursuit.clock=0
 for wait_tick in range(1800):
  if game.pursuit.vehicles.size()==1:break
  await frames(1)
 check(game.pursuit.vehicles.size()==1,"distant squad boards a pursuit Cybertruck")
 check(game.pursuit.groups.riders.rides_left==B.PURSUIT_RIDES_PER_GROUP-1,"successful transport spends one persistent finite squad ride")
 var saved=true
 for member_id in ids:saved=saved and is_instance_valid(game.pursuit.members[member_id].vehicle)
 check(game.pursuit.reserved_seats()==3,"boarded passengers reserve three slots in the global population cap")
 check(saved and game.pursuit.members.size()==total,"transport reserves same three identities without creating new enemies")
 var car=game.pursuit.vehicles[0] if not game.pursuit.vehicles.is_empty() else null
 var car_start=car.position if car else Vector2.ZERO
 await frames(100)
 check(is_instance_valid(car) and car.position.distance_to(car_start)>200,"warned pursuit vehicle physically advances on road route")
 for tick in range(2100):
  var count=0
  for member_id in ids:
   if is_instance_valid(game.pursuit.members[member_id].actor):count+=1
  if count==3:break
  await frames(1)
 var disembarked=0
 for member_id in ids:
  var record=game.pursuit.members[member_id]
  if is_instance_valid(record.actor) and record.actor.alerted and record.actor.hp==record.hp:disembarked+=1
 check(disembarked==3,"car unloads all saved squad members into active combat")
 check(game.pursuit.members.size()==total and game.money==money,"pursuit arrival adds no duplicate identities or money")
 clear_fixture();await frames(2)
 game.player.position=origin;game.camera.reset_smoothing()
 a=enemy("engineer",origin+Vector2(180,0),"persistent-escape");a.hp=63;game.pursuit.alert(a,origin)
 var escape_id=a.pursuit_id;var escape_pos=a.position;var escape_coins=game.coins.size();var escape_money=game.money;var escape_kills=game.kills
 game.player.position=Vector2(10000,3800);game.camera.reset_smoothing();game.level.stream_at(game.player.position,true)
 await frames(180)
 check(game.pursuit.members.has(escape_id) and not game.pursuit.members[escape_id].dead,"observed enemy survives actual chunk unload as a live identity")
 check(game.pursuit.members[escape_id].position.distance_to(escape_pos)<10,"far unloaded pursuit preserves its last position instead of simulating unseen steps")
 check(game.pursuit.members[escape_id].hp==63 and game.money==escape_money and game.coins.size()<=escape_coins and game.kills==escape_kills,"long escape preserves pursuer health and produces no loot")
 game.pursuit.groups["persistent-escape"].rides_left=0
 game.pursuit.groups["persistent-escape"].pickup=Vector2.ZERO
 game.pursuit.groups["persistent-escape"].car_cooldown=0
 game.pursuit.update_groups(60)
 check(game.pursuit.groups["persistent-escape"].pickup==Vector2.ZERO and game.pursuit.groups["persistent-escape"].rides_left==0,"exhausted transport budget cannot request another car while virtual")
 # Stream the real records far away and return: no new population epoch.
 var province=game.strategy.state.key(Vector2i(6,7))
 var epoch=game.strategy.state.territories[province].militia.map(func(r):return r.id);epoch.sort()
 game.player.position=Vector2(10000,3640);game.level.stream_at(game.player.position,true);await frames(3)
 game.player.position=origin;game.level.stream_at(origin,true);await frames(3)
 var revisited=game.strategy.state.territories[province].militia.map(func(r):return r.id);revisited.sort()
 check(revisited==epoch,"distant revisit cannot regenerate a farmable population")
 check(game.level.enemy_count()<=B.ENEMY_CAP and game.pursuit.vehicles.size()<=B.PURSUIT_CAR_CAP,"chase retains active enemy and vehicle caps")
 var identities={};var routines={};var npc_count=0
 for value in range(10,16):
  game.start_level(value);game.player.set_physics_process(false)
  for cell in [Vector2i(4,4),Vector2i(10,9)]:
   game.player.position=Vector2(cell)*800+Vector2(400,440);game.level.stream_at(game.player.position,true)
   for chunk in game.level.loaded.values():
    for npc in chunk.npcs:
     if npc.role=="merchant":continue
     npc_count+=1;identities[npc.case_id]=true
     var person=game.level.model.investigation.people[npc.case_id]
     for phase in [0,100,260,330]:
      game.strategy.state.time=phase-person.schedule_offset
      game.level.model.civilians.goal(person,game.strategy.state);routines[person.task]=true
 check(identities.size()>10 and npc_count>10,"inhabited chunks contain distinct persistent civilian identities")
 check(routines.size()>=3,"civilians have persistent home, work, travel and walking schedule states")
 for name in ["road_dirt","road_crossing","npc_cook","npc_farmer"]:check(game.assets.get_texture(name)!=null,"new illustrated asset loads: "+name)
 var previous=enemy("lumberjack",game.player.position+Vector2(20,0),"old-world")
 previous.alerted=true;previous.charge_phase=2;previous.charge_time=1;previous.charge_direction=Vector2.LEFT
 game.start_level(game.world_seed);game.resume();previous.position=game.player.position
 previous._physics_process(.016)
 check(game.player.hp==75,"retired world actor cannot hit the new run during deferred scene deletion")
 game.player.damage(16);game.player.damage(16);game.player.damage(24)
 check(game.player.hp==59,"simultaneous ordinary hits apply once during short readable hit grace")
 await frames(14);game.player.damage(16)
 check(game.player.hp==43,"ordinary damage applies again after hit grace expires")
 game.player.damage(90)
 check(game.player.dead,"lethal charge damage bypasses ordinary hit grace")
 print("PURSUIT RESULT ",passed," passed / ",errors," failed")
 game.queue_free();await frames(3);await create_timer(.6).timeout;quit(1 if errors else 0)
