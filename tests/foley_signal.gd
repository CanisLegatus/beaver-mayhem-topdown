extends SceneTree
const FieldTap=preload("res://tests/field_hud_tap.gd")
# Whole-game capture after the master bus, not a direct sound-bank test.
const Game=preload("res://scripts/game.gd")
var game
var mic:=AudioEffectCapture.new()
var failures:=0
var proof:=PackedByteArray()
func _initialize():run.call_deferred()

func check(ok:bool,what:String):
 if not ok:
  failures+=1
  printerr("FAIL: ",what)

func record(duration:float,label:String,keep:=true)->float:
 mic.clear_buffer()
 await create_timer(duration).timeout
 var data:=mic.get_buffer(mic.get_frames_available())
 var peak:=0.0
 var energy:=0.0
 var bytes:=PackedByteArray()
 if keep:bytes.resize(data.size()*4)
 for i in data.size():
  var x:Vector2=data[i]
  peak=maxf(peak,maxf(absf(x.x),absf(x.y)))
  energy+=x.length_squared()
  if keep:
   bytes.encode_s16(i*4,roundi(clampf(x.x,-1,1)*32767))
   bytes.encode_s16(i*4+2,roundi(clampf(x.y,-1,1)*32767))
 if keep:proof.append_array(bytes)
 print(label," frames=",data.size()," dB RMS=",snappedf(linear_to_db(sqrt(energy/maxi(2,data.size()*2))),.1)," peak=",snappedf(peak,.00001)," variants=",game.sound.variants)
 check(data.size()>0 and peak<.99,"valid unclipped Master: "+label)
 return peak

func approach(p:Vector2):
 game.player.position=p
 game.camera.reset_smoothing();game.level.stream_at(p,true)
 game.external_action_age=0.0
 await physics_frame;await physics_frame;await process_frame;await process_frame

func run():
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume()
 game.sound.muted=false
 if not game.sound.music_muted:game.sound.toggle_music()
 mic.buffer_length=8
 AudioServer.add_bus_effect(0,mic)
 await approach(game.level.home_site.door)
 game.interact()
 if game.home_room==null:printerr("home entry failed");quit(1);return
 var home=game.home_room
 await create_timer(.8).timeout
 home.walking_to=home.cell_center(Vector2i(10,4))
 var from=home.avatar
 check(await record(1.7,"home")>.01,"home steps")
 print("home movement: ",from, " -> ",home.avatar)
 check(game.sound.variants.has("step_tile") and game.sound.variants.has("step_wood"),"slate hall changes to boards")
 home.walking_to=Vector2.INF
 await create_timer(.8).timeout
 check(await record(.45,"idle",false)<.00001,"quiet at rest")
 game.sound.muted=true
 home.walking_to=home.cell_center(Vector2i(10,10))
 check(await record(1.1,"muted",false)<.00001,"quiet when muted")
 game.sound.muted=false
 # Press the stick against a closed exterior wall after actual movement.
 home.avatar=home.cell_center(Vector2i(9,11))
 home.walking_to=Vector2.INF
 game.controls.left_id=32;game.controls.movement=Vector2.LEFT
 await create_timer(.72).timeout
 var still:Vector2=home.avatar
 var prior:int=game.sound.stamp
 check(await record(.6,"against wall",false)<.00001,"no looping footsteps at a wall")
 check(still.distance_to(home.avatar)<.1 and game.sound.stamp==prior,"blocked joystick is not travel")
 game.controls.reset()
 game._close_home()
 var list:Array=game.building_portals.by_id.values()
 list.sort_custom(func(a,b):return Vector2(a.door).distance_squared_to(game.player.position)<Vector2(b.door).distance_squared_to(game.player.position))
 for site:Dictionary in list:
  if site.kind!="house":continue
  var safe:Dictionary=game.building_portals.resolve(game.level,site.id)
  if safe.is_empty():continue
  await approach(safe.approach)
  var local:Dictionary=game.nearby_building()
  if not local.is_empty() and local.id==site.id:break
 var button:Button=game.view.hud.building_button if game.view.hud.building_button.visible else game.view.hud.interact
 await FieldTap.tap(button)
 await create_timer(.8).timeout
 if game.separated==null:printerr("building entry failed");quit(1);return
 var room=game.separated
 var longest:=PackedVector2Array()
 for goal in room.plan.anchors:
  var path=room._route(room._cell(room.avatar),goal)
  if path.size()>longest.size():longest=PackedVector2Array(path)
 room.walk_route=PackedVector2Array(longest)
 print("building target ",longest)
 from=room.avatar
 game.sound.variants.clear()
 check(await record(2.2,"other house")>.01,"ordinary building steps")
 print("interior movement: ",from," -> ",room.avatar)
 game._close_separate()
 await create_timer(1.0).timeout
 game.sound.variants.clear()
 game.controls.left_id=31;game.controls.movement=Vector2.RIGHT
 from=game.player.position
 check(await record(1.5,"outside")>.01,"world steps")
 check(game.sound.variants.has("step_grass") or game.sound.variants.has("step_stone"),"actual street contact played")
 print("street movement: ",from," -> ",game.player.position)
 game.controls.reset()
 AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
 if "--audio-proof" in OS.get_cmdline_user_args():
  var wav=AudioStreamWAV.new()
  wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=roundi(AudioServer.get_mix_rate())
  wav.stereo=true;wav.data=proof
  wav.save_to_wav("user://steps.wav")
  print(ProjectSettings.globalize_path("user://steps.wav"))
 game.queue_free()
 await process_frame;await process_frame
 print("FOLEY failures: ",failures)
 quit(1 if failures>0 else 0)
