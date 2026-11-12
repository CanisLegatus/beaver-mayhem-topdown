extends SceneTree
const Game=preload("res://scripts/game.gd")
const Balance=preload("res://scripts/balance.gd")
var errors=0
func check(ok,msg):
 if not ok:errors+=1;push_error(msg)
 else:print("PASS ",msg)
func _initialize():call_deferred("run")
func wait_frames(n):
 for i in range(n):await physics_frame
func run():
 var game=Game.new();root.add_child(game);game.restart()
 await wait_frames(3)
 for a in game.world.get_children():
  if a is CharacterBody2D and a!=game.player:a.set_physics_process(false)
 check(Balance.ENEMIES.lumberjack.melee>=Balance.PLAYER_HP,"melee can kill full HP beaver")
 check(Balance.SPEEDS.axe>270 and Balance.SPEEDS.blueprint>380,"enemy projectiles accelerated")
 # Shot passes through the actual sawmill collision and reaches player behind it.
 game.player.position=Vector2(1020,2000)
 game.launch(Vector2(750,2000),Vector2.RIGHT,"rocket",false)
 var rocket=game.shots.get_child(-1);rocket.age=1.2;rocket.speed=490
 await wait_frames(38)
 check(game.player.hp==13,"rocket ignores shed and damages player on contact")
 game.restart();await wait_frames(2)
 for a in game.world.get_children():
  if a is CharacterBody2D and a!=game.player:a.set_physics_process(false)
 game.player.position=Vector2(540,2300)
 game.launch(Vector2(540,2100),Vector2.RIGHT,"rocket",false)
 rocket=game.shots.get_child(-1)
 var start=rocket.position
 await wait_frames(45)
 check(not is_instance_valid(rocket) or rocket.position.distance_to(start)<310,"rocket startup remains compact")
 game.queue_free();await wait_frames(3);await create_timer(.6).timeout
 quit(errors)
