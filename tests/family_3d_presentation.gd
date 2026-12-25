extends SceneTree
const FieldTap=preload("res://tests/field_hud_tap.gd")
# Regression shared by both activities. Opens both using the real in-house
# buttons instead of mounting their viewports in an artificial root scene.
const Game=preload("res://scripts/game.gd")
const ActivityAwait=preload("res://tests/activity_await.gd")
var checks:=0
var failures:=0

func _initialize()->void:
 _run.call_deferred()

func _check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL family 3D presentation: ",label)

func _peak(capture:AudioEffectCapture)->float:
 var peak:=0.0
 var count:=capture.get_frames_available()
 if count>0:
  for frame:Vector2 in capture.get_buffer(count):
   peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))
 return peak

func _run()->void:
 var game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1)
 game.resume()
 game.sound.muted=false
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await physics_frame;await physics_frame
 game.interact()
 var home=game.home_room
 if home==null:
  _check(false,"real house entry");quit(1);return
 var mix_bus:=AudioServer.get_bus_index(&"SFX")
 var capture:=AudioEffectCapture.new()
 AudioServer.add_bus_effect(mix_bus,capture,0)
 var flows=[
  ["kitchen","kitchen_interaction_point","Готовить"],
  ["billiards","billiards_interaction_point","бильярд"]
 ]
 for flow in flows:
  var id:String=flow[0]
  home.avatar=home.call(flow[1])
  await process_frame;await process_frame
  var button:Button=game.view.hud.interact
  _check(button.visible and String(flow[2]) in button.text,id+" shared action visible at fixture")
  await FieldTap.tap(button)
  await ActivityAwait.mounted(game,id+"_room")
  var room:Control=game.get(id+"_room")
  if room==null or game.mode!=id:
   _check(false,id+" mounts");quit(1);return
  var viewport:SubViewport=room.sub
  _check(viewport.own_world_3d and viewport.audio_listener_enable_3d,id+" enables spatial listener in isolated 3D viewport")
  _check(is_instance_valid(viewport.get_camera_3d()),id+" has current camera for listener")
  _check(Vector2(viewport.size).distance_to(room.scene.get_global_rect().size*Vector2(root.size)/root.get_visible_rect().size)<2.,id+" does not halve both axes")
  _check(viewport.msaa_3d!=Viewport.MSAA_DISABLED,id+" applies multisampling to its own viewport")
  var sounds:Dictionary=room.audio if id=="kitchen" else room.stage.sounds
  _check(sounds.size()>=4,id+" loads distinct sounds")
  for key in sounds:
   var player:AudioStreamPlayer3D=sounds[key]
   _check(player.stream!=null and player.stream.get_length()>0.0 and player.bus==&"SFX",id+"/"+str(key)+" loaded and routed through SFX bus")
  var cue:AudioStreamPlayer3D=sounds["porcelain"] if id=="kitchen" else sounds["cue"]
  game.sound.muted=true
  if id=="kitchen":room._play_cue("porcelain")
  else:room._impact("cue",Vector2.ZERO,1.0)
  _check(not cue.playing,id+" respects the existing mute")
  game.sound.muted=false
  capture.clear_buffer()
  if id=="kitchen":room._play_cue("porcelain")
  else:room._impact("cue",Vector2.ZERO,1.0)
  _check(cue.playing,id+" cue starts when SFX are enabled")
  await create_timer(.14).timeout
  var peak:=_peak(capture)
  print(id+" SFX bus peak amplitude: %.4f"%peak)
  _check(peak>.001,id+" emits audible PCM on the SFX mixer, not just a playing flag")
  if id=="kitchen":room._play_cue("porcelain")
  else:room._impact("cue",Vector2.ZERO,1.0)
  room.set_focused(false)
  _check(not cue.playing or cue.stream_paused,id+" audio cannot continue during focus loss")
  room.set_focused(true)
  room.cancel()
  await process_frame;await process_frame
  _check(game.mode=="home" and not game.simulating(),id+" returns to home without resuming outside world")
 AudioServer.remove_bus_effect(mix_bus,0)
 game.sound.muted=true
 game.queue_free()
 await process_frame
 # Positional Vorbis playback releases its last packet on the audio thread.
 # Leave actual mixer time to retire streams before quitting a headless run.
 await create_timer(.30).timeout
 print("Family 3D presentation: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
