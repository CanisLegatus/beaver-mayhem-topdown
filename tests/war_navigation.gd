extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
func _initialize():call_deferred("run")
func frames(n):
 for i in range(n):await physics_frame
func run():
 game=Game.new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true
 game.player.position=Vector2(2000,11640);game.player.hp=1000000;game.camera.reset_smoothing();game.level.stream_at(game.player.position,true)
 game.strategy.set_process(false);game.strategy.virtualize_all();game.level.set_process(false)
 for actor in game.combatants:
  if is_instance_valid(actor):actor.queue_free()
 game.combatants.clear();game.level.active_enemies.clear()
 for chunk in game.level.loaded.values():
  for node in chunk.get_children():node.queue_free()
  chunk.props.clear();chunk.buildings.clear();chunk.npcs.clear();chunk.nav.fill_solid_region(chunk.nav.region,false)
 await frames(3)
 game.player.position=Vector2(2000,11450)
 # 88-unit passage, bounded by actual collision walls, narrows the normal 160-unit street.
 game.level.solid(Rect2(1700,11572,600,24));game.level.solid(Rect2(1700,11684,600,24));game.level.nav_revision+=1
 var left=game.create_enemy("beaver",Vector2(1760,11640));var right=game.create_enemy("beaver",Vector2(2240,11640))
 left.set_physics_process(false);right.set_physics_process(false)
 for tick in range(720):
  if tick%9==0:game.strategy.rebuild_grid()
  left.velocity=left.navigation.direction(game,left.position,Vector2(2240,11640),1.0/60)*70
  right.velocity=right.navigation.direction(game,right.position,Vector2(1760,11640),1.0/60)*70
  left.move_and_slide();right.move_and_slide();await frames(1)
 var passed=left.position.x>right.position.x
 print("NARROW_PATROLS left=",left.position," right=",right.position," passed=",passed)
 if not passed:push_error("FAIL opposing physical patrol bodies do not pass through an 88-unit corridor")
 else:print("PASS opposing physical patrol bodies pass the narrow corridor and resume their route")
 game.queue_free();await frames(3);quit(0 if passed else 1)
