extends SceneTree
## Use a clean, disposable XDG_DATA_HOME: this exercises real save/load.
const Game=preload("res://scripts/game.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const MAIN_ACTIONS=["NewGame","Continue","Load","Settings","Graphics","Audio","Exit","Guide","Districts"]
var game
var checks=0
var failures=[]
var capture_dir=""

func _initialize():
 for s in OS.get_cmdline_user_args():
  if s.begins_with("--capture-dir="):capture_dir=s.trim_prefix("--capture-dir=")
 call_deferred("run")

func verify(value:bool,description:String):
 checks+=1
 if not value:
  failures.append(description)
  printerr("CHECK FAILED: "+description)

func page()->Control:
 return game.view.panel.get_node_or_null("FrontMenu")

func press(id:String):
 var current=page()
 var control=current.get_node_or_null(id) if current else null
 verify(control is Button and not control.disabled,"Available button: "+id)
 if control is Button and not control.disabled:control.pressed.emit()

func capture(filename:String):
 if DisplayServer.get_name()=="headless" or capture_dir=="":return
 for i in range(3):await process_frame
 await RenderingServer.frame_post_draw
 var shot=root.get_texture().get_image()
 verify(not shot.is_empty() and shot.get_size().x>=960 and shot.get_size().y>=540,"Native game frame: "+filename)
 if not shot.is_empty():verify(shot.save_png(capture_dir.path_join(filename))==OK,"Saved "+filename)

func run():
 if OS.get_environment("XDG_DATA_HOME")=="":
  printerr("Set XDG_DATA_HOME to an isolated test directory.")
  quit(2)
  return
 for slot in [Save.PATH,Save.DISTRICT_PATH,Save.DISTRICT_STREETS_PATH]:
  if FileAccess.file_exists(slot):
   printerr("Test requires a clean save directory; existing save not touched.")
   quit(2)
   return
 game=Game.new()
 root.add_child(game)
 await process_frame
 verify(game.mode=="menu" and page()!=null,"Game opens on the actual main menu")
 if page()==null:quit(1);return
 var actual=page()
 verify(not game.view.hud.visible,"No in-game HUD over the menu")
 verify(actual.get_node("backdrop").texture!=null,"Menu artwork is loaded")
 verify(actual.heavy.has_char(0x0401) and actual.reading.has_char(0x0449),"Both fonts include Cyrillic")
 verify(actual.get_node("Continue").disabled,"Continue unavailable without a save")
 var stage=Rect2(Vector2.ZERO,Vector2(960,540))
 var buttons=[]
 for id in MAIN_ACTIONS:
  var btn=actual.get_node_or_null(id)
  verify(btn is Button and stage.encloses(Rect2(btn.position,btn.size)),id+" fits the menu")
  if btn is Button:buttons.append(btn)
 for i in buttons.size():
  for j in range(i+1,buttons.size()):
   verify(not Rect2(buttons[i].position,buttons[i].size).intersects(Rect2(buttons[j].position,buttons[j].size)),str(buttons[i].name)+" not overlapped by "+str(buttons[j].name))
 var splash:String=ProjectSettings.get_setting("application/boot_splash/image","")
 verify(ProjectSettings.get_setting("application/boot_splash/show_image",false) and splash.ends_with("/canis-legatus-splash.png"),"Canis Legatus art is the configured engine splash")
 verify(FileAccess.get_sha256(splash)=="c83af98be010006cd019f9bb36123ab6c70da7aef92e6847e55b38db88b89725","Splash matches supplied PNG")
 await capture("beaver-mayhem-main-menu.png")
 press("Load")
 verify(game.mode=="menu_load" and page().get_node("Slot0").disabled and page().get_node("Slot1").disabled and page().get_node("Slot2").disabled,"No fabricated saves")
 press("Back")
 press("Settings")
 verify(game.mode=="menu_settings","Settings opened")
 press("Sound")
 var old_sfx:bool=game.sound.muted
 var old_music:bool=game.sound.music_muted
 press("Sfx");verify(game.sound.muted!=old_sfx,"SFX toggle changes audio service")
 press("Sfx")
 press("Music");verify(game.sound.music_muted!=old_music,"Music toggle changes audio service")
 press("Music")
 for level in [75,50,25,0,100]:
  press("CarRadio")
  verify(game.sound.radio_level==level and game.sound.music_muted==old_music and game.sound.muted==old_sfx,"Car radio adjusts independently")
 press("Back");verify(game.mode=="menu_settings","Audio returns to Settings")
 press("Visual");verify(game.mode=="graphics","Graphics opens from Settings")
 var resolution=page().get_node("Resolution")
 resolution.select(2);resolution.item_selected.emit(2)
 verify(game.graphics.resolution=="540p","Graphics changed real render resolution")
 resolution.select(0);resolution.item_selected.emit(0)
 var camera=page().get_node("Camera")
 camera.select(1);camera.item_selected.emit(1)
 verify(game.graphics.camera_index==1,"Graphics uses real camera settings")
 camera.select(0);camera.item_selected.emit(0)
 var old_quality:bool=game.low_quality
 press("Quality");verify(game.low_quality!=old_quality,"Graphics toggles effects")
 press("Quality")
 press("Back");verify(game.mode=="menu_settings","Graphics returns to Settings")
 press("Back")
 press("Guide");verify(game.mode=="menu_help","Guide shortcut opens instructions")
 press("Back")
 press("Districts");verify(game.mode=="test_options" and game.view.test_return=="menu","Pilot shortcut opens real Test Options")
 game.show_screen("menu")
 press("Exit")
 verify(game.mode=="menu_exit" and page().has_node("Quit"),"Exit prompts before quitting")
 press("Back")
 var starts:int=game.restart_counter
 press("NewGame")
 verify(game.mode=="family_roulette" and game.roulette!=null,"New Game opens the appearance roulette")
 if game.roulette==null:quit(1);return
 var roulette=game.roulette
 var drawn:int=roulette.winner_id
 roulette.set_process(false)
 roulette.action.pressed.emit()
 for i in range(45):roulette._process(0.1)
 roulette._process(0.4)
 verify(roulette.stage==2,"The roulette settles before continuing")
 roulette.action.pressed.emit()
 verify(game.mode=="playing" and game.player_look_id==drawn and game.restart_counter==starts,"Confirmed draw enters the staged world once")
 game.money=2777
 var slot=Save.PATH
 verify(Save.new().save_game(game,slot)==OK,"Save writes a real campaign slot")
 game.money=0
 game.show_screen("menu")
 verify(not page().get_node("Continue").disabled,"Continue enabled after saving")
 press("Continue")
 verify(game.mode=="playing" and game.money==2777 and game.player_look_id==drawn,"Continue restores actual saved state and drawn look")
 game.show_screen("menu")
 press("Load");press("Slot2")
 verify(game.mode=="playing" and game.money==2777,"Load restores selected slot")
 DirAccess.remove_absolute(slot)
 print("Front menu: %d checks, %d failures."%[checks,failures.size()])
 # Free themed controls before draining the graphics frame, not during shutdown.
 game.queue_free()
 game=null
 for frame in range(4):await process_frame
 if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
 call_deferred("quit",0 if failures.is_empty() else 1)
