extends SceneTree
var game
func _initialize():call_deferred("run")
func run():
 root.content_scale_size=Vector2i(540,960);root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS;root.size=Vector2i(540,960)
 game=preload("res://scripts/game.gd").new();root.add_child(game);game.start_level(73421);game.resume();game.sound.muted=true
 for actor in game.combatants:
  if is_instance_valid(actor):actor.queue_free()
 game.player.set_physics_process(false)
 await create_timer(.5).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://docs/evidence/art-refresh/forest-progress.png")
 game.queue_free();await process_frame;await create_timer(.6).timeout;quit()
