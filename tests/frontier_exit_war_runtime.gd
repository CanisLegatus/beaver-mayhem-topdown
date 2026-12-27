extends "res://tests/metropolis_frontier_transit.gd"
# Released entry points: Android HUD, live rail walk/board/exit, and real projectiles.
var baseline:=false

func _place_player(at:Vector2):
 g.player.position=at;g.player.velocity=Vector2.ZERO
 g.level.stream_at(at,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.0

func _boot():
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1280,800)
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+120000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":return false
 g.resume();g.sound.muted=false;g.sound.music_muted=true;g.money=250
 return true

func _run():
 baseline="baseline" in OS.get_cmdline_user_args()
 if not await _boot():quit(2);return
 var s=g.strategy.state
 var line:Dictionary=g.transit_network._line_index.get(LINE,{})
 if line.is_empty():quit(3);return
 var origin:Dictionary=g.transit_network.stop(line.stop_ids[0])
 var dest:Dictionary=g.transit_network.stop(line.stop_ids[1])
 var door:Vector2=dest.street_entrance
 _place_player(origin.street_entrance)
 await _frames()
 await _tap(g.view.hud.transit_button,"existing city station street entrance")
 await _frames()
 station=g.separated
 if not is_instance_valid(station) or g.mode!="station":quit(4);return
 camera_id=station.camera.get_instance_id()
 if not (_walk(Vector2(0.,0.)) and _walk(Vector2(-3.55,-1.23))):quit(5);return
 await _tap(station.action,"real fare")
 if not (_walk(Vector2(0.,.1)) and _walk(Vector2(0.,18.3)) and await _line_gallery(LINE)):quit(6);return
 if not await _travel(0,dest.id,s.territories[origin.zone].owner,true):quit(7);return
 if not await _exit_station():quit(8);return
 _check(g.player.position.distance_to(door)<90.0 and s.key(Vector2i(g.player.position/800.0))=="frontier","rail arrival and actual action land at the frontier street door")
 if not baseline:_check(g.frontier_arrival_left>0.0,"short AI reaction window on real rail arrival")
 await _repeat_exit(door)
 if not baseline:
  _survey_bandits()
  await _battle_round(origin)
 print("FRONTIER_EXIT_WAR ",checks-failures,"/",checks," baseline=",baseline)
 g.queue_free();await process_frame
 quit(1 if failures>0 else 0)

func _exit_station()->bool:
 if not (_walk(Vector2(0.,15.2)) and _walk(Vector2(0.,2.7)) and _walk(Vector2(0.,-6.))):return false
 await _frames()
 await _tap(station.action,"real frontier street exit")
 return g.mode=="playing"

func _repeat_exit(door:Vector2):
 # Existing two living river-bandits are staged with an already-wound charge,
 # replicating a return to a ring which was populated in a previous visit.
 var hp:int=g.player.hp
 var stale:Array=[]
 var actual:Vector2=g.player.position
 await _frames()
 await _tap(g.view.hud.transit_button,"repeat entry at same frontier door")
 await _frames()
 station=g.separated
 if not is_instance_valid(station) or g.mode!="station":
  _check(false,"mounted repeat frontier visit");return
 for i in 48:
  var from:=actual+Vector2.from_angle(i*TAU/48.0)*39.0
  if g.level.blocked(from,20.0) or not g.line_clear(from,actual):continue
  if stale.any(func(a):return a.position.distance_to(from)<44.0):continue
  var a=g.create_enemy("lumberjack",from);a.faction="bandits";a.home_cell=Vector2i(from/800.0)
  a.charge_phase=2;a.charge_time=.5;a.charge_direction=from.direction_to(actual);a.alerted=true;a.visible_target=true
  g.pursuit.register(a,"frontier-exit-regression")
  stale.append(a)
  if stale.size()==2:break
 _check(stale.size()==2,"two existing wilderness attackers are present at the doorway")
 var old_time:float=g.strategy.state.time
 var old_pos:Array=stale.map(func(a):return a.position)
 for n in 40:await process_frame
 _check(g.strategy.state.time>old_time and stale.map(func(a):return a.position)==old_pos,"macro sim advances; dormant physical ambush cannot move underground")
 _check(g.player.hp==hp,"nothing damages player in metro")
 if not _walk(Vector2(0.0,-6.0)):_check(false,"walk back up the repeat public stair");return
 await _frames()
 await _tap(station.action,"second actual street exit")
 if g.mode!="playing":
  print("FRONTIER_EXIT_FRAME mode=",g.mode," hp ",hp," -> ",g.player.hp," at=",g.player.position)
  _check(baseline and g.player.hp<hp and g.player.position.distance_to(door)<128.0,"baseline ambush hurt or killed the player during the exit frame")
  return
 for n in 18:await physics_frame
 print("FRONTIER_REENTRY attacked=",stale.size()," hp ",hp," -> ",g.player.hp," at=",g.player.position)
 if baseline:
  _check(g.player.hp<hp,"baseline repeats the instant ambush injury")
 else:
  _check(g.player.hp==hp and stale.all(func(a):return is_instance_valid(a) and not a.dead and a.charge_phase==0),"repeat exit preserves actors and stops frozen unprovoked windup without taking a hit")
  if not stale.is_empty():
   stale[0].last_attacker="player"
   _check(not g.frontier_arrival_settles(stale[0]),"already attacked bandit has no reaction delay")
  _check(g.player.can_take_hit(1),"no general damage immunity on the exit")
  g.player.cooldown=0.0
  g.equipment.combat=true;g.change_kit("classic")
  await _shoot(g.player.position+Vector2.UP*200.0)
  _check(g.frontier_arrival_left==0.0,"player taking a real shot ends arrival reaction window")
 for a in stale:a.queue_free()
 await _frames()

func _survey_bandits():
 var m=g.level.model;var cells:Dictionary={}
 for row:Dictionary in g.transit_network.stops:
  if row.mode!="metro" or row.zone!="frontier":continue
  var door:Vector2=row.street_entrance
  var cell:=Vector2i(door/800.0)
  for y in range(cell.y-1,cell.y+2):
   for x in range(cell.x-1,cell.x+2):
    if x>=0 and y>=0 and x<m.chunk_count and y<m.chunk_count:cells[Vector2i(x,y)]=true
 var eligible:=0
 var hazards:=0
 var relocated:=0
 for cell:Vector2i in cells:
  var ring:PackedVector2Array=g.level.bandit_metro_landings(cell)
  if ring.is_empty() or m.province(cell)!="frontier" or posmod(m.cell_seed(cell,14)/197,13)!=0:continue
  eligible+=1
  var data:Dictionary=m.chunk_at(cell)
  var rng:=RandomNumberGenerator.new();rng.seed=m.cell_seed(cell,1)
  var count:=rng.randi_range(2,3)
  for i in range(count):
   var at:Vector2=data.enemy_spawns[(i+1)%data.enemy_spawns.size()]+Vector2(rng.randf_range(-12,12),0.0)
   if g.level._bandit_landing_clear(at,ring):continue
   hazards+=1
   _place_player(Vector2(cell)*800.0+Vector2.ONE*400.0)
   var moved:Vector2=g.level._bandit_spawn_alternative(at,cell,ring,[],i)
   if moved.is_finite() and g.level._bandit_landing_clear(moved,ring) and not g.level.blocked(moved,20.0):relocated+=1
 print("FRONTIER_SURVEY bandit_cells=",eligible," close_baseline_seeds=",hazards," safe_alternatives=",relocated)
 _check(eligible>0 and hazards>0 and relocated==hazards,"released atlas had close spawn candidates, each with a legal non-erasing alternative")

func _shoot(at:Vector2):
 var arc=g.view.hud.arc
 arc.update_layout()
 var origin:Vector2=arc.get_global_transform_with_canvas()*Vector2(arc.centers.primary)
 var delta:Vector2=g.player.position.direction_to(at)
 var down:=InputEventScreenTouch.new()
 down.index=7;down.position=origin;down.pressed=true
 root.push_input(down,true)
 var drag:=InputEventScreenDrag.new()
 drag.index=7;drag.position=origin+delta*47.
 root.push_input(drag,true)
 var up:=InputEventScreenTouch.new()
 up.index=7;up.position=drag.position
 root.push_input(up,true)
 for i in 24:await physics_frame

func _battle_round(origin:Dictionary):
 if g.mode!="playing":_check(false,"battle requires resumed surface");return
 var s=g.strategy.state
 var defender:String=s.territories[origin.zone].owner
 var attacker:="outcast"
 var zone:=str(origin.zone)
 # Make the actual live state host one bounded fixture battle. Soldiers are
 # normal restored combatants, all hits use the user HUD arc and collision.
 g.strategy.set_process(false)
 _place_player(origin.street_entrance)
 g.player.cooldown=0.0;g.equipment.combat=true;g.change_kit("classic")
 await _frames()
 var gunline:=Vector2.INF
 for n in 24:
  var guess:Vector2=g.player.position+Vector2.from_angle(n*TAU/24.)*110.0
  if g._door_pursuit_segment(g.player.position,guess,21.) and g.line_clear(g.player.position,guess):
   gunline=guess;break
 if not gunline.is_finite():_check(false,"actual clear shot near street");return
 var raid:Dictionary=s.soldier(attacker,"qa-invader",gunline)
 var guard:Dictionary=s.soldier(defender,"qa-defender",gunline)
 raid.hp=500;guard.hp=500
 var id:String=s.begin_assault(attacker,"frontier",zone,[raid],gunline,[])
 var op:Dictionary=s.operations[id]
 op.status="Assaulting";op.defenders=[guard];op.remaining=100.0
 s.battles.begin(op)
 var enemy=g.strategy._restore_soldier(raid,gunline)
 var friendly=g.strategy._restore_soldier(guard,gunline)
 enemy.operation_id=id;enemy.faction=attacker;enemy.set_physics_process(false)
 friendly.operation_id=id;friendly.faction=defender;friendly.set_physics_process(false)
 g.strategy.soldiers[raid.id]=enemy;g.strategy.soldier_records[raid.id]=raid
 g.strategy.soldiers[guard.id]=friendly;g.strategy.soldier_records[guard.id]=guard
 friendly.position=gunline+Vector2(350.0,350.0)
 await _frames()
 var standing:int=s.reputation[attacker]
 var before:int=s.civic_law.level(attacker)
 await _shoot(enemy.position)
 print("WAR_FIRST ",enemy.hp," mode=",g.mode," shots=",g.shots.get_child_count()," aim=",g.player.aim," position=",g.player.position," target=",enemy.position," side=",op.get("player_battle_side"))
 _check(enemy.hp<500 and op.get("player_battle_side")=="defender" and s.civic_law.level(attacker)==before and s.reputation[attacker]==standing,"actual first hit joins defenders; no criminal record or reputation loss for enemy combat")
 var snap:Dictionary=s.snapshot(true)
 _check(snap.operations[id].get("player_battle_side")=="defender","chosen side persists in real strategic save payload")
 _check(g.strategy.territorial_opponent(enemy) and not g.strategy.territorial_opponent(friendly),"only hostile battle roster can retaliate as wartime enemy")
 var aimed:Array=g.strategy.battle.find_enemy(enemy,g,s,"",[g.player],null,650.0*650.0)
 _check(aimed[0]==g.player,"actual opponent AI can target new faction combatant without a police warrant")
 var agreed:Dictionary=s.contracts.offers(s).filter(func(row):return row.id=="recover-"+id).front()
 op.erase("player_battle_side")
 s.contracts.accept(agreed)
 _check(not g.strategy.territorial_opponent(enemy,true) and not op.has("player_battle_side"),"signed support contract cannot be overruled by a first friendly hit")
 friendly.position=gunline
 _check(g.strategy.territorial_opponent(friendly,true) and op.get("player_battle_side")=="attacker","accepted contract qualifies the other side's genuine combatant")
 op["player_battle_side"]="defender";s.contracts.accepted.erase(agreed.id)
 var old:Vector2=g.player.position
 g.player.position=s.territories[zone].bounds.end+Vector2(12.,12.)
 _check(not g.strategy.territorial_opponent(enemy,true),"leaving contested zone disables the exemption")
 g.player.position=old

 enemy.position=gunline+Vector2(350.0,350.0);friendly.position=gunline
 g.player.cooldown=0.0
 await _frames()
 var legal_before:int=s.civic_law.level(defender)
 await _shoot(friendly.position)
 _check(friendly.hp<500 and op.get("player_battle_side")=="defender" and s.civic_law.level(defender)==legal_before+1,"switching targets can't switch sides; ally assault still reports crime")
 friendly.position=gunline+Vector2(350.0,350.0);enemy.position=gunline
 s.record_player_crime(zone,"theft",true,true,attacker,"pre-existing-war-case")
 var lawful_level:int=s.civic_law.level(attacker);var prior_hp:int=enemy.hp
 g.player.cooldown=0.0
 await _frames()
 await _shoot(enemy.position)
 _check(enemy.hp<prior_hp and s.civic_law.level(attacker)==lawful_level,"lawful battle doesn't increase or erase pre-existing warrant")
 enemy.set_meta("policing",true);enemy.set_meta("civic_officer",true)
 g.player.cooldown=0.0;prior_hp=enemy.hp
 await _shoot(enemy.position)
 _check(enemy.hp<prior_hp and s.civic_law.level(attacker)==lawful_level+1,"policing flag preserves genuine police offense even during battle")
 enemy.remove_meta("policing");enemy.remove_meta("civic_officer")
 op.status="Completed";g.player.cooldown=0.0;prior_hp=enemy.hp
 await _shoot(enemy.position)
 _check(enemy.hp<prior_hp and s.civic_law.level(attacker)==3 and not g.strategy.territorial_opponent(enemy),"ordinary crime response resumes immediately after operation ends")
