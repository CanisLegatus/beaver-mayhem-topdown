extends SceneTree

const Game=preload("res://scripts/game.gd")
const B=preload("res://scripts/balance.gd")
var game
var failures=0
const CENTER=Vector2(10800,12390)

func _initialize():run.call_deferred()

func frames(count:int):
 for i in range(count):await physics_frame

func check(ok:bool,label:String):
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1

func place_player(point:Vector2):
 game.player.position=point
 game.camera.reset_smoothing()
 game.camera.force_update_scroll()

func run():
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.start_level(42,1);game.resume();game.sound.muted=true
 game.strategy.set_process(false);game.level.set_process(false)
 game.player.set_physics_process(false)
 place_player(CENTER)
 game.level.stream_at(CENTER,true)
 for chunk in game.level.loaded.values():
  for child in chunk.get_children():child.free()
  chunk.props.clear();chunk.buildings.clear()
 for child in game.level.get_children():
  if child is StaticBody2D:child.free()
 game.level.river_cells.clear()
 for actor in game.combatants.duplicate():
  if is_instance_valid(actor):actor.free()
 game.combatants.clear()
 var s=game.strategy.state
 s.reputation.redneck=-90;s.reputation.spacex=-90
 s.security.assault("frontier",CENTER,"redneck");s.security.assault("frontier",CENTER,"spacex")
 await frames(2)

 var monster=game.create_enemy("outcast",CENTER-Vector2(64,0))
 var initial_hp:int=game.player.hp
 for i in range(18):
  game.player.position.x+=B.PLAYER_SPEED/60.0
  await physics_frame
 check(game.player.hp==initial_hp-B.ENEMIES.outcast.damage and monster.position.x>CENTER.x-28,"moving claw hits a player running straight once")
 monster.queue_free()
 await frames(2)

 game.player.hp=75;game.player.hit_grace=0;place_player(CENTER)
 monster=game.create_enemy("outcast",CENTER-Vector2(64,0))
 await frames(10)
 check(monster.mist.phase==monster.mist.Phase.CLAW,"claw is committed before lateral dodge")
 game.player.position.y-=96.0
 await frames(7)
 check(game.player.hp==75,"leaving the locked claw arc avoids damage")
 monster.queue_free()
 await frames(2)

 var view_scale:float=game.graphics.CAMERA_ZOOMS[0]/game.camera.zoom.x
 for k in ["lumberjack","engineer"]:
  place_player(CENTER)
  var offset=(Vector2(550,0) if k=="lumberjack" else Vector2(574,320))*view_scale
  var actor=game.create_enemy(k,CENTER-offset)
  actor.strategic_id="range-"+k
  actor.patrol_origin=actor.position;actor.aim=Vector2.RIGHT
  actor.set_physics_process(false)
  await frames(2)
  game.strategy.battle.update(actor,.1)
  check(actor.windup>0 and game.allows_visible_ranged_attack(actor,game.player),"strategic "+k+" begins a shot beyond its base range while visible")
  actor.set_physics_process(true)
  var fired=false
  for i in range(44):
   await physics_frame
   if game.shots.get_children().any(func(shot):return shot.source_actor!=null and shot.source_actor.get_ref()==actor):fired=true;break
  check(fired,"strategic "+k+" releases a real projectile")
  actor.queue_free()
  for shot in game.shots.get_children():shot.queue_free()
  await frames(2)

 var scout_offset=Vector2(maxf(490,540*view_scale),0)
 var scout=game.create_enemy("lumberjack",CENTER-scout_offset)
 scout.set_physics_process(false);scout.aim=Vector2.LEFT
 scout.tactics.observe(.2)
 check(scout.visible_target,"pursuit lumberjack sees a player from visible range beyond normal vision")
 scout.position=CENTER-Vector2(720,0);scout.patrol_origin=scout.position;scout.strategic_id="offscreen"
 game.strategy.battle.update(scout,.1)
 check(not game.allows_visible_ranged_attack(scout,game.player) and scout.windup==0,"draw margin does not extend off-screen attacks")
 scout.position=CENTER-scout_offset
 game.level.solid(Rect2(CENTER-Vector2(280,90),Vector2(20,180)))
 await frames(2)
 game.strategy.battle.update(scout,.1)
 check(game.allows_visible_ranged_attack(scout,game.player) and scout.windup==0,"wall blocks long-range engagement inside the viewport")
 check(is_equal_approx(B.CHARGE_WINDUP,.60) and is_equal_approx(B.TROOP_CHARGE_WINDUP,.65) and is_equal_approx(B.AXE_WINDUP,.38),"charge warning is 0.60 seconds and axe timing is distinct")
 game.queue_free()
 await process_frame
 quit(failures)
