extends SceneTree
# Real campaign, actual HUD entrance/exit, actual bus schedule and same 3D carriage.
# --audio-proof additionally writes the stereo Master to user://bos-{bus,metro}.wav.
const Game=preload("res://scripts/game.gd")
var failures:=0
var checks:=0
var game
var mix
var mic:=AudioEffectCapture.new()
var zones:=AudioEffectCapture.new()
var samples:=PackedByteArray()
var zone_index:=-1
var bus_stamp=[]
var warned:=0
var opened:=0
var closed:=0

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL transit audio: ",what)

func _wait(sec:float)->void:
 await create_timer(sec).timeout

func _start()->void:
 mic.clear_buffer()
 if zone_index>=0:zones.clear_buffer()

func _read(which:AudioEffectCapture,label:String,keep:=true)->float:
 var data:=which.get_buffer(which.get_frames_available())
 var peak:=0.
 var energy:=0.
 var bytes:=PackedByteArray()
 if keep:bytes.resize(data.size()*4)
 for i in data.size():
  var point:Vector2=data[i]
  peak=maxf(peak,maxf(absf(point.x),absf(point.y)))
  energy+=point.length_squared()
  if keep:
   bytes.encode_s16(i*4,roundi(clampf(point.x,-1.,1.)*32767.))
   bytes.encode_s16(i*4+2,roundi(clampf(point.y,-1.,1.)*32767.))
 if keep:samples.append_array(bytes)
 print("CAPTURE ",label," frames=",data.size()," RMS=",snappedf(linear_to_db(sqrt(energy/maxi(2,data.size()*2))),.1),"dB peak=",peak)
 _check(data.size()>0 and peak<.99,"valid unclipped signal: "+label)
 return peak

func _save(name:String)->void:
 if "--audio-proof" in OS.get_cmdline_user_args():
  var wav=AudioStreamWAV.new()
  wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=roundi(AudioServer.get_mix_rate())
  wav.stereo=true;wav.data=samples
  wav.save_to_wav("user://"+name+".wav")
  print(ProjectSettings.globalize_path("user://"+name+".wav"))
 samples.clear()

func _approach(point:Vector2)->void:
 game.player.position=point
 game.level.stream_at(point,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.external_action_age=0.0
 await physics_frame;await physics_frame;await process_frame;await process_frame

func _motor(id:String):
 for motor in mix.motors:
  if motor.token=="bus:"+id:return motor
 return null

func _observe(run:Dictionary)->void:
 var stamp:Variant=mix.bus_cue_marks.get(run.id,[])
 if stamp==bus_stamp or stamp.is_empty():return
 bus_stamp=stamp
 match bus_stamp[2]:
  0:opened+=1
  1:warned+=1
  2:closed+=1

func _bus()->bool:
 var service=game.surface_bus
 var run:Dictionary=service.routes[0]
 var first_stop:Dictionary=run.phases[0].stop
 await _approach(first_stop.position)
 # Advance the already-running world schedule to just before a real curb
 # opening. This doesn't substitute a sound or change the onboard sequence.
 for i in 2000:
  if is_instance_valid(run.node) and run.phase.stop.id==first_stop.id and run.phase_clock<.35:break
  service.step(.05)
 if not is_instance_valid(run.node) or run.phase.stop.id!=first_stop.id:return false
 var physical:Sprite2D=run.node
 var d:float=Vector2(run.door).distance_to(first_stop.position)
 await _approach(Vector2(run.door).move_toward(first_stop.position,minf(d,49.)))
 _start()
 await _wait(.85)
 _observe(run)
 var approaching=_motor(run.id)
 _check(approaching!=null and approaching.engine.playing and run.open,"audible idle motor already in street and real doors open")
 if approaching==null or not run.open:return false
 var engine:AudioStreamPlayer2D=approaching.engine
 var playhead:=engine.get_playback_position()
 var before:float=approaching.speed
 var action:Button=game.view.hud.transit_button
 if not action.visible or action.disabled:return false
 await _tap(action)
 await _wait(.20)
 _check(game.mode=="transit" and game.separated.vehicle==physical,"boards the same bus through HUD")
 if game.mode!="transit":return false
 var ride=game.separated
 _check(_motor(run.id)==approaching and engine.playing and engine.get_playback_position()!=playhead,"same motor player, continuing playback on crossing")
 _check(_read(mic,"bus curb → opening → boarding")>.008,"board passage audible")
 var saw_warning_open:=false
 _start()
 var end:=Time.get_ticks_msec()+11000
 while approaching.speed<112. and Time.get_ticks_msec()<end:
  await process_frame
  _observe(run)
  if warned>0 and run.open and ride.exit_button.visible:saw_warning_open=true
 _check(saw_warning_open and warned==1 and opened==1 and closed==1,"one warning while exit is still available and one door close")
 _check(approaching.speed>before+100. and mix.cabin_blend>.96 and approaching.doppler>.98 and approaching.doppler<1.02 and not ride.exit_button.visible,"physical motion drives cabin audio with no self-Doppler")
 await _wait(.9)
 _check(_read(mic,"bus warning → closing → pull-away")>.024,"warning through launch audible")
 # Do not publish the accelerated gap between the take-off and braking takes.
 var next:Dictionary=run.phase.next
 for i in 3000:
  if run.phase.stop.id==next.id or run.phase.seconds-maxf(0.,run.phase_clock-service.DWELL)<1.9:break
  service.step(.05);ride._step(.05);mix._process(.05)
 _start()
 end=Time.get_ticks_msec()+6000
 while (not run.open or run.phase.stop.id!=next.id) and Time.get_ticks_msec()<end:await process_frame
 _observe(run)
 _check(run.open and run.phase.stop.id==next.id and ride.exit_button.visible,"physical stop authorizes alighting")
 if not run.open:return false
 await _wait(.34)
 await _tap(ride.exit_button)
 await _wait(.62)
 _check(game.mode=="playing" and run.node==physical and _motor(run.id)==approaching and mix.cabin_blend<.05,"same bus sound crosses back to street")
 _check(_read(mic,"bus braking → door opens → returns to curb")>.012,"arrival and alighting audible")
 _save("bos-bus")
 _check(mix.get_child_count()==11,"only one extra one-shot player, no per-bus players")
 game.sound.muted=true
 await _wait(.26);_start();await _wait(.42)
 _check(_read(mic,"bus mute",false)<.00001,"no more motor, radio, or cue when muted")
 game.sound.muted=false
 return true

func _touch(at:Vector2,pressed:bool)->InputEventScreenTouch:
 var event:=InputEventScreenTouch.new()
 event.index=3;event.position=at;event.pressed=pressed
 return event

func _tap(button:Button)->void:
 var point:=button.get_global_rect().get_center()
 _check(button.is_visible_in_tree() and not button.disabled and root.get_visible_rect().has_point(point),"available touch target: "+button.text)
 print("Tap ",button.text," at ",point)
 root.push_input(_touch(point,true),true)
 await process_frame
 root.push_input(_touch(point,false),true)
 await process_frame

func _walk(screen,point:Vector2,limit:=30.0)->bool:
 # Exercise the live drag-stick movement input and capsule bounds, not a pose teleport.
 var start:=Vector2(80,280)
 root.push_input(_touch(start,true),true)
 var n:=0
 while screen.pose.distance_to(point)>.14 and float(n)*.025<limit :
  var target:=point-Vector2(screen.pose)
  var local:=target.limit_length(minf(target.length()*3.2,1.0)).rotated(screen.yaw)
  var drag:=InputEventScreenDrag.new()
  drag.index=3;drag.position=start+local*54.0
  root.push_input(drag,true)
  screen._advance(.025)
  n+=1
 root.push_input(_touch(start,false),true)
 return screen.pose.distance_to(point)<=.16

func _metro()->bool:
 var stops:Array=game.transit_network.stops.filter(func(a):return a.mode=="metro")
 await _approach(stops[0].position)
 await _tap(game.view.hud.transit_button)
 await process_frame
 var station=game.separated
 if game.mode!="station" or station==null:return false
 station.set_focused(true)
 _check(not mix.active and not mix.bus_cue.playing,"street traffic doesn't leak into the separate subway")
 if not _walk(station,Vector2(-3.55,-1.23)):return false
 game.money=25
 station._advance(0.)
 await _tap(station.action)
 if not station.ticket:return false
 if not _walk(station,Vector2(0,1.2)) or not _walk(station,Vector2(0,4.7)) or not _walk(station,Vector2(0,21.8)):return false
 # Capture station-zone audio separately *in addition* to the normal Master.
 AudioServer.add_bus()
 zone_index=AudioServer.bus_count-1
 AudioServer.set_bus_name(zone_index,"TestMetroZones")
 AudioServer.set_bus_send(zone_index,&"SFX")
 zones.buffer_length=9.
 AudioServer.add_bus_effect(zone_index,zones)
 for source in [station.escalator_audio,station.platform_audio,station.chatter_audio]:source.bus=&"TestMetroZones"
 while station.wait_left>2.6 and not station.train_open:station._advance(.025)
 _start()
 await _wait(3.55)
 _check(station.train_open and station.door_slide>.79,"actual doors open after audible approach")
 _check(_read(zones,"platform bus before boarding",false)>.004,"station zones do sound on platform")
 _check(_read(mic,"metro platform → approach → actual doors")>.015,"audible metro arrival")
 if not station.train_open:return false
 var same:=station.train as Node3D
 var rolling:=station.rolling as AudioStreamPlayer3D
 if not _walk(station,Vector2(0,28.6)):return false
 _check(station.boarding and rolling.get_parent()==same and station.motor.get_parent()==same,"rolling and traction attached to same 3D carriage")
 while station.dwell_left>1.0:station._advance(.025)
 _start()
 await _wait(5.2)
 _check(station.moving and station.boarding and rolling.playing and not rolling.stream_paused,"actual traction carries existing carriage and listener")
 _check(_read(mic,"metro same car closes → departs")>.01,"audible own-car departure")
 while absf(station.train.position.x)<29. and station.moving:station._advance(.05)
 # Let the DSP callback finish its last attenuation frame before measuring.
 await _wait(.23)
 _start();await _wait(.82)
 _check(station.moving and station.train==same and station.platform_audio.stream_paused and station.escalator_audio.stream_paused and station.chatter_audio.stream_paused,"all three station sources inactive in tunnel")
 _check(_read(zones,"platform/escalator/crowd in tunnel",false)<.00001,"metro station-zone PCM exactly silent in tunnel")
 _check(_read(mic,"metro carriage mid-tunnel")>.012,"actual moving carriage still audible")
 game.sound.muted=true
 await _wait(.26);_start();await _wait(.50)
 _check(_read(mic,"metro mute during travel",false)<.00001,"complete tunnel mute")
 game.sound.muted=false
 _check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX"))==false,"effect setting reapplied")
 while station.leg_seconds-station.travel>1.9 and station.moving:station._advance(.05)
 _start();await _wait(3.2)
 _check(station.train==same and station.train_open and station.boarding,"same car on arrival, no seat respawn")
 if station.train_open:_check(_walk(station,Vector2(0,24.7)) and not station.boarding,"physical door exit")
 await _wait(.55)
 _check(_read(zones,"station zone returns",false)>.004,"station ambience returns through open doors")
 _check(_read(mic,"metro brake → same car opens → platform")>.01,"arriving and stepping out audible")
 _save("bos-metro")
 station.set_focused(false)
 await _wait(.25);_start();await _wait(.42)
 _check(_read(mic,"metro unfocused",false)<.00001,"focus loss silences all loops and cues")
 AudioServer.remove_bus(zone_index);zone_index=-1
 return true

func _run()->void:
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume()
 game.sound.muted=false
 game.sound.music_muted=true
 game.immortal=true
 mix=game.sound.street
 mic.buffer_length=12.
 AudioServer.add_bus_effect(0,mic)
 var bus:=await _bus()
 _check(bus,"complete bus trip through game controls")
 if bus:_check(await _metro(),"complete metro trip through game and walking controls")
 AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
 game.queue_free();await process_frame;await process_frame
 print("TRANSIT AUDIO ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
