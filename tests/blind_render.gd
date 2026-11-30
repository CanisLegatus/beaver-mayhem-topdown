extends SceneTree
const Game=preload("res://scripts/game.gd")
var game

func _initialize():run.call_deferred()

func sample()->Color:
 for frame in range(2):
  await process_frame
  await RenderingServer.frame_post_draw
 var picture=root.get_texture().get_image()
 return picture.get_pixelv(picture.get_size()/2)

func run():
 root.size=Vector2i(960,540)
 root.content_scale_size=root.size
 game=Game.new();root.add_child(game)
 if "--scaled-world" in OS.get_cmdline_user_args():
  game.graphics.resolution="540p"
  game.display.resize()
 game.resume()
 game.sound.muted=true
 game.camera.reset_smoothing()
 var probe=ColorRect.new()
 probe.position=game.player.position-Vector2.ONE*1000
 probe.size=Vector2.ONE*2000
 probe.z_index=4096
 probe.mouse_filter=Control.MOUSE_FILTER_IGNORE
 game.world.add_child(probe)
 probe.color=Color.RED
 var normal_red=await sample()
 probe.color=Color.BLUE
 var normal_blue=await sample()
 game.player.status.apply_blind()
 var blind_blue=await sample()
 probe.color=Color.RED
 var blind_red=await sample()
 game.player.status.blind=0
 var restored_red=await sample()
 var covered=absf(blind_red.r-blind_blue.r)<.01 and absf(blind_red.b-blind_blue.b)<.01
 var normal=normal_red.r>normal_blue.r+.4 and restored_red.r>blind_red.r+.4
 var ok=covered and normal
 print("PASS " if ok else "FAIL ","Opaque blindness hides different rendered backgrounds completely and restores the world")
 game.queue_free()
 await process_frame
 quit(0 if ok else 1)
