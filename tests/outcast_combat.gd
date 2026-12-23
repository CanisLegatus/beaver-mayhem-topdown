extends SceneTree

const Balance=preload("res://scripts/balance.gd")
const Game=preload("res://scripts/game.gd")
const Motion=preload("res://scripts/combat/player_motion.gd")
const Contact=preload("res://scripts/combat/contact.gd")
const Mist=preload("res://scripts/combat/outcast_abilities.gd")
const Rage=preload("res://scripts/combat/rage.gd")
const Outcasts=preload("res://scripts/strategy/outcasts.gd")
const State=preload("res://scripts/strategy/world_state.gd")
const Raids=preload("res://scripts/strategy/boss_raids.gd")
var failures=0
var game
var player

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
 if not ok:failures+=1
 print("PASS " if ok else "FAIL ",label)

func frames(n:int):
 for i in range(n):await physics_frame

func mechanics():
 var light=Motion.new()
 var heavy=Motion.new()
 heavy.carried_weight=70
 var first=light.advance(Vector2.RIGHT,230,1.0/60)
 check(first.x>0 and first.x<230,"inertial acceleration responds immediately")
 for i in range(60):light.advance(Vector2.RIGHT,230,1.0/60)
 check(light.advance(Vector2.LEFT,230,1.0/60).x>0,"direction reversal preserves part of velocity")
 check(light.advance(Vector2.ZERO,230,1.0/60).x>0,"braking decelerates instead of snapping")
 for i in range(1450):heavy.advance(Vector2.RIGHT,230,1.0/60)
 check(heavy.fatigue>.95 and heavy.velocity.x>100 and heavy.velocity.x<145,"heavy walking increases fatigue without immobilizing")
 check(heavy.dodge(Vector2.ZERO) and heavy.dodge_velocity.x>0 and heavy.stamina==0,"loaded dodge uses last input and spends the only charge")
 check(not heavy.dodge(Vector2.LEFT),"active dodge rejects repeated input")
 for i in range(505):heavy.advance(Vector2.ZERO,230,1.0/60)
 check(heavy.fatigue<.01 and heavy.stamina>0 and not heavy.ready_to_dodge() and heavy.invulnerable==0,"rest removes fatigue before the charge is restored")
 var light_charge=Motion.new()
 light_charge.dodge(Vector2.RIGHT)
 for i in range(18*60):light_charge.advance(Vector2.RIGHT,230,1.0/60)
 check(not light_charge.ready_to_dodge(),"unburdened dodge cannot repeat before 19 seconds")
 for i in range(65):light_charge.advance(Vector2.RIGHT,230,1.0/60)
 check(light_charge.ready_to_dodge(),"unburdened dodge recovers in about 19 seconds")
 var heavy_charge=Motion.new()
 heavy_charge.carried_weight=70
 heavy_charge.fatigue=1
 heavy_charge.dodge(Vector2.RIGHT)
 for i in range(28*60):heavy_charge.advance(Vector2.RIGHT,230,1.0/60)
 check(not heavy_charge.ready_to_dodge(),"loaded dodge cannot repeat after 28 seconds of heavy walking")
 for i in range(66):heavy_charge.advance(Vector2.RIGHT,230,1.0/60)
 check(heavy_charge.ready_to_dodge(),"fully fatigued charge recovers in about 29 seconds")
 check(Contact.in_arc(Vector2.ZERO,Vector2.RIGHT,Vector2(44,0),54,1) and not Contact.in_arc(Vector2.ZERO,Vector2.RIGHT,Vector2(55,0),54,1) and not Contact.in_arc(Vector2.ZERO,Vector2.RIGHT,Vector2(0,24),54,1),"melee sector rejects lateral and out-of-reach targets")

func wall_at(point:Vector2)->StaticBody2D:
 var body=StaticBody2D.new()
 body.position=point
 body.collision_layer=1
 body.collision_mask=0
 var collider=CollisionShape2D.new()
 var rect=RectangleShape2D.new()
 rect.size=Vector2(22,128)
 collider.shape=rect
 body.add_child(collider)
 game.world.add_child(body)
 return body

func clear_arena(zone)->Vector2:
 for cell in zone.cells:
  for local_x in [295,405,505]:
   for local_y in [285,410,555]:
    var point=Vector2(cell)*800+Vector2(local_x,local_y)
    game.level.stream_at(point,true)
    if not zone.bounds.grow(-320).has_point(point):continue
    var clear=true
    for x in range(-270,271,30):
     if game.level.blocked(point+Vector2(x,0),25):clear=false;break
    if clear:return point
 return Vector2.INF

func campaign():
 var s=game.strategy.state
 var model=game.level.model
 var frontier=s.territories.frontier
 var geometry=model.chunk_count==27 and model.province_offset==3 and s.territories.size()==50
 for coordinate in [0,1,2,24,25,26]:
  for cell in [Vector2i(13,coordinate),Vector2i(coordinate,13)]:
   geometry=geometry and s.key(cell)=="frontier"
 check(geometry and s.key(Vector2i(3,3))=="zone-0-0" and s.key(Vector2i(23,23))=="zone-6-6","49 full provinces surrounded by three neutral chunks on each side")
 var variety={}
 var edges={}
 for camp in frontier.camps.values():
  variety[camp.capacity]=true
  var cell=Vector2i(camp.position/800)
  if cell.x<3:edges.west=true
  if cell.x>=24:edges.east=true
  if cell.y<3:edges.north=true
  if cell.y>=24:edges.south=true
 check(edges.size()==4 and variety.size()>1 and s.hostile("player","outcast"),"all four edges have persistent Outcast camps with varying populations")
 check(s.territories.values().all(func(t):return t.owner!="outcast"),"outcasts begin on the frontier before taking provinces")
 check(not s.has_outcast_occupation("frontier") and s.territories.keys().all(func(id):return not s.has_outcast_occupation(id)),"new worlds have no Outcast occupation terrain, including the frontier camps")
 check(s.COLORS.outcast.get_luminance()<.13,"Outcast faction color is charcoal black")
 var elites=frontier.militia.filter(func(r):return r.kind==Outcasts.ELITE)
 check(elites.size()>1 and not s.leaders.records.has(Outcasts.ELITE) and elites[0].id!=elites[1].id,"rare elite Outcasts have distinct records outside the unique boss registry")
 if not elites.is_empty():
  var legacy={"id":"leader-outcast_leader","kind":Outcasts.ELITE,"faction":"outcast","hp":117,"alive":true,"position":elites[0].position,"physical":true,"leader":true,"route":[],"route_index":0}
  s.leaders.records[Outcasts.ELITE]=legacy
  check(s.valid_payload(s.snapshot()),"former unique mist leader is a valid old save")
  Outcasts.adopt_legacy_elite(s)
  check(legacy in frontier.militia and legacy.hp==117 and not legacy.has("leader") and not legacy.physical,"legacy mist leader migrates with its wound and soldier identity")
 s.change_owner("frontier","outcast")
 check(frontier.owner=="neutral" and not s.can_attack("beaver","frontier"),"frontier cannot be captured through either ownership or assault")
 var ids={}
 for record in frontier.militia:ids[record.id]=true
 s.tick_interval=1e6
 s.time=frontier.next_raid
 Outcasts.advance_frontier(s)
 var operation={}
 for order in s.operations.values():
  if order.source=="frontier":operation=order;break
 check(not operation.is_empty(),"timed frontier raid launches from an actual camp")
 if operation.is_empty():return {}
 check(operation.soldiers.size()>=4 and operation.soldiers.size()<=12 and not operation.has("vehicle_ids") and operation.soldiers.all(func(r):return ids.has(r.id) and r not in frontier.militia),"raid moves originating soldier IDs into a variable infantry roster")
 for i in range(450):
  s.advance(.5)
  s.motion.pump(Time.get_ticks_usec()+4000)
  if operation.status not in ["Preparing","Traveling"]:break
 check(operation.status=="Assaulting" and s.battles.battles.has(operation.id),"frontier raiders physically march into the normal territorial battle")
 var home=s.territories[operation.target]
 if operation.status=="Assaulting":
  for record in operation.defenders:s.battles.loss(operation.id,record.id,record.get("faction",home.owner))
  operation.defenders.clear()
  var winning_ids=operation.soldiers.map(func(r):return r.id)
  var defending_leaders=s.leaders.defending(operation)
  if not defending_leaders.is_empty():
   var defender=defending_leaders[0]
   defender.position=home.control+Vector2(0,900)
  s.finish(operation)
  check(home.owner=="outcast" and home.cells.size()==9 and frontier.owner=="neutral" and (home.militia+operation.soldiers).map(func(r):return r.id)==winning_ids,"victorious raiders split into province garrison and returning original IDs; frontier remains neutral")
  check(s.has_outcast_occupation(home.id) and not s.has_outcast_occupation("frontier"),"a successful frontier assault unlocks occupation terrain in the captured province only")
  var historical=s.snapshot()
  var trial=State.new()
  trial.territories=historical.territories
  trial.operations=historical.operations
  trial.target=historical.target
  trial.territories[home.id].erase("outcast_occupation")
  trial.restore_outcast_occupation()
  check(trial.has_outcast_occupation(home.id),"legacy snapshot recovers occupation from completed frontier assault")
  trial.change_owner(home.id,"beaver")
  check(not trial.has_outcast_occupation(home.id),"liberation clears Outcast occupation")
  trial.change_owner(home.id,"outcast")
  trial.restore_outcast_occupation()
  check(not trial.has_outcast_occupation(home.id),"ordinary ownership edit cannot enable occupation, even with old raid history")
 var boss=s.leaders.records.elder
 var commander=s.leaders.records.musk
 var origin=s.key(Vector2i(boss.position/800))
 var raid={}
 for t in s.territories.values():
  if not s.hostile(t.owner,boss.faction):continue
  var route=s.logistics.route(boss.position,t.control,boss.faction,t.id)
  if not route.is_empty():
   raid={"id":"qa-raid","source":origin,"target":t.id,"faction":boss.faction,"soldiers":[1,2,3,4,5,6],"status":"Traveling"}
   break
 if not raid.is_empty():
  s.operations[raid.id]=raid
  for i in range(32):
   s.leaders.consider_raid(raid)
   if boss.has("raid"):break
  var original:Vector2=boss.position
  Raids.advance(s,boss,.5)
  check(boss.get("raid","")==raid.id and boss.position.distance_to(original)<=Raids.MARCH_SPEED*.5+.01 and not boss.position.is_equal_approx(original),"existing boss walks with its faction attack")
  var saved=s.snapshot()
  check(saved.leaders.elder.id==boss.id and saved.leaders.elder.raid==raid.id,"raid uses one persistent boss anchor")
  raid.status="Assaulting"
  boss["raid_arrived"]=true
  check(s.leaders.support(raid)==[boss],"only the arrived boss is available to the assault")
  raid.status="Completed"
  Raids.advance(s,boss,.5)
  s.operations.erase(raid.id)
 else:check(false,"eligible world boss road route")
 var musk_trial={"id":"qa-musk","source":s.key(Vector2i(commander.position/800)),"target":home.id,"faction":"spacex","soldiers":[1,2,3,4,5,6]}
 for i in range(20):s.leaders.consider_raid(musk_trial)
 check(not commander.has("raid"),"Musk excluded from the new raid mechanic")
 check(s.validate().is_empty() and s.valid_payload(s.snapshot()),"unique IDs, tickets and save validation")
 return home

func run():
 mechanics()
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game)
 game.start_level(42,6)
 player=game.player
 game.immortal=false
 var home=campaign()
 if home.is_empty():quit(1);return
 var center=clear_arena(home)
 check(center.is_finite(),"find an open streamed combat area")
 if not center.is_finite():quit(1);return
 game.strategy.set_process(false)
 game.controls.reset()
 for actor in game.combatants:actor.queue_free()
 player.position=center-Vector2(150,0)
 game.camera.reset_smoothing()
 var wall=wall_at(center-Vector2(74,0))
 await frames(3)
 check(not game.line_clear(player.position,center) and Contact.ray(game,player.position,center,7,player.get_rid()).get("collider")==wall,"projectiles hit the wall before the target")
 var hurt_target=game.create_enemy("outcast",player.position+Vector2(-65,18))
 hurt_target.set_physics_process(false)
 await frames(2)
 var sent=game.launch(player.position,Vector2.LEFT,"log",true)
 check(is_instance_valid(sent),"source-free player projectile can fire from the owner's position")
 await frames(8)
 check(player.hp==75 and hurt_target.hp==Balance.ENEMIES.outcast.hp-Balance.LOG_DAMAGE,"shot skips shooter and hits visible torso beyond the movement circle")
 hurt_target.queue_free()
 game.controls.left_id=1
 game.controls.movement=Vector2.RIGHT
 game.controls.right_id=2
 game.controls.aiming=Vector2.LEFT
 var button=game.view.hud.dodge
 var tap=InputEventScreenTouch.new()
 tap.index=3
 tap.pressed=true
 check(is_equal_approx(button.size.x,50) and not game.view.hud.dodge_at(button.get_global_transform()*Vector2(1,1)),"round dodge control leaves its corners available to gameplay")
 tap.position=button.get_global_transform()*Vector2(button.size/2)
 game._input(tap)
 check(game.controls.left_id==1 and game.controls.right_id==2 and player.locomotion.dodge_velocity.x>0,"touch dodge keeps both twin-stick contacts active")
 check(not player.can_take_hit(70),"dodge ignores high damage inside the invulnerability window")
 await frames(22)
 check(player.position.x<wall.position.x-10 and player.can_take_hit(70),"dodge stops at a wall and invulnerability ends")
 game.controls.reset()
 var scout=game.create_enemy("outcast",wall.position-Vector2(75,0))
 player.position=center+Vector2(130,0)
 var crossed=false
 var phased=false
 var phase_speed=0.0
 var protected_phase=false
 for i in range(95):
  await physics_frame
  phased=phased or scout.mist.phasing()
  if scout.mist.phasing():
   phase_speed=maxf(phase_speed,scout.velocity.length())
   var old_hp=scout.hp
   scout.damage(12)
   protected_phase=protected_phase or (scout.hp==old_hp and not scout.targetable())
  crossed=crossed or (phased and scout.position.x>wall.position.x+28 and not scout.mist.phasing() and (scout.collision_mask&1)!=0)
 check(phased and crossed and is_equal_approx(phase_speed,310.0),"outcast crosses real geometry at 310 and regains wall collision")
 check(protected_phase and scout.targetable(),"phase ignores damage through the hurtbox and damage resumes on emergence")
 scout.queue_free()
 wall.queue_free()
 await frames(2)

 player.position=center
 var pack=[]
 for direction in [Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
  var member=game.create_enemy("outcast",center+direction*141)
  member.combat_target=player
  pack.append(member)
 await physics_frame
 player.remove_meta("outcast_slots")
 var slots=pack.map(func(member):return member.mist.pack.slot(member,player))
 check(slots.all(func(direction):return direction.length()>.9) and slots[0].dot(slots[1])<0 and slots[1].dot(slots[2])<0,"pack allocates distinct approach sides per target")
 var dodger=pack[0]
 for member in pack:member.set_physics_process(false)
 dodger.mist.pack.threat_delay=0
 var incoming=game.launch(dodger.position-Vector2(108,0),Vector2.RIGHT,"log",true,"player",player,false)
 if is_instance_valid(incoming):incoming.set_physics_process(false)
 await physics_frame
 check(is_instance_valid(incoming) and dodger.mist.pack.evade(dodger) and absf(dodger.velocity.x)<.01 and dodger.state=="PackEvade","pack reaction dodges a genuine incoming projectile transversely")
 if is_instance_valid(incoming):incoming.queue_free()
 for member in pack:member.queue_free()
 await frames(2)
 player.hp=75
 player.hit_grace=0
 player.body_direction=Vector2.RIGHT
 player.locomotion.stop_dodge()
 var leader=game.create_enemy("outcast_leader",center-Vector2(246,0))
 leader.set_physics_process(false)
 leader.combat_target=player
 var shot=game.launch(leader.position+Vector2(27,0),Vector2.RIGHT,"mist",false,"outcast",leader,false)
 check(is_instance_valid(shot),"mist projectile created through the normal weapon path")
 for i in range(45):
  await physics_frame
  if player.status.blind>0:break
 check(player.hp==75-Balance.SHOT_DAMAGE.mist and player.status.blind>=1.5-1.0/60-0.0001 and player.status.blind<=1.5,"mist projectile damages once and applies 1.5-second blindness")
 player.status.apply_blind()
 player.status.advance(.5)
 player.status.apply_blind()
 player.status.advance(1.49)
 check(player.status.blind>0 and player.status.blind<.02,"repeated blindness refreshes instead of stacking")
 player.status.advance(.01)
 check(is_zero_approx(player.status.blind),"vision restores at the end of blindness")

 check(leader.mist.prepare_trap(leader,player) and leader.mist.trap_at.x<player.position.x,"ambush chooses a valid point behind player orientation")
 var fixed:Vector2=leader.mist.trap_at
 player.position=center+Vector2(125,0)
 leader.mist.phase=Mist.Phase.DISSOLVE
 leader.mist.clock=.01
 leader.mist.attack_tick(leader,.02)
 check(leader.mist.hidden() and leader.mist.trap_at==fixed and not leader.targetable(),"dissolve locks the trap in world space")
 leader.mist.attack_tick(leader,Mist.TRAP_WARNING+.01)
 check(player.hp==75-Balance.SHOT_DAMAGE.mist and leader.position.distance_to(fixed)<120 and leader.targetable(),"leaving the ambush area avoids damage and the leader returns")
 player.hp=75;player.hit_grace=0
 player.position=fixed
 leader.mist.phase=Mist.Phase.TRAP
 leader.mist.clock=.01
 leader.mist.attack_tick(leader,.02)
 check(player.hp==75-Mist.TRAP_DAMAGE,"ambush hits a target inside its radius")
 player.hp=75;player.hit_grace=0
 player.position=fixed
 player.locomotion.cooldown=0
 player.locomotion.stamina=100
 player.locomotion.dodge(Vector2.RIGHT)
 leader.mist.phase=Mist.Phase.TRAP
 leader.mist.clock=.01
 leader.mist.attack_tick(leader,.02)
 check(player.hp==75,"dodge invulnerability avoids a blast even before leaving its radius")
 leader.mist.phase=Mist.Phase.DISSOLVE
 leader.damage(1000)
 check(leader.dead and leader.mist.phase==Mist.Phase.FREE,"leader death cancels a pending ambush")
 var elder=game.create_enemy("elder",center-Vector2(205,0))
 elder.set_physics_process(false)
 elder.combat_target=player
 elder.boss.cooldowns.fireball=0
 check(elder.boss.update(0) and elder.boss.pending=="fireball","existing world boss telegraphs a ready ability")
 elder.boss.update(.47)
 check(game.fields.count("fireball",elder)==1,"elder releases fireball after a shortened readable windup")
 elder.queue_free()

 var lumber=game.create_enemy("lumberjack",center+Vector2(115,0))
 lumber.set_physics_process(false)
 lumber.hp=12
 for i in range(500):
  lumber.pursuit_id="test-rage-%d"%i
  if posmod((lumber.pursuit_id+":rage:"+str(game.world_seed)).hash(),100)<Rage.CHANCE_PERCENT:break
 check(lumber.rage.tick(lumber,player,0) and lumber.rage.phase==Rage.Phase.WINDUP,"rare deterministic rage trigger telegraphs")
 lumber.rage.tick(lumber,player,Rage.WINDUP)
 check(lumber.hp==12 and not lumber.can_take_hit(40),"rage self hit never heals an already wounded lumberjack")
 lumber.rage.tick(lumber,player,Rage.DURATION+.01)
 var original_hp: int=lumber.hp
 lumber.rage.tick(lumber,player,Rage.HEAL_INTERVAL)
 check(lumber.can_take_hit(40) and lumber.hp==original_hp+Rage.HEAL_PER_TICK,"rage protection ends and health recovers gradually")
 for i in range(60):lumber.rage.tick(lumber,player,Rage.HEAL_INTERVAL)
 check(lumber.hp==150 and lumber.rage.phase==Rage.Phase.SPENT,"rage completes once without a loop")
 lumber.pursuit_id=""
 player.locomotion.carried_weight=38
 player.locomotion.stamina=32
 var store=preload("res://scripts/investigation/save_store.gd").new()
 var path="user://qa-outcast-combat.save"
 var wrote=store.save_game(game,path)
 var loaded=store.load_game(game,path) if wrote==OK else wrote
 check(loaded==OK and game.player.locomotion.carried_weight==38 and game.player.locomotion.stamina==32 and game.strategy.state.territories.frontier.militia.any(func(r):return r.kind==Outcasts.ELITE),"save and reload retains load, stamina and persistent elite records")
 check(loaded==OK and game.strategy.state.has_outcast_occupation(home.id),"save and reload preserves proven Outcast occupation")
 if FileAccess.file_exists(path):DirAccess.remove_absolute(path)
 game.queue_free()
 await process_frame
 quit(0 if failures==0 else 1)
