extends SceneTree
# Uses the real FreeCell 3D table/yard and guard-night scheduler. A minimal
# scene host replaces only the campaign board, not the table or its inputs.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Rules=preload("res://scripts/jobs/freecell.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Mixer=preload("res://scripts/audio.gd")
class QAWorld extends Node:
 var mode:="jobs"
 var sound:Node
class QABoard extends Node:
 var game:Node
class QAScreen extends Control:
 var page:="shift"
 var board:Node
var mic:=AudioEffectCapture.new()
var table
var host:QAScreen
var g:QAWorld
var final_command:=""
var sample_rms:=0.0
var failures:=0
var checks:=0

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL guard sound: ",what)

func _wait(sec:float)->void:
 await create_timer(sec).timeout

func _tap(button:Button)->void:
 _check(is_instance_valid(button) and button.visible and not button.disabled,"real button available")
 if not is_instance_valid(button) or not button.visible or button.disabled:return
 var pos:=button.get_global_rect().get_center()
 for pressed in [true,false]:
  var t:=InputEventScreenTouch.new()
  t.index=7;t.pressed=pressed;t.position=pos
  root.push_input(t,true)
  await process_frame

func _read(which:String,save:=false)->float:
 var data:=mic.get_buffer(mic.get_frames_available())
 var peak:=0.
 var energy:=0.0
 var pcm:=PackedByteArray()
 if save:pcm.resize(data.size()*4)
 for i in data.size():
  var pt:Vector2=data[i]
  peak=maxf(peak,maxf(absf(pt.x),absf(pt.y)))
  energy+=pt.length_squared()
  if save:
   pcm.encode_s16(i*4,roundi(clampf(pt.x,-1.,1.)*32767.))
   pcm.encode_s16(i*4+2,roundi(clampf(pt.y,-1.,1.)*32767.))
 sample_rms=sqrt(energy/maxi(2,data.size()*2))
 print("GUARD PCM ",which," frames=",data.size()," RMS=",snappedf(linear_to_db(sample_rms),.1),"dB peak=",peak)
 _check(data.size()>0 and peak<.97,"valid master PCM "+which)
 if save and "--audio-proof" in OS.get_cmdline_user_args():
  var wav=AudioStreamWAV.new()
  wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=roundi(AudioServer.get_mix_rate())
  wav.stereo=true;wav.data=pcm;wav.save_to_wav("user://guard-night-live.wav")
  print(ProjectSettings.globalize_path("user://guard-night-live.wav"))
 return peak

func _sample(which:String,sec:float)->float:
 mic.clear_buffer()
 await _wait(sec)
 return _read(which)

func _playing_beds()->int:
 var count:=0
 for bed in table.sound.beds:
  if bed.playing:count+=1
 return count

func _to_time(at:float)->void:
 if at>table.night.seconds:table._process(at-table.night.seconds)

func _arrive()->void:
 _to_time(Night._arrival(table.night)-.12)
 await _wait(.44)
 _check(table.night.stage=="approach" and table.sound.current=="warning","real threat reached the approach phase and warning")
 await _wait(.90)

func _process_night()->void:
 var night:Dictionary=table.night
 var sound=table.sound
 var prior:int=sound.events
 await _tap(table.view_button)
 await _wait(.58)
 _check(night.outside and _playing_beds()>0 and table.camera.transform.origin.distance_to(table.window_transform.origin)<.04,"actual existing 3D camera rises to the lit yard, ambient follows")
 await _arrive()
 _to_time(night.started+Night.phase_seconds(night,"approach")-.07)
 await _wait(.22)
 _check(night.stage=="carry" and not Night.pickup_phase(night).get("has_contact",false) and sound.current!="grab","no bag sound before the thief touches the bag")
 _to_time(night.started+Night.CONTACT_S+.06)
 await _wait(.08)
 _check(night.stage=="carry" and sound.current=="grab","actual scene plays the bag recording exactly at contact")
 await _tap(table.dogs_button)
 # The field bark is ~0.48s, not the longer synthetic placeholder.
 # Sample after the ~58 ms duck attack but before the recorded bark ends.
 await _wait(.16)
 _check(night.stage=="flee" and night.last=="dogs" and sound.current=="dogs"
  and sound.one_shot.playing and sound.one_shot.stream==sound.recordings.get("dogs")
  and sound.duck_db < -6.0 and not sound.dog_voice.playing,
  "real dog control repels the actor, plays the field bark without a second voice and ducks the beds")
 await _wait(1.32)
 _check(not sound.one_shot.playing and sound.duck_db > -.20,"bark ends and the ambient mix recovers")
 _to_time(night.started+3.01)
 await _arrive()
 await _tap(table.noise_button)
 await _wait(.47)
 _check(night.stage=="flee" and night.last=="bang" and sound.events==prior+5,"cooldown path accepts the in-game metal warning only once")
 await _wait(.18)
 _to_time(night.started+3.01)
 await _arrive()
 _to_time(night.started+Night.phase_seconds(night,"approach")-.09)
 await _wait(.42)
 _to_time(night.started+Night.phase_seconds(night,"carry")-.09)
 await _wait(.77)
 _check(night.stage=="escaped" and night.lost==1 and sound.current=="loss","unintercepted NPC escapes and triggers distinct loss")
 await _wait(.44)
 # Compress only the hours between the live excerpts, not any audio.
 # Keep the watch's own records of skipped events consistent through dawn.
 Night.tick(night,Night.DURATION-night.seconds-.10)
 await _wait(1.40)
 print("Night watches ",night.index," losses=",night.lost," cues=",sound.events," callback=",final_command)
 _check(night.finished and sound.events==prior+9 and final_command=="morning","dawn plays once and the normal finish callback waits for it")
 _check(_read("one continuous live Table master, from window to dawn")>.055,"game scene recorded real audible outcomes")

func _ambience_proof()->void:
 # Actual Table and Master, one uninterrupted recording. Only advancing
 # the watch between excerpts is accelerated, not stretching any samples.
 var n:Dictionary=table.night
 var s=table.sound
 await _wait(.65)
 var start_position:float=s.beds[0].get_playback_position()
 print("PROOF evening desk at ",Night.clock(n)," playback ",start_position)
 mic.clear_buffer()
 await _wait(3.35)
 await _tap(table.view_button)
 print("PROOF evening window at ",Night.clock(n)," frame=",mic.get_frames_available())
 await _wait(4.50)
 _to_time(Night._arrival(n)-.10)
 await _wait(1.48)
 _to_time(n.started+Night.phase_seconds(n,"approach")-.04)
 await _wait(.60)
 await _tap(table.dogs_button)
 await _wait(1.50)
 # Night.tick keeps the watch's bookkeeping consistent while skipping the
 # uneventful elapsed game hours (unplayed events during the jump).
 Night.tick(n,Night.DURATION*.53-n.seconds)
 print("PROOF midnight at ",Night.clock(n)," frame=",mic.get_frames_available())
 await _wait(4.05)
 Night.tick(n,Night.DURATION*.92-n.seconds)
 print("PROOF dawn at ",Night.clock(n)," frame=",mic.get_frames_available())
 await _wait(4.15)
 Night.tick(n,Night.DURATION-n.seconds-.08)
 await _wait(1.35)
 _check(_read("continuous booth ambience: desk/window/barks/night/dawn/alarm",true)>.055,"comparative gameplay take has real Master output")

func _run()->void:
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=true
 g=QAWorld.new();root.add_child(g)
 g.sound=Mixer.new();g.add_child(g.sound)
 g.sound.muted=false;g.sound.music_muted=true
 var board:=QABoard.new();board.game=g;g.add_child(board)
 host=QAScreen.new();host.board=board;host.size=Vector2(960,540);g.add_child(host)
 table=Table.new();host.add_child(table)
 var state:=Rules.create(42)
 state.night=Night.create(429) # Busy seed with a second raid before cooldown ends.
 table.setup(state,func(action):final_command=action,true)
 _check(is_instance_valid(table.sound) and is_instance_valid(table.viewport) and is_instance_valid(table.yard),"actual FreeCell table contains the yard and sound module")
 if not is_instance_valid(table.sound):quit(1);return
 var sound=table.sound
 sound.set_focused(true)
 var scene_bus:StringName=sound.bed_bus
 var traffic_bus:StringName=sound.traffic_bus
 _check(sound.beds.size()==3 and is_instance_valid(sound.one_shot) and is_instance_valid(sound.dog_voice) and sound.get_child_count()==7 and table.night.outside==false,"three authored phases plus warning, voice, localized cards and moving-car players")
 _check(is_instance_valid(sound.cards) and sound.cards.bus==&"SFX" and sound.cards.max_polyphony==2
  and is_instance_valid(sound.traffic_voice) and sound.traffic_voice.bus==traffic_bus
  and AudioServer.get_bus_send(AudioServer.get_bus_index(traffic_bus))==scene_bus
  and AudioServer.get_bus_effect(AudioServer.get_bus_index(traffic_bus),0) is AudioEffectPanner,
  "card polyphony is bounded and drive-by panning is routed into the same wall filter")
 _check(AudioServer.get_bus_send(AudioServer.get_bus_index(scene_bus))==&"Ambience","private wall filter is routed through player's Ambience mix")
 _check(Night.DURATION==720.0 and Night.clock(table.night)=="20:00","actual playable 720-second watch starts at 20:00")
 var mixes_ok:=true
 for i in range(721):
  var m:Vector3=sound.phase_mix(float(i))
  mixes_ok=mixes_ok and is_equal_approx(m.length_squared(),1.0) and (m.x==0.0 or m.z==0.0)
 _check(mixes_ok,"phase envelopes: constant power, never all three clips")
 _check(sound.phase_mix(27.0)==Vector3(1.,0.,0.) and sound.phase_mix(360.)==Vector3(0.,1.,0.) and sound.phase_mix(700.)==Vector3(0.,0.,1.),"phase selection tracks watch clock, not the current perspective")
 var lengths_ok:=true
 for bed in sound.beds:
  lengths_ok=lengths_ok and bed.stream is AudioStreamOggVorbis and bed.stream.loop and bed.stream.get_length()>80.0 and bed.stream.get_length()<=104.0
 _check(lengths_ok,"all atmosphere tracks are 80–104s and loop without the old seven-second recurrence")
 mic.buffer_length=24.
 AudioServer.add_bus_effect(0,mic)
 if "--audio-proof" in OS.get_cmdline_user_args():
  await _ambience_proof()
 else:
  await _wait(.52)
  await _sample("cards view: muffled but not silent",1.20)
  var desk_rms:=sample_rms
  var desk_hz:float=sound.wall_filter.cutoff_hz
  _check(desk_rms>.00015 and desk_hz<1100.0 and _playing_beds()==1,"cards view has the distant yard behind a real low-pass")
  var start_pos:float=sound.beds[0].get_playback_position()
  await _tap(table.view_button)
  await _wait(.52)
  var outside_peak:=await _sample("open window: crickets and city",1.25)
  var window_rms:=sample_rms
  _check(outside_peak>.010 and outside_peak<.22 and window_rms>desk_rms*4.0 and sound.wall_filter.cutoff_hz>8000.0
   and sound.beds[0].get_playback_position()>start_pos+1.0,"window opens stereo field without restarting the actual bed")
  table.process_mode=Node.PROCESS_MODE_DISABLED
  var frozen:float=table.night.seconds
  await _wait(.23)
  _check(await _sample("reading manual pauses the table",.34)<.00001 and _playing_beds()==0 and table.night.seconds==frozen,"disabled table mutes all phase beds and freezes watch")
  table.process_mode=Node.PROCESS_MODE_INHERIT
  await _wait(.36)
  _check(_playing_beds()==1 and absf(sound.beds[0].get_playback_position()-sound.resume_at[0])<.60,"resuming manual continues the same point in the soundscape")
  paused=true
  await create_timer(.30,true).timeout
  _check(await _sample("global pause",.34)<.00001,"global pause is silent")
  paused=false
  await _wait(.28)
  sound.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
  await _wait(.25)
  _check(await _sample("focus lost",.34)<.00001,"focus loss silences all channels")
  sound.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
  g.sound.muted=true
  sound.cue("warning")
  await _wait(.21)
  _check(await _sample("settings mute",.34)<.00001 and sound.events==0,"muted event never queues and leaves no stale warning")
  g.sound.muted=false
  await _tap(table.view_button)
  await _wait(.60)
  await _sample("back at cards without restarting ambience",.75)
  _check(sample_rms>0.00015 and sample_rms<window_rms/4.0 and sound.wall_filter.cutoff_hz<1100.0,"return to table leaves muffled outdoor bed")
  mic.clear_buffer()
  await _process_night()
  host.page="summary"
  await _wait(.26)
  _check(await _sample("shift summary/close",.41)<.00001 and not sound.one_shot.playing and _playing_beds()==0,"closed stage has no sound")
 AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
 g.queue_free()
 for _cleanup in 6:
  OS.delay_msec(30)
  await process_frame
 _check(AudioServer.get_bus_index(scene_bus)==-1 and AudioServer.get_bus_index(traffic_bus)==-1,
  "unmount removes wall and road buses instead of affecting other scenes")
 print("GUARD SOUND ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
