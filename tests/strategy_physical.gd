extends SceneTree
const Game=preload("res://scripts/game.gd")
const Store=preload("res://scripts/investigation/save_store.gd")
var failures=0
var game
func check(ok,msg):
 if ok:print("PASS ",msg)
 else:failures+=1;push_error("FAIL "+msg)
func frames(n):
 for i in range(n):await physics_frame
func _initialize():call_deferred("run")
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.start_level(42);game.resume()
 game.player.hp=100000;game.player.max_hp=100000
 var s=game.strategy.state
 s.tick_interval=100000
 game.strategy.set_process(false)
 for a in game.combatants:a.set_physics_process(false)
 s.territories["8,5"].owner="beaver";s.territories["8,5"].buildings.fort={"level":1,"hp":100.0}
 var oid=s.order("redneck","8,5",6,true);s.advance(50)
 var march=s.operations[oid];game.player.position=s.territories[march.source].control+Vector2(0,220);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing()
 for a in game.combatants:a.set_physics_process(false)
 s.reputation.redneck=0;game.strategy.update_presence();await frames(2)
 var marching=game.strategy.soldiers[march.soldiers[0].id];var march_origin=marching.position
 await frames(30)
 check(marching.position.distance_to(march_origin)>5,"C: commissioned soldiers physically march before the battle")
 s.advance(71)
 var o=s.operations[oid]
 game.player.position=s.territories[o.target].control+Vector2(0,240);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing()
 await frames(4)
 for a in game.combatants:a.set_physics_process(false)
 game.strategy.update_presence()
 await frames(2)
 var unique={};var army=[]
 for a in game.strategy.soldiers.values():
  unique[a.strategic_id]=true;army.append(a)
 print("BATTLE status=",o.status," physical=",o.physical," count=",unique.size()," rosters=",o.soldiers.size(),"/",o.defenders.size()," control=",s.territories[o.target].control," player=",game.player.position," cap=",game.combatants.size())
 check(o.physical and unique.size()==12,"A/B/C: contested territory materializes distinct finite attacker and defender rosters")
 if army.is_empty():game.queue_free();await frames(2);quit(1);return
 var victim=army[0];victim.hp=50
 var position=victim.position
 game.strategy.sync();game.player.position=Vector2(2800,11600);game.strategy.update_presence();await frames(3)
 var wounded=false
 for r in o.soldiers+o.defenders:
  if r.hp==50:wounded=true
 check(not o.physical and wounded and game.strategy.soldiers.is_empty(),"physical to strategic transition retains wounds and frees presentation")
 game.player.position=s.territories[o.target].control+Vector2(0,240);game.level.stream_at(game.player.position,true);game.strategy.update_presence();await frames(3)
 check(game.strategy.soldiers.size()==12,"revisiting battle restores existing roster without cloning")
 # Two hostile physical NPCs fire real projectiles at one another.
 var attacker=game.strategy.soldiers[o.soldiers[0].id];var defender=game.strategy.soldiers[o.defenders[0].id]
 var corridor=Vector2(6800,4760)
 attacker.position=corridor+Vector2(-70,0);defender.position=corridor+Vector2(70,0)
 for a in game.combatants:a.set_physics_process(false)
 for a in game.combatants:
  if a!=attacker and a!=defender:a.position=corridor+Vector2(0,-1500)
 for shot in game.shots.get_children():shot.queue_free()
 await frames(2)
 s.reputation.redneck=0;s.reputation.spacex=0
 attacker.cooldown=0;var hp_before=defender.hp
 game.strategy.combat(attacker,.1)
 await frames(40)
 check(defender.hp<hp_before,"physical faction projectile damages a hostile faction soldier")
 for r in o.soldiers.duplicate():
  var a=game.strategy.soldiers.get(r.id)
  if is_instance_valid(a):a.damage(999)
 game.strategy.update_presence();await frames(3)
 check(o.status=="Failed" and s.territories[o.target].owner=="beaver","B: physical elimination of attackers determines actual battle outcome")
 s.reputation.spacex=15;s.trust.spacex=20;s.agreement("spacex","Non-Aggression")
 var patrol=game.create_enemy("engineer",game.player.position+Vector2(70,0));patrol.update_enemy(.2)
 check(not patrol.visible_target and patrol.windup==0,"D: neutral patrol does not target player after pact")
 var id="3,12";s.build(id,"fort","beaver");s.advance(50);s.advance(71)
 game.player.position=s.territories[id].control;game.level.stream_at(game.player.position,true);game.strategy.update_structures();await frames(4)
 check(game.strategy.structures.has(id) and game.strategy.structures[id].colliders.size()>0,"E: completed fort creates visible physical colliders in loaded world")
 var fort=game.strategy.structures[id];fort.damage(30)
 check(s.territories[id].buildings.fort.hp==70 and s.repair(id,"beaver"),"E: physical fort damage and repair change persistent state")
 # Unique NPC delivery uses its existing node and persistent identity.
 game.trump.position=game.player.position+Vector2(20,0)
 check(game.strategy.escort(id),"F: nearby unique Trump can be escorted to a friendly fort")
 game.strategy.update_escort(.1)
 check(s.target.state=="Under Protection" and s.target.owner=="beaver" and s.achievements.has("strategic-control"),"F: delivery transfers strategic control and grants persistent achievement")
 game.money=180;game.damage_level=2;game.rate_level=1
 var time=s.time;var seed_value=game.world_seed;var owner=s.territories[id].owner
 game.player.damage(999999);check(game.mode=="dead","G: real damage enters death state")
 game.restart()
 check(game.world_seed==seed_value and game.strategy.state==s and s.time>=time+60 and game.money==90 and game.damage_level==2 and s.territories[id].owner==owner,"G: respawn preserves same world, diplomacy, building, upgrades and elapsed time")
 var path="user://strategy-test.dat";var store=Store.new()
 check(store.save_game(game,path)==OK,"version 2 atomic save succeeds")
 s.territories[id].owner="spacex";game.money=0
 check(store.load_game(game,path)==OK,"version 2 world save loads")
 s=game.strategy.state
 check(s.territories[id].owner==owner and game.money==90 and s.target.owner=="beaver" and s.territories[id].buildings.fort.hp==100,"save restores territory, money, unique target and repaired fort")
 game.strategy.set_process(false)
 var start=s.transport_start();var destination=""
 for n in s.neighbors(start):
  if s.territories[n].owner==s.target.owner:destination=n;break
 s.target.position=Vector2(s.territories[start].cell)*800+Vector2(400,440);s.target.cell=s.territories[start].cell;game.trump.position=s.target.position
 var identity=game.trump.get_instance_id()
 check(destination!="" and s.transport(destination),"F: convoy starts on existing friendly road route")
 var convoy=preload("res://scripts/strategy/convoy.gd").new();convoy.setup(game.strategy);game.strategy.add_child(convoy)
 var origin=convoy.position
 await frames(35)
 check(convoy.position.distance_to(origin)>10,"F: physical convoy advances through actual physics")
 convoy.set_physics_process(false)
 game.player.position=convoy.position+Vector2(0,120);game.camera.reset_smoothing();await frames(2)
 var convoy_hp=s.target.transport_hp
 var aim=(convoy.position-game.player.position).normalized();game.launch(game.player.position+aim*27,aim,"log",true)
 await frames(20)
 check(s.target.transport_hp<convoy_hp,"F: actual player log damages physical convoy without cloning passenger")
 convoy.damage(999);await frames(2)
 check(s.target.state=="Escaped" and s.target.owner=="neutral" and game.trump.get_instance_id()==identity,"F: intercepted convoy leaves the same persistent passenger available for recovery")
 var malformed=game.strategy.state.snapshot();malformed.territories.erase(id)
 var file=FileAccess.open(path,FileAccess.READ);var saved=file.get_var(false);file.close()
 var original=saved.duplicate(true);saved.strategy=malformed
 file=FileAccess.open(path,FileAccess.WRITE);file.store_var(saved);file.close()
 check(store.load_game(game,path)==ERR_FILE_CORRUPT and game.strategy.state==s,"malformed world save is rejected before changing the live session")
 original.version=1;original.erase("strategy");original.erase("strategy_runtime")
 file=FileAccess.open(path,FileAccess.WRITE);file.store_var(original);file.close()
 check(store.load_game(game,path)==OK and game.money==90 and game.damage_level==2,"version 1 save migrates by adding faction state while preserving existing progress")
 game.view.strategy_menu();check(game.mode=="strategy" and not game.controls.firing(),"strategic interface blocks gameplay input")
 game.view.strategy_view.open("territory");game.view.strategy_view.open("diplomacy");game.view.strategy_view.open("news");game.resume()
 check(game.mode=="playing","all strategic panels return to gameplay")
 DirAccess.remove_absolute(path)
 game.queue_free();await frames(4);quit(failures)
