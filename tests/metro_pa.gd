extends SceneTree
# PNG-free transport sound acceptance: actual Seed 42 metro rotations,
# station HUD, first-person collisions, scheduled doors and each direction.
const Deck=preload("res://scripts/transit/metro_double_track.gd")
const Game=preload("res://scripts/game.gd")
const Names=preload("res://scripts/transit/metro_names.gd")
const NS=preload("res://scripts/transit/metro_pa.gd")
var game
var failures:=0
var checks:=0
var mic:=AudioEffectCapture.new()
var speech:=AudioEffectCapture.new()
var booth:=-1
var samples:=PackedByteArray()
var speech_samples:=PackedByteArray()

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL metro PA: ",what)

func _wait(sec:float)->void:
 await create_timer(sec).timeout

func _tap(button:Button)->void:
 if not is_instance_valid(button) or not button.visible or button.disabled:return
 var pos:=button.get_global_rect().get_center()
 for pressed in [true,false]:
  var t:=InputEventScreenTouch.new()
  t.index=7;t.pressed=pressed;t.position=pos
  root.push_input(t,true)
  await process_frame

func _approach(point:Vector2)->void:
 game.player.position=point
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.level.stream_at(point,true);game.external_action_age=0.0
 await physics_frame;await physics_frame;await process_frame;await process_frame

func _walk(station,point:Vector2)->bool:
 # Run the real virtual stick's collision path with an accelerated simulation
 # clock; live PA excerpts are recorded on normal frames, not this clock.
 var t:=InputEventScreenTouch.new()
 t.index=3;t.position=Vector2(80,270);t.pressed=true
 root.push_input(t,true)
 var n:=0
 while station.pose.distance_to(point)>.14 and n<1700:
  var target:=point-Vector2(station.pose)
  var local:=target.limit_length(minf(target.length()*3.2,1.0)).rotated(station.yaw)
  var drag:=InputEventScreenDrag.new()
  drag.index=3;drag.position=t.position+local*54.
  root.push_input(drag,true);station._advance(.018);n+=1
 t.pressed=false;root.push_input(t,true)
 return station.pose.distance_to(point)<.16

func _clear()->void:
 mic.clear_buffer();speech.clear_buffer()

func _read(which:AudioEffectCapture,label:String,keep:=true)->float:
 var data:=which.get_buffer(which.get_frames_available())
 var peak:=0.
 var energy:=0.0
 var bytes:=PackedByteArray()
 if keep:bytes.resize(data.size()*4)
 for i in data.size():
  var pt:Vector2=data[i];peak=maxf(peak,maxf(absf(pt.x),absf(pt.y)));energy+=pt.length_squared()
  if keep:
   bytes.encode_s16(i*4,roundi(clampf(pt.x,-1.,1.)*32767.))
   bytes.encode_s16(i*4+2,roundi(clampf(pt.y,-1.,1.)*32767.))
 if keep:
  if which==mic:samples.append_array(bytes)
  else:speech_samples.append_array(bytes)
 print("PA CAPTURE ",label," frames=",data.size()," RMS=",snappedf(linear_to_db(sqrt(energy/maxi(2,data.size()*2))),.1),"dB peak=",peak)
 _check(data.size()>0 and peak<.97,"real unclipped PCM: "+label)
 return peak

func _record(label:String,keep:=true)->void:
 _check(_read(speech,label+" PA",keep)>.017,"independently audible PA for "+label)
 _check(_read(mic,label+" full mix",keep)>.025,"audible game mix for "+label)

func _save(name:String,bytes:PackedByteArray)->void:
 if not ("--audio-proof" in OS.get_cmdline_user_args()):return
 var wav=AudioStreamWAV.new()
 wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=roundi(AudioServer.get_mix_rate())
 wav.stereo=true;wav.data=bytes
 wav.save_to_wav("user://"+name+".wav")

func _ride(service:Dictionary,from:Dictionary,reverse:bool)->bool:
 await _approach(from.position)
 await _tap(game.view.hud.transit_button)
 var station=game.separated
 if game.mode!="station" or station==null:return false
 station.set_focused(true)
 var train:Node3D=station.train
 var pa:NS=station.announcer
 var index:int=service.stop_ids.find(from.id)
 var to:Dictionary=game.transit_network.stop(service.stop_ids[index+(-1 if reverse else 1)])
 _check(station.current_stop.id==from.id and station.next_stop.id==to.id and station.line.id==service.id,"published endpoint and actual next stop match direction "+str(reverse))
 _check(pa.speaker.get_parent()==train,"exact train owns the PA speaker")
 pa.speaker.bus=&"TestMetroSpeech"
 if not _walk(station,Vector2(-3.55,-1.23)):return false
 game.money=25;station._advance(0.)
 await _tap(station.action)
 if not station.ticket:return false
 if not _walk(station,Vector2(0,1.2)) or not _walk(station,Vector2(0,4.7)) or not _walk(station,Vector2(0,22.3)):return false
 var side:=int(reverse)
 if reverse:
  if not _walk(station,Vector2(6.68,Deck.LANDING)) or not _walk(station,Vector2(Deck.BRIDGE_X,Deck.LANDING)):return false
  if not _walk(station,Vector2(Deck.BRIDGE_X,Deck.MIRROR-Deck.LANDING)) or not _walk(station,Vector2(6.68,Deck.MIRROR-Deck.LANDING)):return false
  if not _walk(station,Deck.surface(Vector2(0.,24.45),side)):return false
 for art in 2000:
  if station.train_open and station.door_slide>.86:break
  station._advance(.025)
 if not station.train_open or not _walk(station,Deck.surface(Vector2(0.,28.6),side)):return false
 var before:int=pa.sequence
 while station.dwell_left>3.32:station._advance(.04)
 _clear()
 await _wait(4.7)
 _check(pa.sequence==before+1 and pa.last_clip=="close","one closing/departure announcement, no replay as doors close")
 _check(station.moving and station.boarding,"doors close and actual train leaves with player aboard")
 _record("doors "+from.name,not reverse)
 if not station.moving:return false
 while station.travel<2.61:station._advance(.02)
 before=pa.sequence
 _clear()
 await _wait(.85)
 _check(pa.sequence==before+1 and pa.last_clip=="next_"+str(to.pa_key) and str(to.name) in pa.last_text,"correct next station and same voice")
 _check(pa.mix_db>7.5 and station.rolling.playing and not station.rolling.stream_paused,"rolling ducks, does not disappear")
 await _wait(2.62)
 _record("next "+to.name)
 _check(not pa.speaker.playing,"speech ends by itself")
 var until:=0
 while station.moving and station.leg_seconds-station.travel>1.55 and until<2600:
  station._advance(.045);until+=1
 _clear()
 await _wait(4.8)
 _check(pa.last_clip=="arrival_"+str(to.pa_key) and pa.sequence==before+2 and station.current_stop.id==to.id and station.train==train,"announced the actual arriving station exactly once in the same car")
 _record("arrival "+to.name)
 # Start a legitimate upcoming warning and mute *while* the message is voiced.
 while station.train_open and station.dwell_left>2.91:station._advance(.02)
 await _wait(.13)
 _check(pa.speaker.playing,"voice was actually playing when muted")
 game.sound.muted=true
 await _wait(.25);_clear();await _wait(.50)
 _check(not pa.speaker.playing and _read(mic,"mute during PA",false)<.00001,"immediate mute, no queued PA")
 game.sound.muted=false
 await _wait(.14)
 _check(not pa.speaker.playing,"unmute does not restart a stale PA")
 # Unit hook: service token changes before an existing sound finishes.
 pa._play("arrival",to)
 _check(pa.speaker.playing,"test precondition for changing service")
 pa.tick(.04,train.visible,station.camera.global_position,true,"test:new-service",station.train_open,station.moving,station.dwell_left,station.travel,station.current_stop,station.next_stop)
 _check(not pa.speaker.playing,"new line/service drops old speech instead of reading the former stop")
 var voice:WeakRef=weakref(pa.speaker)
 # Walk off the same stationary car and physically back through the turnstile.
 if station.train_open:
  station.dwell_left=12. # Keep the live doors open while testing exit.
  if not _walk(station,Deck.surface(Vector2(0.,24.5),side)):return false
 if reverse:
  if not _walk(station,Vector2(6.65,Deck.MIRROR-Deck.LANDING)) or not _walk(station,Vector2(Deck.BRIDGE_X,Deck.MIRROR-Deck.LANDING)):return false
  if not _walk(station,Vector2(Deck.BRIDGE_X,Deck.LANDING)) or not _walk(station,Vector2(6.65,Deck.LANDING)):return false
  if not _walk(station,Vector2(0.,20.)):return false
 if not _walk(station,Vector2(0,15.2)) or not _walk(station,Vector2(0,2.7)) or not _walk(station,Vector2(0,-6.0)):return false
 await _tap(station.action)
 await process_frame
 _check(game.mode=="playing" and voice.get_ref()==null,"normal gate-to-street exit disposes of the PA speaker")
 return game.mode=="playing"

func _run()->void:
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume()
 game.sound.muted=false;game.sound.music_muted=true;game.immortal=true
 var names:Dictionary={}
 for row in game.transit_network.stops:
  if row.mode=="bus":
   _check(not row.has("pa_key") and str(row.name).begins_with("Автобус ·"),"bus ID/name untouched")
   continue
  names[row.pa_key]=row.name
  _check(row.name==Names.NAMES[row.pa_key] and row.id=="metro:"+row.zone,"name derived from atlas, ID unchanged")
 _check(names.size()==9,"all nine announcements mapped to actual Seed 42 stations")
 for size in [5,7]:
  var center:=floori(size*.5)
  for coords in [[0,center,"delyanka"],[1,center,"zaprud"],[center,center,"plotina"],[size-2,center,"zarech"],[size-1,center,"kosmo"],[center,0,"sosny"],[center,1,"rynok"],[center,size-2,"lug"],[center,size-1,"depo"]]:
   _check(Names.key(coords[0],coords[1],size)==coords[2],"stable geographical label for map size "+str(size))
 for key in names:
  for kind in ["next","arrival"]:
   var clip:=load(NS.ROOT+kind+"_"+key+".ogg") as AudioStreamOggVorbis
   _check(clip!=null and not clip.loop and clip.get_length()>1. and clip.get_length()<4.5,"packaged spoken take for "+key)
 var rows:Array=game.transit_network.lines.filter(func(row):return row.mode=="metro" and str(row.id).begins_with("metro:Г"))
 if rows.size()!=1:quit(1);return
 var service:Dictionary=rows[0]
 mic.buffer_length=8.;speech.buffer_length=8.
 AudioServer.add_bus_effect(0,mic)
 AudioServer.add_bus();booth=AudioServer.bus_count-1
 AudioServer.set_bus_name(booth,&"TestMetroSpeech")
 AudioServer.set_bus_send(booth,&"SFX")
 AudioServer.add_bus_effect(booth,speech)
 var first:Dictionary=game.transit_network.stop(service.stop_ids[0])
 var last:Dictionary=game.transit_network.stop(service.stop_ids[-1])
 var forward:=await _ride(service,first,false)
 _check(forward,"complete west → east")
 if forward:_check(await _ride(service,last,true),"complete east → west")
 _save("metro-pa-full",samples)
 _save("metro-pa-voice",speech_samples)
 AudioServer.remove_bus(booth)
 AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
 game.queue_free();await process_frame;await process_frame
 print("METRO PA ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
