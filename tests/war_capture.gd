extends SceneTree
const Game=preload("res://scripts/game.gd")
func _initialize():call_deferred("run")
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 var game=Game.new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true
 game.player.hp=100000
 var t=game.strategy.state.territories["zone-0-3"]
 game.player.position=t.base.parking.get_center()+Vector2(-110,-40);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing()
 for i in range(30):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://builds/v080/parking.png")
 game.view.strategy_menu();game.view.strategy_view.computer(t.id)
 for i in range(3):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://builds/v080/fleet-ui.png")
 game.view.strategy_view.open("territory")
 for i in range(3):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://builds/v080/live-map.png")
 game.queue_free();await process_frame;await process_frame;quit()
