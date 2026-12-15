extends SceneTree
# Run in two distinct Godot processes with --write and --read against the
# same isolated XDG_DATA_HOME. Radio/effect changes must not touch a save.
const Audio=preload("res://scripts/audio.gd")
const Game=preload("res://scripts/game.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const PREFS:="user://test_transport_audio.cfg"
const CAMPAIGN:="user://test_pre_audio_campaign.dat"
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL audio preferences: ",what)

func _new_audio():
 var audio:=Audio.new()
 audio.preferences_path=PREFS
 root.add_child(audio)
 return audio

func _run()->void:
 var args:=OS.get_cmdline_user_args()
 var game:=Game.new()
 root.add_child(game)
 await process_frame
 if "--write" in args:
  if FileAccess.file_exists(PREFS):DirAccess.remove_absolute(PREFS)
  var audio=_new_audio()
  _check(not audio.muted and not audio.music_muted and audio.radio_level==100,"fresh install default")
  game.start_level(42,8);game.resume()
  game.money=432
  _check(Save.new().save_game(game,CAMPAIGN)==OK,"existing version-4 campaign data")
  var digest:=FileAccess.get_sha256(CAMPAIGN)
  audio.muted=true
  audio.toggle_music()
  audio.cycle_radio();audio.cycle_radio();audio.cycle_radio()
  _check(audio.muted and audio.music_muted and audio.radio_level==25,"distinct settings")
  _check(FileAccess.file_exists(PREFS) and not FileAccess.file_exists(PREFS+".tmp"),"atomically saved preference file")
  _check(FileAccess.get_sha256(CAMPAIGN)==digest,"old campaign untouched")
  audio.queue_free()
 elif "--read" in args:
  var audio=_new_audio()
  _check(audio.muted and audio.music_muted and audio.radio_level==25,"reloaded across process restart")
  for bus in [&"Music",&"SFX",&"Ambience"]:_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(bus)),"muted bus "+str(bus))
  game.sound.preferences_path=PREFS
  game.sound.preferences_ready=false;game.sound._load_preferences();game.sound.preferences_ready=true
  _check(Save.new().load_game(game,CAMPAIGN)==OK and game.money==432,"old snapshot loads unchanged")
  _check(game.sound.muted and game.sound.music_muted and game.sound.radio_level==25,"campaign cannot override settings")
  var cfg:=ConfigFile.new()
  cfg.set_value("audio","sfx_muted","false")
  cfg.set_value("audio","music_muted",3)
  cfg.set_value("audio","radio_level",84)
  _check(cfg.save(PREFS)==OK,"write malformed-setting fixture")
  var clean=_new_audio()
  _check(not clean.muted and not clean.music_muted and clean.radio_level==100,"invalid old preference fields fall back individually")
  clean.queue_free()
  audio.queue_free()
 else:_check(false,"select --write or --read")
 game.queue_free()
 await process_frame;await process_frame
 print("AUDIO PREFS ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
