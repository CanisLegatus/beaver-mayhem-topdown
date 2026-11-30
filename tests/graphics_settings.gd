extends SceneTree

const Game=preload("res://scripts/game.gd")
const Graphics=preload("res://scripts/systems/graphics_settings.gd")
const TEST_PATH="user://graphics-settings-test.cfg"
var errors=0

func _initialize():call_deferred("run")

func check(ok:bool,message:String):
 if ok:print("PASS ",message)
 else:
  errors+=1
  push_error("FAIL "+message)

func find_button(game,label:String)->Button:
 for child in game.view.panel.get_children():
  if child is Button and child.text==label:return child
 return null

func run():
 var prefs=Graphics.new()
 prefs.settings_path=TEST_PATH
 if FileAccess.file_exists(TEST_PATH):DirAccess.remove_absolute(TEST_PATH)
 prefs.load_settings()
 check(prefs.resolution=="native" and prefs.camera_index==0,"fresh settings use native rendering and current camera")
 prefs.resolution="720p"
 check(prefs.render_size(Vector2i(2400,1080))==Vector2i(1600,720),"720p retains phone aspect ratio")
 prefs.resolution="540p"
 check(prefs.render_size(Vector2i(2400,1080))==Vector2i(1200,540),"540p retains phone aspect ratio")
 check(prefs.render_size(Vector2i(800,450))==Vector2i(800,450),"presets do not upscale a small surface")

 root.content_scale_size=Vector2i(960,540)
 game_checks.call_deferred()

func game_checks():
 var game=Game.new()
 game.graphics.settings_path=TEST_PATH
 root.add_child(game)
 game.sound.muted=true
 await process_frame
 var button=find_button(game,"GRAPHICS")
 check(is_instance_valid(button),"main menu opens graphics settings")
 if button:button.pressed.emit()
 check(game.mode=="graphics","graphics screen is reachable from the main menu")
 var options=game.view.panel.get_children().filter(func(child):return child is OptionButton)
 check(options.size()==2 and options[0].selected==0 and options[1].selected==0,"both independent controls show their defaults")
 var world=game.world
 var graph=game.strategy.state.logistics.roads
 var original_half:Vector2=game.view_world_half()
 var hud_viewport=game.view.hud.get_viewport()
 var render_viewport=game.display.viewport
 var surface=root.size
 if surface.x<2 or surface.y<2:surface=Vector2i(root.get_visible_rect().size)
 check(render_viewport.size==surface and hud_viewport==root and render_viewport!=hud_viewport,"native target matches surface and HUD stays in root")
 if options.size()==2:
  options[0].select(2)
  options[0].item_selected.emit(2)
  await process_frame
  check(game.graphics.resolution=="540p" and render_viewport.size==game.graphics.render_size(surface),"choosing 540p resizes only the active world render target")
  check(game.view_world_half().is_equal_approx(original_half) and game.view.hud.get_viewport()==hud_viewport,"reducing the render resolution preserves the world view and HUD viewport")
  options[1].select(2)
  options[1].item_selected.emit(2)
  check(game.camera.zoom.x>.82 and game.view_world_half().x<original_half.x,"camera preset immediately brings the camera closer")
 check(is_same(game.world,world) and is_same(game.strategy.state.logistics.roads,graph),"changing graphics keeps the live campaign and streamed world")

 var loaded=Graphics.new()
 loaded.settings_path=TEST_PATH
 loaded.load_settings()
 check(loaded.resolution=="540p" and loaded.camera_index==2,"both preferences reload independently of a campaign save")
 game.view.close_graphics()
 check(game.mode=="menu","Back returns to the opening menu")
 game.show_screen("paused")
 button=find_button(game,"GRAPHICS")
 check(is_instance_valid(button),"pause menu also opens graphics settings")
 if button:button.pressed.emit()
 game.view.close_graphics()
 check(game.mode=="paused","Back returns to pause")
 game.resume()
 await physics_frame
 await physics_frame
 game.camera.reset_smoothing()
 game.camera.force_update_scroll()
 var canvas=game.world.get_canvas_transform()
 var center=Vector2(render_viewport.get_visible_rect().get_center())
 check((canvas*game.camera.get_screen_center_position()).distance_to(center)<2.0,"camera and projectile geometry use the logical viewport")
 game.controls.mouse_active=true
 game.controls.mouse_position=canvas*(game.player.position+Vector2(200,-40))
 check(game.aim_input().distance_to(Vector2(200,-40))<.02,"mouse aim points to the same world coordinates after scaling")

 game.queue_free()
 await process_frame
 DirAccess.remove_absolute(TEST_PATH)
 quit(errors)
