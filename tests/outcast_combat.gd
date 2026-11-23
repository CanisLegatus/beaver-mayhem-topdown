extends SceneTree

const Game=preload("res://scripts/game.gd")
const Motion=preload("res://scripts/combat/player_motion.gd")
const Contact=preload("res://scripts/combat/contact.gd")
const Mist=preload("res://scripts/combat/outcast_abilities.gd")
const Rage=preload("res://scripts/combat/rage.gd")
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
 check(heavy.dodge(Vector2.ZERO) and heavy.dodge_velocity.x>0 and heavy.stamina<60,"loaded dodge uses last input, raises cost and travels in the right direction")
 check(not heavy.dodge(Vector2.LEFT),"active dodge and cooldown reject repeated input")
 for i in range(505):heavy.advance(Vector2.ZERO,230,1.0/60)
 check(heavy.fatigue<.01 and heavy.stamina>87 and heavy.invulnerable==0,"rest restores fatigue and stamina, invulnerability expires")
 heavy.stamina=5
 check(not heavy.dodge(Vector2.RIGHT),"exhausted player cannot dodge")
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
 var home={}
 for t in s.territories.values():
  if t.owner=="outcast":home=t;break
 check(game.level.model.chunk_count==16 and s.territories.size()==26,"new campaign has 25 full 3x3 provinces and neutral frontier")
 check(not home.is_empty() and home.militia.size()==18 and s.hostile("player","outcast"),"outcast stronghold, roster and hostility")
 if home.is_empty():return {}
 var army=""
 for id in s.neighbors(home.id):
  army=s.order("outcast",id,12)
  if army!="":break
 check(army!="" and not s.operations.get(army,{}).has("vehicle_ids"),"outcast offensive has twelve persistent foot soldiers")
 if army!="":
  var operation=s.operations[army]
  for i in range(130):
   s.advance(.5)
   s.motion.pump(Time.get_ticks_usec()+2000)
   if operation.status!="Traveling":break
  check(operation.status=="Assaulting","outcast operation marches into a real contested territory")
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
 game.start_level(42,5)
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
 check(player.hp==75 and hurt_target.hp==0,"shot skips shooter and hits visible torso beyond the movement circle")
 hurt_target.queue_free()
 game.controls.left_id=1
 game.controls.movement=Vector2.RIGHT
 game.controls.right_id=2
 game.controls.aiming=Vector2.LEFT
 var button=game.view.hud.dodge
 var tap=InputEventScreenTouch.new()
 tap.index=3
 tap.pressed=true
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
 for i in range(95):
  await physics_frame
  phased=phased or scout.mist.phasing()
  crossed=crossed or (phased and scout.position.x>wall.position.x+28 and not scout.mist.phasing() and (scout.collision_mask&1)!=0)
 check(phased and crossed,"outcast crosses real geometry and regains wall collision")
 scout.queue_free()
 wall.queue_free()
 await frames(2)

 player.position=center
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
 check(player.hp==56 and player.status.blind>=1.5-1.0/60-0.0001 and player.status.blind<=1.5,"mist projectile damages once and applies 1.5-second blindness")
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
 check(player.hp==56 and leader.position.distance_to(fixed)<120 and leader.targetable(),"leaving the ambush area avoids damage and the leader returns")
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
 check(loaded==OK and game.player.locomotion.carried_weight==38 and game.player.locomotion.stamina==32 and game.strategy.state.leaders.records.has("outcast_leader"),"save and reload retains load, stamina and leader")
 if FileAccess.file_exists(path):DirAccess.remove_absolute(path)
 game.queue_free()
 await process_frame
 quit(0 if failures==0 else 1)
