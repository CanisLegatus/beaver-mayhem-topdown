extends SceneTree
const Game=preload("res://scripts/game.gd")
const Balance=preload("res://scripts/balance.gd")
var game
var errors=0
func check(ok,msg):
 if ok:print("PASS ",msg)
 else:errors+=1;push_error(msg)
func frames(n):
 for i in range(n):await physics_frame
func _initialize():call_deferred("run")
func run():
 game=Game.new();root.add_child(game);game.start_level(1);game.view.panel.hide()
 for a in game.level.active_enemies:
  if is_instance_valid(a):a.set_physics_process(false)
 check(Balance.ENEMIES.lumberjack.melee>=75,"full-health melee is lethal")
 var start=game.player.position
 game.launch(start,Vector2.RIGHT,"rocket",false)
 var rocket=game.shots.get_child(-1);game.player.position=start+Vector2(0,240)
 var max_side=0.0
 for i in range(48):
  await frames(1)
  if is_instance_valid(rocket):max_side=maxf(max_side,absf(rocket.position.x-start.x))
 check(max_side<180,"startup arc remains on-screen and compact")
 if is_instance_valid(rocket):rocket.age=6
 await frames(2)
 check(not is_instance_valid(rocket),"rocket lifetime is finite")
 game.queue_free();await frames(3);await create_timer(.6).timeout;quit(errors)
