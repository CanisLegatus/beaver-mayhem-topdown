extends SceneTree
## Capture the actual title and settings routes. Run using a disposable save directory.
const Game=preload("res://scripts/game.gd")
var output:="/tmp/bm-front-visual"
var game:Node
var failures:=0
func _initialize():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):output=arg.trim_prefix("capture=")
 _run.call_deferred()

func _page()->Control:
 return game.view.panel.get_node_or_null("FrontMenu")

func _tap(id:String)->void:
 var page=_page()
 var target=page.get_node_or_null(id) as Button if page else null
 if not is_instance_valid(target) or target.disabled:
  failures+=1;printerr("FAIL menu control: ",id);return
 var p=target.get_global_rect().get_center()
 for pressed in [true,false]:
  var event=InputEventMouseButton.new()
  event.position=p;event.global_position=p;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
  root.push_input(event,true)
  await process_frame

func _shot(id:String)->void:
 if not is_instance_valid(_page()):failures+=1;printerr("FAIL no live menu ",id);return
 RenderingServer.render_loop_enabled=true
 await process_frame
 await RenderingServer.frame_post_draw
 var shot=root.get_texture().get_image()
 if shot.is_empty() or shot.save_png(output.path_join(id+".png"))!=OK:
  failures+=1;printerr("FAIL menu capture ",id)
 RenderingServer.render_loop_enabled=false

func _run()->void:
 if DisplayServer.get_name()=="headless":
  printerr("This test needs a real Godot display.");quit(2);return
 DirAccess.make_dir_recursive_absolute(output)
 root.content_scale_size=Vector2i(960,540)
 root.size=Vector2i(1600,900)
 RenderingServer.render_loop_enabled=false
 game=Game.new();root.add_child(game)
 var timeout=Time.get_ticks_msec()+90000
 while game.mode=="loading" and Time.get_ticks_msec()<timeout:await process_frame
 await _shot("01-title")
 await _tap("Settings");await _shot("02-graphics")
 await _tap("Tab_audio");await _shot("03-audio")
 await _tap("Tab_controls");await _shot("04-controls")
 await _tap("Back")
 await _tap("Load");await _shot("05-saves")
 await _tap("Back")
 game.show_screen("paused")
 game.view.open_graphics("paused")
 await _shot("06-pause-settings")
 await _tap("Back")
 if game.mode!="paused":
  failures+=1;printerr("FAIL settings must return to pause")
 print("Front menu real-render capture failures: ",failures)
 game.queue_free();await process_frame
 quit(0 if failures==0 else 1)
