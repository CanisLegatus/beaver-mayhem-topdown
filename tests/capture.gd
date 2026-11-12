extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
func _initialize(): call_deferred("run")
func snap(name):
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://docs/"+name+".png")
func run():
 root.content_scale_size=Vector2i(540,960)
 root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 root.size=Vector2i(540,960)
 game=Game.new();root.add_child(game)
 await create_timer(0.3).timeout
 await snap("menu")
 game.restart()
 game.player.aim=Vector2.UP
 for actor in game.world.get_children():
  if actor is CharacterBody2D and actor!=game.player: actor.set_physics_process(false)
 await create_timer(0.4).timeout
 await snap("loading-yard")
 game.player.position=Vector2(540,1340)
 game.camera.reset_smoothing()
 game.launch(Vector2(525,1260),Vector2.UP,"log",true)
 game.launch(Vector2(650,1150),Vector2.DOWN,"blueprint",false)
 await create_timer(0.1).timeout
 await snap("timber-works")
 game.player.position=Vector2(540,740)
 game.camera.reset_smoothing()
 game.launch(Vector2(650,600),Vector2.LEFT,"rocket",false)
 await create_timer(0.6).timeout
 await snap("executive-yard")
 game.queue_free();await process_frame
 await create_timer(0.6).timeout
 quit()
