extends SceneTree
const Game=preload("res://scripts/game.gd")
const Store=preload("res://scripts/investigation/save_store.gd")
const Trade=preload("res://scripts/systems/trade.gd")
var game
var failures=0
func check(ok,msg):
 if ok:print("PASS ",msg)
 else:failures+=1;push_error("FAIL "+msg)
func frames(n):
 for i in range(n):await physics_frame
func _initialize():call_deferred("run")
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):root.content_scale_size=Vector2i(960,540);root.size=Vector2i(1280,720)
 game=Game.new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true
 game.strategy.set_process(false);game.level.set_process(false)
 var s=game.strategy.state;s.tick_interval=100000
 for actor in game.combatants:actor.queue_free()
 game.combatants.clear();game.strategy.soldiers.clear();game.strategy.soldier_records.clear()
 await frames(2)
 var vendor
 for p in game.level.model.investigation.people.values():
  if p.get("service","")=="tavern":vendor=p;break
 s.time=100;vendor.position=game.level.model.civilians.work_point(vendor);vendor.cell=Vector2i(vendor.position/800)
 game.player.position=vendor.position+Vector2(0,65);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing();game.strategy.update_civilians()
 await frames(3)
 var node
 for chunk in game.level.loaded.values():
  for npc in chunk.npcs:
   npc.set_process(false)
   if npc.case_id==vendor.id:node=npc
 if game.keeper.case_id==vendor.id:node=game.keeper;node.set_process(false)
 check(is_instance_valid(node) and node.role=="merchant","persistent vendor has a physical shop presentation")
 game.merchant=node;game.mode="trade";game.money=1000;game.player.hp=10
 var cost=Trade.price(game,"heal");var cash=game.money
 game.view.shop()
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture=") and DisplayServer.get_name()!="headless":
   await process_frame;await RenderingServer.frame_post_draw
   check(root.get_texture().get_image().save_png(arg.trim_prefix("capture=").path_join("merchant-counter.png"))==OK,"actual merchant framebuffer")
 var heal_button:Button
 for control:Node in game.view.panel.find_children("*","Button",true,false):
  if control.get_meta("trade_item","")=="heal":heal_button=control;break
 check(is_instance_valid(heal_button) and not heal_button.disabled and heal_button.size.y>=44.,"physical vendor exposes the priced healing action")
 if is_instance_valid(heal_button) and not heal_button.disabled:heal_button.pressed.emit()
 check(game.money==cash-cost and game.inventory.counts.heal==1 and game.player.hp==10,"merchant menu purchase deducts exact price and adds usable inventory item")

 game.resume();check(game.inventory.use("heal") and game.player.hp==game.player.max_hp and game.inventory.counts.heal==0,"healing consumable restores full HP exactly once")
 game.inventory.counts.speed=1;check(game.inventory.use("speed") and game.inventory.boost==20,"speed tonic starts finite boost")
 game.inventory.advance(21);check(game.inventory.boost==0,"speed boost expires cleanly")
 game.mode="trade";game.inventory.counts.heal=5;cash=game.money;Trade.buy(game,"heal")
 check(game.money==cash and game.inventory.counts.heal==5,"stock limit blocks purchase without deducting money")
 vendor.position+=Vector2(200,0);cash=game.money;Trade.buy(game,"speed")
 check(game.money==cash,"seller absent from post cannot sell through stale shop UI")
 vendor.position-=Vector2(200,0)
 # A pending UI can see either stale side independently. Keep the moved
 # node within 125 units of the player, but outside the actual 45-unit counter.
 var actor_post:Vector2=node.position
 var work:Vector2=game.level.model.civilians.work_point(vendor)
 var stock:int=game.inventory.counts.speed
 node.position=work+Vector2(60.,0.)
 check(game.player.position.distance_to(node.position)<125. and not Trade.buy(game,"speed").begins_with("Purchased") and game.money==cash and game.inventory.counts.speed==stock,"live node outside counter rejects purchase even if record and player proximity pass")
 game.trade_from_building=vendor.workplace
 check(not Trade.buy(game,"speed").begins_with("Purchased") and game.money==cash and game.inventory.counts.speed==stock,"interior counter also rejects an absent live node")
 node.position=actor_post
 var record_post:Vector2=vendor.position
 vendor.position=work+Vector2(60.,0.)
 check(not Trade.buy(game,"speed").begins_with("Purchased") and game.money==cash and game.inventory.counts.speed==stock,"interior counter also rejects an absent persistent record")
 vendor.position=record_post
 var remote_price:=Trade.price(game,"speed")
 check(Trade.buy(game,"speed").begins_with("Purchased") and game.money==cash-remote_price and game.inventory.counts.speed==stock+1,"both restored counter positions permit exactly one normal interior purchase")
 game.trade_from_building=""
 # Use the same physical service binding for workshop/armory catalog integration.
 open_service("workshop");game.inventory.counts.resurrection=0;cash=game.money
 check(Trade.buy(game,"resurrection").begins_with("Purchased") and game.money<cash,"workshop sells automatic resurrection")
 var before_hp=game.player.max_hp;Trade.buy(game,"armor")
 check(game.player.max_hp==before_hp+25 and game.inventory.armor==1,"armor increases persistent maximum HP")
 open_service("armory");Trade.buy(game,"damage");Trade.buy(game,"rate")
 check(game.damage_level==1 and game.rate_level==1,"armory upgrades existing weapon systems")
 game.resume();game.player.hit_grace=0;game.player.damage(9999)
 check(game.mode=="playing" and game.inventory.reviving>0 and not game.player.dead and game.inventory.counts.resurrection==0,"lethal damage enters one resurrection state without normal death")
 var revive_time=game.inventory.reviving;game.player.damage(9999)
 check(game.inventory.reviving==revive_time,"repeated lethal events cannot consume/restart resurrection")
 var path="user://v090-integration.dat";var store=Store.new()
 check(store.save_game(game,path)==OK and store.load_game(game,path)==OK,"save/load during resurrection restores inventory and state")
 game.strategy.set_process(false);game.level.set_process(false);s=game.strategy.state
 game.inventory.advance(5.1)
 check(game.player.hp==ceili(game.player.max_hp*.5) and game.player.collision_layer==2 and game.inventory.reviving==0,"resurrection restores 50% HP and input/collision after five seconds")
 game.player.hit_grace=0;game.player.damage(9999)
 check(game.mode=="dead" and game.player.dead,"death without resurrection follows existing death flow")
 while game.death_presentation_active():await process_frame
 if game.mode=="building":game._close_separate()
 game.strategy.set_process(false)
 # Spatial traffic fixtures cover crossing, batches, stable side and driver stop.
 var traffic=game.strategy.traffic;traffic.cars.clear();traffic.walkers.clear();traffic.choices.clear()
 var car={"id":"test-truck","position":Vector2(1000,1000),"direction":Vector2.RIGHT,"speed":100.0,"size":Vector2(68,176)}
 traffic.insert(traffic.cars,car.position,car)
 var velocity=traffic.pedestrian("walker",Vector2(1120,1000),Vector2.DOWN*50,.2);var target=traffic.choices.walker.target
 check(velocity.length()>0 and absf(target.y-1000)>50,"pedestrian steps off projected truck trajectory")
 traffic.pedestrian("walker",Vector2(1120,1002),Vector2.UP*50,.2)
 check(traffic.choices.walker.target==target,"pedestrian keeps chosen shoulder instead of oscillating")
 traffic.insert(traffic.walkers,Vector2(1080,1000),{"id":"walker","position":Vector2(1080,1000),"velocity":Vector2.ZERO})
 check(traffic.speed_scale("truck",Vector2(1000,1000),Vector2.RIGHT,Vector2(68,176),100)==0,"driver stops when pedestrian cannot clear front of vehicle")
 traffic.cars.clear();traffic.pedestrian("walker",Vector2(1120,1100),Vector2.RIGHT*50,.7)
 check(not traffic.choices.has("walker"),"pedestrian resumes original task when traffic clears")
 # Real line-of-sight warning, approach, and cross-border fire.
 game.player.dead=false;game.player.hp=1000;game.player.max_hp=1000;game.player.hit_grace=0
 game.player.position=Vector2(4400,1240);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing()
 var a=game.create_enemy("lumberjack",Vector2(4100,1240));a.strategic_id="test-guard";a.operation_id="patrol:zone-1-0";a.home_cell=Vector2i(4,1);a.faction="redneck";game.strategy.soldiers[a.strategic_id]=a
 s.security.player_position=game.player.position;s.security.memories.clear();await frames(3)
 game.strategy.battle.update(a,.1)
 check(s.security.memory("redneck").guard==a.strategic_id and a.state=="WarningApproach" and a.velocity.length()>200,"visible guard claims warning and sprints toward player")
 a.position=game.player.position-Vector2(80,0);await frames(2);game.strategy.update_guard_prompt()
 check(game.mode=="strategy" and s.security.memory("redneck").deadline>s.time,"physical close guard opens warning dialogue once")
 var deadline=s.security.memory("redneck").deadline;s.advance(2);game.view.strategy_view.refresh(.3)
 check(game.view.strategy_view.live_label.text.contains(str(maxi(0,ceili(deadline-s.time)))+" с."),"warning dialogue shows live original deadline while strategic time continues")
 game.resume();game.strategy.battle.update(a,.1)
 check(a.state=="EscortOut" and s.security.memory("redneck").deadline==deadline,"warned guard follows player without restarting deadline")
 s.security.assault("zone-1-0",game.player.position);game.player.position=Vector2(4860,1240);a.position=Vector2(4750,1240);a.home_cell=Vector2i(4,1)
 game.level.stream_at(game.player.position,true);await frames(2);game.strategy.battle.update(a,.1)
 check(a.combat_target==game.player and s.security.may_chase(a.faction,a.position+a.velocity*.5,a.operation_id),"hostile guard tracks cross-border player while holding territorial boundary")
 a.windup=0;a.attack_direction=Vector2.RIGHT;var shots=game.shots.get_child_count();game.strategy.battle.fire(a,game.player)
 check(game.shots.get_child_count()>shots,"boundary movement restriction does not suppress shooting")
 var origin_hp=game.player.hp;await frames(30)
 check(game.player.hp<origin_hp,"real projectile crosses boundary and damages player")
 # New boss abilities use telegraphs, finite hazards, collision and reversible statuses.
 for actor in game.combatants:actor.set_physics_process(false)
 for shot in game.shots.get_children():shot.queue_free()
 game.player.position=Vector2(2050,10040);game.player.body_direction=Vector2.LEFT;game.level.stream_at(game.player.position,true)
 var elder=game.create_enemy("elder",Vector2(1900,10040));elder.strategic_id="fixture-elder";elder.operation_id="leader:fixture";elder.faction="beaver";elder.set_physics_process(false)
 elder.combat_target=game.player;s.security.assault("zone-0-3",game.player.position)
 elder.boss.cooldowns={"fireball":0.0,"seismic":0.0,"burrow":0.0};elder.boss.update(.1)
 check(elder.boss.pending!="" and elder.boss.windup>0,"boss selects one telegraphed ability at a time")
 for kind in ["fireball","seismic","burrow"]:
  elder.boss.pending=kind;elder.boss.execute()
 check(game.fields.count("fireball")>0 and game.fields.count("seismic")>0 and elder.boss.burrow_time>0,"elder executes fireball, seismic attack and animated burrow")
 var pos=elder.position;elder.boss.update(.2)
 check(elder.boss.burrow_time>0 and elder.position.distance_to(pos)>0,"burrow moves over time instead of instant teleport")
 var rask=game.create_enemy("raskolnikov",Vector2(2200,10040));rask.strategic_id="fixture-rask";rask.faction="redneck";rask.set_physics_process(false);rask.combat_target=game.player
 for kind in ["giant_axe","depression","repentance"]:rask.boss.pending=kind;rask.boss.execute()
 check(game.fields.count("giant_axe")>0 and game.fields.count("depression")>0 and game.fields.count("repentance")==10,"Raskolnikov executes giant axe, depression and radial book attacks")
 var depression=game.fields.spawn("depression",game.player.position,rask);depression.boss_effect(.1)
 check(game.player.slow_time>0,"depression applies finite movement modifier")
 for field in game.fields.get_children():field.queue_free()
 game.player.confused_time=4;var allegiance=game.player.faction;await frames(250)
 check(game.player.confused_time==0 and game.player.faction==allegiance,"repentance confusion expires without changing faction")
 var assets_ok=true
 for name in ["elder","raskolnikov","item_heal","item_speed","item_resurrection","item_armor","fx_blue_fire","fx_seismic","fx_burrow","fx_repentance","menu_v09","building_spacex_armory","building_redneck_house","ground_beaver","road_spacex"]:assets_ok=assets_ok and game.assets.get_texture(name)!=null
 check(assets_ok,"new bosses, services, items, faction terrain and menu have real imported textures")
 DirAccess.remove_absolute(path)
 print("LIVING_PHYSICAL failures=",failures)
 game.queue_free();await frames(3);quit(failures)

func open_service(service):
 var s=game.strategy.state
 for p in game.level.model.investigation.people.values():
  if p.get("service","")!=service:continue
  s.time=100;p.position=game.level.model.civilians.work_point(p);p.cell=Vector2i(p.position/800)
  game.player.position=p.position+Vector2(0,65);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing();game.strategy.update_civilians()
  for chunk in game.level.loaded.values():
   for npc in chunk.npcs:
    npc.set_process(false)
    if npc.case_id==p.id:game.merchant=npc
  game.mode="trade";return
