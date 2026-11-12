extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
func _initialize():call_deferred("run")
func run():
 game=Game.new();root.add_child(game);game.start_level(1);game.view.panel.hide()
 game.player.position=Vector2(2398,8437);game.level.stream_at(game.player.position,true)
 for actor in game.level.active_enemies:
  if is_instance_valid(actor):actor.set_physics_process(false)
 for i in range(30):
  var target=game.trump.position+Vector2(0,50)
  var move=game.navigate_to(game.player.position,target)
  print(i," pos=",game.player.position," cell=",Vector2i(game.player.position/800)," move=",move," los=",game.line_clear(game.player.position,target)," blocked=",game.level.blocked(game.player.position+move*32,17))
  game.controls.left_id=0;game.controls.movement=move
  await physics_frame
 game.queue_free();await process_frame;await create_timer(.6).timeout;quit()
