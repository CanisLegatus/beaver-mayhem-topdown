extends SceneTree
var game
func _initialize():call_deferred("run")
func snap(name):
 for i in range(4):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://docs/evidence/v06/"+name+".png")
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size;root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 game=preload("res://scripts/game.gd").new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true
 game.money=500;game.strategy.state.observe("3,12")
 game.view.strategy_menu();await snap("factions")
 game.view.strategy_view.selected="3,12";game.view.strategy_view.open("territory");await snap("territory")
 game.view.strategy_view.open("diplomacy");await snap("diplomacy")
 game.view.strategy_view.open("news");await snap("news");game.resume()
 var t=game.strategy.state.territories["3,12"]
 t.buildings.fort={"level":1,"hp":70.0};t.buildings.workshop={"level":1,"hp":100.0}
 game.player.position=t.control+Vector2(0,70);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing();game.strategy.update_structures()
 await create_timer(.3).timeout;await snap("fort")
 game.queue_free();await process_frame;await create_timer(.5).timeout;quit()
