extends SceneTree

const Game=preload("res://scripts/game.gd")
const Life=preload("res://scripts/strategy/civilian_life.gd")
const W=preload("res://scripts/strategy/war_balance.gd")
const Signals=preload("res://scripts/strategy/map_signals.gd")
var failures=0

func _initialize():call_deferred("run")

func check(ok,message):
 if ok:print("PASS ",message)
 else:failures+=1;push_error("FAIL "+message)

func run():
 var game=Game.new()
 root.add_child(game);game.start_level(42);game.resume()
 game.sound.muted=true
 game.set_process(false);game.world.process_mode=Node.PROCESS_MODE_DISABLED;game.view.set_process(false)
 var rt=game.strategy;var s=rt.state;var life=game.level.model.civilians
 check(Life.clock_text(0)=="09:00" and Life.clock_text(360)=="21:00" and Life.clock_text(720)=="09:00","shared clock wraps every twelve minutes")
 var mixed=0
 for id in life.service_posts:
  var post=life.service_posts[id]
  var chunk=game.level.model.chunks[Vector2i(post.rect.position/800)]
  if chunk.buildings.any(func(b):return b.type in ["house","cabin","mansion"]):mixed+=1
 check(mixed>0 and life.service_posts.keys().all(func(id):return life.staff_at(id).get("workplace","")==id),"every service receives a seller even in a mixed residential chunk")
 var post_id=life.service_posts.keys()[0];var seller=life.staff_at(post_id)
 check(life.available(seller,s),"seller is already at the post at opening")
 s.time=360;check(not life.available(seller,s),"service closes at 21:00")
 seller.alive=false;seller["died_at"]=s.time
 s.time+=Life.VACANCY-1;life.update_staff(s)
 check(life.staff_at(post_id).id==seller.id,"no replacement before three full days")
 s.time+=3;life.update_staff(s)
 var successor=life.staff_at(post_id)
 check(successor.alive and successor.id.begins_with("citizen-") and successor.workplace==post_id and not seller.alive,"an actual local resident succeeds the deceased seller")
 check(W.MODELS.values().all(func(spec):return spec.speed>W.UNIT_MOTION.lumberjack.sprint),"all cruise speeds exceed the fastest ordinary sprint")
 var guard=Vector2(2380,3000)
 var across=Vector2(2440,3000)
 var far=Vector2(2710,3000)
 var security=s.security
 check(not security.permits_combat("redneck",guard,"","spacex",across),"adjacent garrisons cannot exchange fire without a battle")
 check(security.permits_combat("player",across,"","redneck",guard) and security.permits_combat("redneck",guard,"","player",across),"cross-border response band is reciprocal")
 check(not security.permits_combat("player",far,"","redneck",guard),"a distant shooter cannot farm guards over the border")
 game.world.process_mode=Node.PROCESS_MODE_INHERIT
 game.player.set_physics_process(false)
 game.player.position=Vector2(4910,1240)
 game.level.stream_at(game.player.position,true)
 var shooter=game.create_enemy("lumberjack",Vector2(4740,1240))
 shooter.faction="redneck";shooter.operation_id="patrol:zone-1-0";shooter.set_physics_process(false)
 var bystander=game.create_enemy("engineer",Vector2(4820,1240))
 bystander.faction="spacex";bystander.operation_id="patrol:zone-2-0";bystander.set_physics_process(false)
 await physics_frame
 await physics_frame
 check(not game.clear_fire_lane(shooter,shooter.position,game.player.position,game.player),"a bystander blocks the player's firing lane")
 var hp=bystander.hp
 var projectile=game.launch(shooter.position+Vector2(30,0),Vector2.RIGHT,"axe",false,shooter.faction,shooter)
 projectile.target_actor=game.player
 projectile._physics_process(.16)
 check(projectile.spent and bystander.hp==hp,"a bystander absorbs an existing projectile without taking damage")
 bystander.queue_free();shooter.queue_free()
 game.world.process_mode=Node.PROCESS_MODE_DISABLED
 var quiet=s.territories["zone-0-4"]
 for v in s.fleet.vehicles.values():
  if v.role=="infantry":v.status="Loading"
 s.report_attack(quiet.id,quiet.control)
 s.time+=W.RESERVE_DELAY
 s.advance_defense(0.0)
 check(not quiet.reserves_sent,"a lack of available trucks leaves the defense request eligible to retry")
 for v in s.fleet.vehicles.values():
  if v.role=="infantry":v.status="Parked"
 s.time+=W.RESERVE_RETRY
 s.advance_defense(0.0)
 var trips=s.operations.values().filter(func(o):return o.target==quiet.id and o.get("purpose","")=="reinforce")
 check(quiet.reserves_sent and trips.size()>0 and trips.size()<=2,"failed defense dispatch retries once vehicles become available")
 s.time+=W.RESERVE_RETRY
 s.advance_defense(0.0)
 check(s.operations.values().filter(func(o):return o.target==quiet.id and o.get("purpose","")=="reinforce").size()==trips.size(),"a successful request does not duplicate its dispatch")
 if not trips.is_empty():
  var trip=trips[0]
  for vehicle in trip.vehicle_ids:s.fleet.damage(vehicle,999)
  var walkers=trip.soldiers.duplicate()
  var before=quiet.militia.size()
  for r in walkers:r.position=quiet.control;r.physical=true
  s.advance_stranded(trip,.5)
  check(not walkers.is_empty() and trip.status=="Completed" and quiet.militia.size()==before+walkers.size(),"physically presented wreck survivors can finish their march and complete the reinforcement")
 var t=s.territories["zone-1-2"]
 game.player.position=t.control
 check(rt.begin_capture(t.id,"beaver"),"player can begin capture at HQ")
 check(Signals.capture_details(rt,t).contains("защитники"),"HUD describes remaining defenders as the blocker")
 t.militia.clear();t.garrison=0
 game.view.toggle_map()
 rt._process(.5)
 check(game.mode=="map" and t.capture>0,"manual capture advances while the live map is open")
 s.report_attack(t.id,t.control)
 var local="patrol:"+t.id
 check(s.battles.battles[local].status=="Active","valid attack creates a local battle")
 s.change_owner(t.id,"beaver")
 check(s.battles.battles[local].status=="Ended" and not t.has("attack_started"),"ownership transfer ends a stale patrol battle")
 game.queue_free()
 for i in range(3):await process_frame
 print("V094_AUDIT failures=",failures)
 quit(failures)
