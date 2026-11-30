extends SceneTree
const Game=preload("res://scripts/game.gd")
const Data=preload("res://scripts/world/world_data.gd")
const Balance=preload("res://scripts/balance.gd")
const Contact=preload("res://scripts/combat/contact.gd")
const Projectile=preload("res://scripts/projectile.gd")
const Trade=preload("res://scripts/systems/trade.gd")
var checks=0
var errors=0
var game
func check(ok,msg):
 checks+=1
 if ok:print("PASS ",msg)
 else:errors+=1;push_error("FAIL "+msg)
func frames(n):
 for i in range(n):await physics_frame
func clear_enemies():
 for a in game.level.active_enemies:
  if is_instance_valid(a):a.queue_free()
 game.level.active_enemies=[]
func _initialize():call_deferred("run")
func run():
 var d=Data.new();d.generate(42)
 var signature=d.signature();d.generate(42)
 check(signature==d.signature(),"same seed reproduces geography, props, buildings and unique NPC")
 d.generate(43);check(signature!=d.signature(),"different seed changes world")
 var layout_ok=true
 var biome_ok=true
 for seed_value in range(1,41):
  d.generate(seed_value)
  var biomes={}
  for chunk in d.chunks.values():
   biomes[chunk.biome]=true
   for prop in chunk.props:
    var local=prop.position-Vector2(chunk.cell)*800
    if absf(local.x-400)<75 or absf(local.y-440)<85:layout_ok=false
  if biomes.size()<4:biome_ok=false
  if d.biome_at(d.spawn)!="forest" or d.spawn.y>11800:layout_ok=false
  if d.trump.position.x<0 or d.trump.position.y>11600:layout_ok=false
 check(biome_ok,"40 seeds contain all four first-level biomes")
 check(layout_ok,"40 seeds preserve forest river spawn and connected clear crossroads")
 game=Game.new();root.add_child(game);game.start_level(42);game.view.panel.hide()
 await frames(3)
 check(game.level.loaded.size()<=9 and game.level.enemy_count()<=Balance.ENEMY_CAP,"only nearby chunks and bounded enemy population instantiated")
 check(game.player.position.distance_to(game.level.model.spawn)<35 and game.player.hp==75,"safe forest spawn and full HP")
 var spawn_cell=Vector2i(game.player.position/800)
 var spawn_chunk=game.level.loaded[spawn_cell]
 var base=Vector2(spawn_cell)*800
 check(spawn_chunk.steer(base+Vector2(400,20),base+Vector2(400,-400)).y<0 and spawn_chunk.steer(base+Vector2(20,440),base+Vector2(-400,440)).x<0,"navigation exits north/west chunk edges without oscillating")
 var safe=true
 for a in game.level.active_enemies:
  if game.strategy.state.hostile(a.faction,"player") and a.position.distance_to(game.player.position)<690:safe=false
 check(safe,"no immediate attack population near spawn")
 check(game.trump.kind=="trump" and game.keeper.kind=="keeper" and game.trump.case_id=="","friendly NPCs are visible distinct invulnerable characters")
 check(game.trump.frames.size()==3 and game.keeper.frames.size()>=1,"Trump retains comic frames and keeper has imported civilian art")
 clear_enemies();await frames(2)
 var p=game.player.position
 var aim=game.player.aim
 var touch=InputEventScreenTouch.new();touch.index=4;touch.pressed=true;touch.position=Vector2(100,800);game._input(touch)
 var drag=InputEventScreenDrag.new();drag.index=4;drag.position=Vector2(155,800);game._input(drag)
 var emu=InputEventMouseButton.new();emu.device=InputEvent.DEVICE_ID_EMULATION;emu.button_index=MOUSE_BUTTON_LEFT;emu.pressed=true;game._input(emu)
 await frames(12)
 check(game.player.position.x>p.x and game.shots.get_child_count()==0 and game.player.aim==aim,"actual game: left stick moves without shots or weapon turning despite emulated mouse")
 game.controls.reset()
 # Stream a tavern, enter through a real collision doorway, and fade the roof.
 game.player.position=game.level.model.tavern.outside;game.level.stream_at(game.player.position,true);clear_enemies();await frames(3)
 var tavern=game.level.loaded[game.level.model.tavern.cell].buildings[0]
 var door=tavern.position+Vector2(120,320)
 game.player.position=door;game.controls.left_id=0;game.controls.movement=Vector2.UP
 await frames(35)
 game.controls.reset()
 check(game.player.position.y<tavern.position.y+285,"player physically walks through building doorway")
 await frames(24)
 check(tavern.roof_alpha<.1,"roof fades away near and inside building")
 game.player.position=tavern.position+Vector2(-230,400)
 await frames(30)
 check(tavern.roof_alpha>.9,"roof returns after departure with hysteresis")
 var interiors_ok=true
 for chunk in game.level.loaded.values():
  for building in chunk.buildings:
   if building.modular:
    if building.blocked(building.position+building.door_position+Vector2(0,-22),15):
     interiors_ok=false;print("BLOCKED DOOR ",building.data)
    continue
   for y in range(150,340,20):
    if building.blocked(building.position+Vector2(120,y),15):interiors_ok=false
 check(interiors_ok,"generated room aisles and door approaches stay free of furniture")
 var seller=game.level.model.investigation.people[game.keeper.case_id]
 game.strategy.state.time=100-seller.schedule_offset
 seller.position=game.level.model.civilians.work_point(seller);game.keeper.position=seller.position;game.keeper.set_process(false)
 game.player.position=game.keeper.position+Vector2(0,55);await frames(2)
 check(game.nearby_npc()==game.keeper,"keeper can be reached inside tavern")
 game.view.refresh_values();game.controls.reset()
 touch=InputEventScreenTouch.new();touch.index=8;touch.pressed=true;touch.position=game.view.interact.get_global_rect().get_center();game._input(touch)
 check(game.controls.right_id==-1 and not game.firing(),"interaction button touch cannot capture aim or fire")
 game.interact();check(game.mode=="trade" and game.rumor_known,"explicit NPC interaction opens paused trade and reveals rumour")
 var hp=game.player.hp;game.player.hp=30;game.money=60
 check(Trade.buy(game,"heal").begins_with("Purchased") and game.inventory.counts.heal==1 and game.money==36,"paid healing adds one item and deducts exact price")
 game.resume();game.inventory.use("heal");check(game.player.hp==75,"healing item restores full HP")
 var armorer
 for person in game.level.model.investigation.people.values():
  if person.get("service","")=="armory" and person.faction=="beaver":armorer=person;break
 game.strategy.state.time=100-armorer.schedule_offset;armorer.position=game.level.model.civilians.work_point(armorer);armorer.cell=Vector2i(armorer.position/800)
 game.player.position=armorer.position+Vector2(0,55);game.level.stream_at(game.player.position,true);game.strategy.update_civilians()
 for chunk in game.level.loaded.values():
  for npc in chunk.npcs:
   if npc.case_id==armorer.id:game.merchant=npc;npc.set_process(false)
 game.mode="trade"
 var before=game.money
 Trade.buy(game,"damage");check(game.damage_level==1 and game.money==before-25,"damage upgrade is purchased")
 game.money=0;Trade.buy(game,"rate");check(game.rate_level==0 and game.money==0,"insufficient funds never become negative")
 game.money=200;game.purchase("rate");game.purchase("rate");check(game.rate_level==1,"same-frame double purchase is debounced")
 game.resume();clear_enemies();await frames(2)
 var test_pos=game.level.model.tavern.outside
 # v0.9 projectiles, including missiles, respect real cover.
 var body=StaticBody2D.new();body.position=test_pos+Vector2(70,0);body.collision_layer=1;body.collision_mask=0
 var c=CollisionShape2D.new();var shape=RectangleShape2D.new();shape.size=Vector2(12,120);c.shape=shape;body.add_child(c);game.world.add_child(body)
 game.player.position=test_pos+Vector2(180,0);game.player.hp=75;await frames(3)
 game.launch(test_pos,Vector2.RIGHT,"rocket",false)
 var rocket=game.shots.get_child(-1);rocket.age=1.2;rocket.speed=490
 await frames(27)
 check(game.player.hp==75,"rocket respects real wall cover")
 game.player.hp=75;game.launch(test_pos,Vector2.RIGHT,"log",true);var log=game.shots.get_child(-1)
 await frames(12);check(not is_instance_valid(log),"ordinary log remains blocked by same wall")
 body.queue_free();await frames(2)
 for kind in ["axe","blueprint","log"]:
  game.launch(test_pos+Vector2(-60,70),Vector2.DOWN,kind,kind=="log");var shot=game.shots.get_child(-1);var direction=shot.direction
  game.player.position+=Vector2(20,0);await frames(3)
  check(is_instance_valid(shot) and shot.direction==direction,kind+" has no homing")
  if is_instance_valid(shot):shot.queue_free()
 check(Balance.ENEMIES.lumberjack.melee>=75 and Balance.SPEEDS.axe>480 and Balance.SPEEDS.blueprint>590,"dangerous melee and new projectile configuration")
 # Purchased upgrades must change actual shots and the actual weapon clock.
 var shot_origin=test_pos+Vector2(-60,70)
 var shot_direction=Vector2.DOWN
 for direction in [Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP]:
  var target=shot_origin+direction*96
  if Contact.clear(game,shot_origin,target) and not game.level.blocked(target,22):
   shot_direction=direction
   break
 var victim=game.create_enemy("engineer",shot_origin+shot_direction*96)
 victim.set_physics_process(false)
 await frames(2)
 game.launch(shot_origin,shot_direction,"log",true)
 await frames(12)
 check(victim.hp==84-int(Balance.LOG_DAMAGE*1.25),"purchased damage changes real projectile damage")
 victim.queue_free();game.player.position=test_pos;game.player.cooldown=0
 game.controls.right_id=2;game.controls.aiming=Vector2.DOWN
 await frames(2)
 check(game.player.cooldown>0 and game.player.cooldown<Balance.FIRE_INTERVAL,"purchased rate reduces real weapon cooldown")
 game.controls.reset()
 check(Projectile.rocket_phase(.05)==0 and Projectile.rocket_phase(.15)==1 and Projectile.rocket_phase(.5)==2 and Projectile.rocket_phase(1.2)==3,"rocket phases follow compact launch timing")
 # Give the rocket a valid launch lane outside the player's hurtbox.
 var launch_point=test_pos+Vector2(-60,70)
 game.player.position=launch_point+Vector2(125,35)
 await frames(2)
 rocket=game.launch(launch_point,Vector2.RIGHT,"rocket",false)
 rocket.age=.4
 var angle=rocket.direction.angle();await frames(1)
 check(is_instance_valid(rocket) and absf(angle_difference(angle,rocket.direction.angle()))<=Balance.TURN_RATE/60+.01,"rocket turn rate stays bounded")
 if is_instance_valid(rocket):
  rocket.age=1.2;var locked=rocket.direction;game.player.position+=Vector2(0,150);await frames(4)
  check(is_instance_valid(rocket) and rocket.direction==locked,"locked rocket can miss a moving player")
  if is_instance_valid(rocket):rocket.queue_free()
 # LOS and memory must never be replaced with hidden player coordinates.
 game.player.position=test_pos+Vector2(100,0)
 var enemy=game.create_enemy("engineer",test_pos);enemy.aim=Vector2.RIGHT;enemy.set_physics_process(false)
 await frames(2);enemy.update_enemy(.2)
 check(enemy.alerted and enemy.last_seen==game.player.position,"visible player creates permanent hostility and last-seen memory")
 body=StaticBody2D.new();body.position=test_pos+Vector2(45,0);body.collision_layer=1;body.collision_mask=0
 c=CollisionShape2D.new();shape=RectangleShape2D.new();shape.size=Vector2(12,200);c.shape=shape;body.add_child(c);game.world.add_child(body)
 var memory=enemy.last_seen;game.player.position=test_pos+Vector2(130,30);await frames(3);enemy.update_enemy(.2)
 check(enemy.alerted and not enemy.visible_target and enemy.last_seen==memory,"hostility persists but hidden target does not update memory")
 var fresh=game.create_enemy("lumberjack",test_pos);fresh.aim=Vector2.RIGHT;fresh.set_physics_process(false);fresh.update_enemy(.2)
 check(not fresh.alerted,"unaware enemy cannot detect through wall")
 enemy.queue_free();fresh.queue_free();body.queue_free()
 # Stream far away, then revisit: v0.4 preserves identities instead of farming respawn epochs.
 var old_cell=game.level.model.tavern.cell
 var province=game.strategy.state.key(old_cell)
 var epoch=game.strategy.state.territories[province].militia.map(func(r):return r.id);epoch.sort()
 var unique=game.trump.get_instance_id()
 game.player.position=Vector2(9200,4400);game.level.stream_at(game.player.position,true);await frames(3)
 check(not game.level.loaded.has(old_cell) and game.trump.get_instance_id()==unique,"chunks unload but unique Trump persists")
 game.player.position=Vector2(old_cell)*800+Vector2(400,440);game.level.stream_at(game.player.position,true);await frames(3)
 var revisited=game.strategy.state.territories[province].militia.map(func(r):return r.id);revisited.sort()
 check(revisited==epoch,"distant revisit preserves provincial soldier identities without respawn farming")
 check(game.level.loaded.size()<=9 and game.level.enemy_count()<=Balance.ENEMY_CAP,"revisit retains object/population bounds")
 # Move to the unique NPC for scripted finale acceptance; this is fixture setup, not a playthrough claim.
 game.player.position=game.trump.position+Vector2(0,55);game.level.stream_at(game.player.position,true);clear_enemies();await frames(3)
 check(game.mode=="playing","approaching Trump alone does not win")
 game.interact();check(game.mode=="comic","explicit Trump interaction opens visual comic")
 var page=game.finale.page;game.finale.advance();check(game.finale.page==page+1 and game.mode=="comic","comic advances through distinct panels")
 while game.mode=="comic":game.finale.advance()
 check(game.mode=="cutscene" and is_instance_valid(game.finale.car),"comic starts actual Roadster sequence")
 var car_start=game.finale.car.position
 # Advance the real cutscene update, including exterior boarding and takeoff.
 for i in range(240):game.finale._process(1.0/30)
 check(game.mode=="victory" and game.finale.boarded,"boarding and vertical takeoff complete before victory")
 # Death preserves world progress and loses half the carried cash.
 game.restart();await frames(3)
 var lumber=game.create_enemy("lumberjack",game.player.position+Vector2(0,50));lumber.aim=Vector2.UP;lumber.set_physics_process(false)
 lumber.update_enemy(.2);lumber.update_enemy(Balance.ENEMIES.lumberjack.windup+.03)
 check(game.player.dead and game.mode=="dead","actual lumberjack melee kills full-health player after windup")
 game.restart();await frames(3);var old_seed=game.world_seed
 game.money=100;game.damage_level=3;game.rate_level=2;game.rumor_known=true
 game.player.damage(999);check(game.mode=="dead","lethal damage opens death screen")
 game.restart();await frames(3)
 check(game.world_seed==old_seed and game.money==50 and game.damage_level==3 and game.rate_level==2 and game.rumor_known and game.player.hp==75,"death respawns in the same world, retains upgrades and loses half carried cash")
 check(not game.level.explored.is_empty(),"respawn retains explored geography")
 for i in range(3):game.restart();await frames(2)
 check(game.display.viewport.get_children().filter(func(child):return child is Node2D)==[game.world],"restarts do not accumulate world roots")
 for i in range(100):
  game.launch(game.player.position,Vector2.UP,"log",true)
  game.shots.get_child(-1).age=6
 await frames(3);check(game.shots.get_child_count()==0,"100 expired shots are freed")
 check(game.atmosphere.lights.size()==14,"dynamic lighting pool remains bounded")
 print("RESULT ",checks-errors,"/",checks)
 game.queue_free();await frames(4);await create_timer(.6).timeout;quit(1 if errors else 0)
