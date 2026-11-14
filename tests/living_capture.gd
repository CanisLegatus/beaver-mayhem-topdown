extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
func _initialize():call_deferred("run")
func frames(n):
 for i in range(n):await process_frame
func capture(name):
 await frames(5);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://builds/v090/"+name+".png")
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.start_level(42);game.sound.muted=true;game.show_screen("menu")
 await capture("menu")
 game.resume();game.player.hp=10000;game.player.max_hp=10000
 game.strategy.set_process(false)
 for f in ["spacex","beaver","redneck"]:
  var center=Vector2(6000,1240) if f=="spacex" else Vector2(2000,10040) if f=="beaver" else Vector2(2000,1240)
  game.player.position=center;game.level.stream_at(center,true);game.camera.reset_smoothing();game.strategy.update_structures();game.strategy.update_civilians();game.strategy.update_transport();game.strategy.update_presence()
  await capture("world-"+f)
 game.inventory.counts={"heal":3,"speed":2,"resurrection":1};game.view.inventory_panel();await capture("inventory")
 game.resume();game.view.toggle_map();await capture("map")
 game.resume();game.player.position=Vector2(2000,10040);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing()
 var elder=game.create_enemy("elder",game.player.position+Vector2(100,-160));elder.set_physics_process(false);elder.faction="beaver";elder.boss.pending="seismic"
 var rask=game.create_enemy("raskolnikov",game.player.position+Vector2(-100,-160));rask.set_physics_process(false);rask.faction="redneck"
 game.fields.spawn("blue_fire",game.player.position+Vector2(0,-100),elder)
 await capture("bosses")
 game.mode="menu";game.atmosphere.set_process(false)
 for player in [game.sound.music_player,game.atmosphere.ambient]:
  if is_instance_valid(player):player.stream_paused=false;player.stop();player.stream=null
 await create_timer(.25).timeout
 game.queue_free();await frames(3);quit()
