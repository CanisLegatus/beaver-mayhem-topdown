extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
func _initialize():call_deferred("run")
func snap(name):
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://docs/"+name+"-v02.png")
func clean():
 for a in game.level.active_enemies:
  if is_instance_valid(a):a.queue_free()
 game.level.active_enemies=[]
func run():
 root.content_scale_size=Vector2i(540,960);root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS;root.size=Vector2i(540,960)
 game=Game.new();root.add_child(game);game.start_level(73421);game.show_screen("menu")
 await create_timer(.4).timeout;await snap("menu")
 game.resume();clean();await create_timer(.35).timeout;await snap("river-start")
 root.content_scale_size=Vector2i(540,1200);root.size=Vector2i(540,1200)
 await create_timer(.2).timeout;await snap("river-tall")
 root.content_scale_size=Vector2i(540,960);root.size=Vector2i(540,960)
 game.player.position=game.level.model.tavern.position+Vector2(0,65);game.level.stream_at(game.player.position,true);clean();game.camera.reset_smoothing()
 await create_timer(.7).timeout;await snap("tavern-interior")
 game.interact();await create_timer(.15).timeout;await snap("trade")
 game.resume();game.rumor_known=true;game.view.toggle_map();await create_timer(.1).timeout;await snap("world-map")
 game.resume();game.player.position=game.trump.position+Vector2(0,60);game.level.stream_at(game.player.position,true);clean();game.camera.reset_smoothing();await create_timer(.5).timeout
 game.launch(game.player.position+Vector2(70,-130),Vector2.LEFT,"rocket",false)
 await create_timer(.32).timeout;await snap("rocket")
 for shot in game.shots.get_children():shot.queue_free()
 game.interact();await create_timer(.1).timeout;await snap("comic")
 while game.mode=="comic":game.finale.advance()
 await create_timer(4.4).timeout;await snap("roadster-takeoff")
 await create_timer(2.7).timeout;await snap("victory")
 game.queue_free();await process_frame;await create_timer(.6).timeout;quit()
