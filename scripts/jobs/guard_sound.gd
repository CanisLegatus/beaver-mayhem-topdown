extends Node
## A small acoustic layer owned by the live FreeCell table. No event is
## synthesized from looking out; the real watch sends warning/grab/etc.
const ROOT := "res://assets/audio/jobs/guard/"
const CHASE_CRIES=[preload("res://assets/jobs/guard/chase_cry_a.res"),preload("res://assets/jobs/guard/chase_cry_b.res"),preload("res://assets/jobs/guard/chase_cry_c.res")]
const Weather=preload("res://scripts/jobs/guard_weather.gd")
const GuardNight:=preload("res://scripts/jobs/guard_night.gd")
const EFFECTS:={
 "warning":[1,-14.5],"grab":[2,-12.0],
 "dogs":[3,-10.0],"bang":[3,-10.0],"morning":[4,-10.0],
}
const FLOOR_DB:=-78.0
const WALL_DB:=-14.0
const BED_DB:=[-14.5,-21.5,-15.0]
const BED_NAMES:=["evening","night","dawn"]
var table:Control
var one_shot:AudioStreamPlayer
var yawn_voice:AudioStreamPlayer
var power_voice:AudioStreamPlayer
var last_power:=true
var power_events:=0
const POWER_ON=preload("res://assets/audio/jobs/guard/power_on.ogg")
const POWER_OFF=preload("res://assets/audio/jobs/guard/power_off.ogg")
var dog_voice:AudioStreamPlayer
var chase_voice:AudioStreamPlayer
var chase_at:=-1.0
var chase_index:=-1
var dog_voice_recordings:Dictionary={}
# A private acoustic RNG must not alter the deterministic watch/deal RNG.
var timbre:=RandomNumberGenerator.new()
var last_variant:Dictionary={}
var mixed_clips:Dictionary={}
var cards:AudioStreamPlayer
var traffic_voice:AudioStreamPlayer
var traffic_pan:AudioEffectPanner
var traffic_bus:StringName
var traffic_was_visible:=false
var rain_voice:AudioStreamPlayer
var thunder_voice:AudioStreamPlayer
var thunder_played:=-1
var foot_repeat_at:=-1.0
var foot_repeat_index:=-1
var beds:Array[AudioStreamPlayer]=[]
var resume_at:PackedFloat32Array=[-1.0,-1.0,-1.0]
var recordings:Dictionary={}
var wall_filter:AudioEffectLowPassFilter
var bed_bus:StringName
var open_window:=false
var aperture:=0.0
var duck_db:=0.0
var focused:=true
var current:=""
var priority:=0
var events:=0

func setup(owner:Control)->void:
 table=owner
 timbre.randomize()
 # Table may be disabled while the rulebook is open. This watcher still
 # runs so it can mute/stop voice playback immediately instead of leaking.
 process_mode=Node.PROCESS_MODE_ALWAYS
 one_shot=AudioStreamPlayer.new()
 one_shot.bus=&"SFX";one_shot.volume_db=FLOOR_DB
 add_child(one_shot)
 one_shot.finished.connect(_clear_cue)
 yawn_voice=AudioStreamPlayer.new();yawn_voice.bus=&"SFX";yawn_voice.volume_db=-11.0
 yawn_voice.stream=preload("res://assets/jobs/guard/guard_yawn.res")
 add_child(yawn_voice)
 power_voice=AudioStreamPlayer.new();power_voice.bus=&"SFX";power_voice.volume_db=-6.5
 add_child(power_voice)
 # Saved state sets the baseline, so a first render/resume is never a fake outage.
 last_power=bool(table.attention.state.power)
 table.guard_power_changed.connect(_power_changed)
 chase_voice=AudioStreamPlayer.new();chase_voice.bus=&"SFX";add_child(chase_voice)
 if is_instance_valid(table.get("zhuchka_link")):
  dog_voice=AudioStreamPlayer.new();dog_voice.bus=&"SFX";add_child(dog_voice)
  dog_voice_recordings[&"card_sigh"]=load(ROOT+"zhuchka_sigh.ogg")
  table.zhuchka_link.performance_cue.connect(_dog_performance)
 var index:=AudioServer.get_bus_count()
 AudioServer.add_bus()
 bed_bus=StringName("GuardYard_%d"%get_instance_id())
 AudioServer.set_bus_name(index,bed_bus)
 AudioServer.set_bus_send(index,&"Ambience")
 wall_filter=AudioEffectLowPassFilter.new()
 wall_filter.resonance=.55;wall_filter.cutoff_hz=1030.
 AudioServer.add_bus_effect(index,wall_filter)
 if is_instance_valid(table.get("weather")):
  rain_voice=_weather_voice("watch_rain",true)
  thunder_voice=_weather_voice("watch_thunder",false)
 for key in BED_NAMES:
  var bed:=AudioStreamPlayer.new()
  bed.bus=bed_bus;bed.volume_db=FLOOR_DB
  var source:=load(ROOT+str(key)+".ogg") as AudioStreamOggVorbis
  if source!=null:
   var loop:=source.duplicate() as AudioStreamOggVorbis
   loop.loop=true;bed.stream=loop
  add_child(bed)
  beds.append(bed)
 cards=AudioStreamPlayer.new()
 cards.bus=&"SFX";cards.max_polyphony=2;add_child(cards)
 var road_index:=AudioServer.get_bus_count()
 AudioServer.add_bus()
 traffic_bus=StringName("GuardTraffic_%d"%get_instance_id())
 AudioServer.set_bus_name(road_index,traffic_bus)
 AudioServer.set_bus_send(road_index,bed_bus)
 traffic_pan=AudioEffectPanner.new()
 AudioServer.add_bus_effect(road_index,traffic_pan)
 traffic_voice=AudioStreamPlayer.new()
 traffic_voice.bus=traffic_bus;add_child(traffic_voice)
 for bank:String in ["card_slap","dog_guard","dog_content","dog_bark","road_car"]:
  var entries:Array=[]
  for i in range(3 if bank=="card_slap" else 2):
   var clip:=load(ROOT+bank+"_"+str(i+1)+".ogg") as AudioStreamOggVorbis
   if clip!=null:
    entries.append(clip)
  mixed_clips[bank]=entries
 for key in EFFECTS:
  recordings[key]=load(ROOT+str(key)+".ogg") as AudioStreamOggVorbis

func _weather_voice(source:String,is_loop:bool)->AudioStreamPlayer:
 var voice:=AudioStreamPlayer.new();voice.bus=bed_bus;voice.volume_db=FLOOR_DB
 var recording:=load(ROOT+source+".ogg") as AudioStreamOggVorbis
 if recording and is_loop:
  recording=recording.duplicate() as AudioStreamOggVorbis
  recording.loop=true
 voice.stream=recording;add_child(voice)
 return voice

func outside(value:bool)->void:
 open_window=value

func set_focused(value:bool)->void:
 focused=value
 if not value:_stop()

func yawn()->void:
 if _available() and is_instance_valid(yawn_voice) and not yawn_voice.playing:yawn_voice.play()

func _power_changed(enabled:bool)->void:
 if enabled==last_power:return
 last_power=enabled
 if not _available() or not is_instance_valid(power_voice) or bool(table.night.get("finished",false)):return
 power_voice.stop()
 power_voice.stream=POWER_ON if enabled else POWER_OFF
 power_voice.play()
 power_events+=1

func cue(event:String)->void:
 if not is_instance_valid(one_shot) or not EFFECTS.has(event) or not _available():return
 var weather:Variant=table.get("weather")
 var watch:Dictionary=table.get("night")
 # Only the successful dog-intercept action queues a separate actor voice.
 if event=="dogs" and watch.get("stage")=="flee" and watch.get("last") in ["dogs","dogs_miss"]:
  chase_index=int(watch.get("index",-1));chase_at=float(watch.seconds)+.24
 var visitor:="steady"
 if event in ["warning","grab"]:
  visitor=GuardNight.visitor_style(watch)
  if (event=="warning" and visitor!="rush") or (event=="grab" and visitor!="steady"):return
  if event=="warning" and is_instance_valid(weather) and not Weather.step_heard(watch,weather.rain,weather.rumble,open_window):return
 var rank:int=EFFECTS[event][0]
 if one_shot.playing and (rank<priority or current==event):return
 var clip:=recordings.get(event) as AudioStreamOggVorbis
 if clip==null:return
 if event=="morning":open_window=false
 # A chase bark owns Zhuchka’s voice; don’t layer an indoor growl over it.
 if event=="dogs" and is_instance_valid(dog_voice) and dog_voice.playing:dog_voice.stop()
 priority=rank
 current=event;events+=1
 one_shot.stream=clip
 one_shot.volume_db=_cue_db(event)
 one_shot.pitch_scale=1.09 if event=="warning" and visitor=="rush" else 1.
 one_shot.play()
 if event=="warning":
  if visitor=="rush" and int(watch.get("index",-1))!=foot_repeat_index:
   foot_repeat_index=int(watch.get("index",-1));foot_repeat_at=float(watch.seconds)+1.55
  _dog_performance(&"stranger",1.)

func _update_chase_voice(watch:Dictionary)->void:
 if chase_at<0. or float(watch.get("seconds",0.))<chase_at:return
 chase_at=-1.
 if not is_instance_valid(chase_voice) or watch.get("stage")!="flee" or watch.get("last") not in ["dogs","dogs_miss"] or int(watch.get("index",-1))!=chase_index:return
 chase_voice.stream=CHASE_CRIES[_next_variant("chase_cry",CHASE_CRIES.size())]
 chase_voice.pitch_scale=1.
 chase_voice.volume_db=lerpf(-14.,-6.,aperture)
 chase_voice.play()

func _dog_performance(name:StringName,_strength:float)->void:
 if not is_instance_valid(dog_voice) or not _available():return
 if current=="dogs" and one_shot.playing:return
 var clip:=dog_voice_recordings.get(name) as AudioStreamOggVorbis
 if name==&"stranger":
  var weather:Variant=table.get("weather")
  if is_instance_valid(weather) and not Weather.step_heard(table.get("night"),weather.rain*.65,weather.rumble*.72,false):return
  clip=_pick_clip("dog_guard")
 elif name==&"card_bark":clip=_pick_clip("dog_bark")
 elif name==&"pet" or (name==&"wag" and is_instance_valid(table.get("durak_panel")) and table.durak_panel.visible):
  clip=_pick_clip("dog_content")
 if not clip or (dog_voice.playing and name not in [&"stranger",&"card_bark"]):return
 dog_voice.pitch_scale=1.0
 dog_voice.stream=clip
 dog_voice.volume_db=-17.0 if name==&"card_bark" else -5.0 if name==&"card_sigh" else -12.0
 # The actual lookout warning always has audible priority.
 if one_shot.playing:dog_voice.volume_db-=7.0
 dog_voice.play()

func _next_variant(key:String,count:int)->int:
 if count<=1:return 0
 var previous:=int(last_variant.get(key,-1))
 var pick:=timbre.randi_range(0,count-1 if previous<0 else count-2)
 if previous>=0 and pick>=previous:pick+=1
 last_variant[key]=pick
 return pick

func _pick_clip(bank:String)->AudioStreamOggVorbis:
 var choices:Array=mixed_clips.get(bank,[])
 if choices.is_empty():return null
 return choices[_next_variant(bank,choices.size())] as AudioStreamOggVorbis

func card_contact()->void:
 if not is_instance_valid(cards) or not _available():return
 var clip:=_pick_clip("card_slap")
 if not clip:return
 cards.stream=clip
 cards.pitch_scale=timbre.randf_range(.96,1.05)
 cards.volume_db=-8.5 if not one_shot.playing else -15.
 cards.play()

func _update_traffic(dt:float)->void:
 var yard:Variant=table.get("yard")
 var car:Node3D=yard.get("traffic") as Node3D if is_instance_valid(yard) else null
 if not is_instance_valid(car) or not car.visible:
  traffic_was_visible=false
  if traffic_voice.playing:traffic_voice.stop()
  return
 var x:=car.position.x
 if not traffic_was_visible:
  var stream:=_pick_clip("road_car")
  traffic_voice.stream=stream
  traffic_voice.volume_db=-58.
  if stream:
   var progress:=clampf((x*cos(car.rotation.y)+19.)/38.,0.,1.)
   if progress<.99:traffic_voice.play(progress*stream.get_length())
  traffic_was_visible=true
 # Keep panning relative to the viewer when turning from window to Zhuchka.
 var cam:Camera3D=table.get("camera") as Camera3D
 var right:=cam.global_transform.basis.x if is_instance_valid(cam) else Vector3.RIGHT
 var offset:=car.global_position-(cam.global_position if is_instance_valid(cam) else Vector3.ZERO)
 var lateral:=clampf(offset.normalized().dot(right),-.86,.86)
 traffic_pan.pan=lerpf(traffic_pan.pan,lateral,clampf(dt*12.,0.,1.))
 var distance_factor:=absf(x)/19.
 var gate:=maxf(.001,1.-smoothstep(.76,1.,distance_factor))
 # The field recording already contains Doppler and the proximity curve.
 # Do not loop, flatten or double-modulate a recording of a complete pass.
 traffic_voice.volume_db=-5.0+linear_to_db(gate)+lerpf(-12.,0.,aperture)+duck_db

func _cue_db(event:String)->float:
 var atten:=0. if event=="morning" else lerpf(-7.,0.,aperture)
 if event in ["warning","grab"]:
  var weather:Variant=table.get("weather")
  if is_instance_valid(weather):
   atten-=Weather.step_mask_db(weather.rain,weather.rumble)
  var watch:Dictionary=table.get("night")
  if event=="warning":atten+=GuardNight.step_gain_db(watch)
  elif event=="grab":atten-=12.0
 return float(EFFECTS[event][1])+atten

func _available()->bool:
 if not focused or not is_instance_valid(table) or not table.is_inside_tree() or not table.is_visible_in_tree():return false
 if not table.can_process() or get_tree().paused or bool(table.get("receipt_sent")):return false
 var page:=table.get_parent()
 if not is_instance_valid(page) or page.get("page")!="shift":return false
 var board:Variant=page.get("board")
 if not is_instance_valid(board):return false
 var game:Variant=board.get("game")
 if not is_instance_valid(game) or game.get("mode")!="jobs":return false
 var sound:Variant=game.get("sound")
 return is_instance_valid(sound) and not bool(sound.get("muted"))

static func phase_mix(shift_seconds:float)->Vector3:
 # Evening->night->dawn under the same active clock as gameplay. Only
 # adjacent phases may overlap. No clocks advance when the table is paused.
 var f:=clampf(shift_seconds/GuardNight.DURATION,0.,1.)
 var darkness:=smoothstep(.105,.32,f)
 var sunup:=smoothstep(.62,.85,f)
 return Vector3(sqrt(1.-darkness),sqrt(darkness*(1.-sunup)),sqrt(sunup))

func _process(dt:float)->void:
 if not is_instance_valid(one_shot):return
 var night:Dictionary=table.get("night") if is_instance_valid(table) else {}
 if not _available() or night.is_empty():_stop();return
 var window_target:=1.0 if open_window else 0.0
 aperture=move_toward(aperture,window_target,dt/0.47)
 wall_filter.cutoff_hz=exp(lerpf(log(1030.),log(8900.),aperture))
 var event_duck:=(-11.0 if current=="morning" else -7.5) if one_shot.playing else 0.0
 duck_db=move_toward(duck_db,event_duck,dt*(130. if event_duck<duck_db else 15.))
 _update_traffic(dt)
 _weather_audio(night,dt)
 _update_chase_voice(night)
 if chase_voice.playing:chase_voice.volume_db=move_toward(chase_voice.volume_db,lerpf(-14.,-6.,aperture),dt*50.)
 if foot_repeat_at>=0. and float(night.seconds)>=foot_repeat_at:
  foot_repeat_at=-1.
  if night.get("stage")=="approach" and int(night.get("index",-1))==foot_repeat_index:cue("warning")
 var mix:=phase_mix(float(night.get("seconds",0.)))
 # Preserve audible morning outdoors until the actual alarm/summary.
 for i in beds.size():
  var bed:=beds[i]
  var gain:float=mix[i]
  if gain>.0001 and not bed.playing and bed.stream!=null:
   # Different soundscapes don't restart on looking up, or on pausing to
   # read. Save/relaunch also has a deterministic offset (per watch).
   var offset:=resume_at[i] if resume_at[i]>=0. else fposmod(float(night.get("seconds",0.))+float(posmod(hash([night.get("seed",0),i]),709))/29.0,maxf(1.0,bed.stream.get_length()))
   bed.play(offset)
  var target:=FLOOR_DB
  var weather:Variant=table.get("weather")
  var rain:float=weather.rain if is_instance_valid(weather) else 0.
  if gain>.0001:target=float(BED_DB[i])+linear_to_db(gain)+duck_db+lerpf(WALL_DB,0.,aperture)-rain*7.
  bed.volume_db=move_toward(bed.volume_db,target,dt*(190. if gain>.0001 else 140.))
  if gain<=.0001 and bed.playing and bed.volume_db<=-67.0:_stop_bed(i)
 if one_shot.playing and current in EFFECTS:
  one_shot.volume_db=move_toward(one_shot.volume_db,_cue_db(current),dt*55.)

func _weather_audio(n:Dictionary,dt:float)->void:
 if not is_instance_valid(rain_voice):return
 var weather:Variant=table.get("weather")
 var rain:float=weather.rain
 var active:=rain>.01 and not bool(n.get("finished",false))
 if active and not rain_voice.playing and rain_voice.stream:
  rain_voice.play(fposmod(float(n.seconds)+posmod(int(n.seed),29)*.3,rain_voice.stream.get_length()))
 var target:=-8.0+linear_to_db(maxf(.01,rain))+lerpf(-9.,0.,aperture) if active else FLOOR_DB
 rain_voice.volume_db=move_toward(rain_voice.volume_db,target,dt*38.)
 if not active and rain_voice.playing and rain_voice.volume_db< -62.:rain_voice.stop()
 if weather.strike<0 or weather.rumble<=.0 or weather.strike==thunder_played or not thunder_voice.stream:return
 thunder_played=weather.strike
 var offset:=maxf(0.,float(n.seconds)-float(weather.plan.strikes[weather.strike])-preload("res://scripts/jobs/guard_weather.gd").THUNDER_TRAVEL)
 if offset<thunder_voice.stream.get_length():
  thunder_voice.volume_db=lerpf(-10.5,-4.5,aperture)
  thunder_voice.play(offset)

func _clear_cue()->void:
 current="";priority=0

func _stop_bed(i:int)->void:
 var bed:=beds[i]
 if not is_instance_valid(bed):return
 if bed.playing:
  resume_at[i]=bed.get_playback_position()
  bed.stop()
 bed.volume_db=FLOOR_DB

func _stop()->void:
 chase_at=-1.
 if is_instance_valid(power_voice) and power_voice.playing:power_voice.stop()
 if is_instance_valid(yawn_voice) and yawn_voice.playing:yawn_voice.stop()
 if is_instance_valid(chase_voice) and chase_voice.playing:chase_voice.stop()
 if is_instance_valid(cards) and cards.playing:cards.stop()
 if is_instance_valid(traffic_voice) and traffic_voice.playing:traffic_voice.stop()
 traffic_was_visible=false
 if is_instance_valid(rain_voice) and rain_voice.playing:rain_voice.stop()
 if is_instance_valid(thunder_voice) and thunder_voice.playing:thunder_voice.stop()
 for i in beds.size():_stop_bed(i)
 if is_instance_valid(one_shot) and one_shot.playing:one_shot.stop()
 if is_instance_valid(dog_voice) and dog_voice.playing:dog_voice.stop()
 _clear_cue()

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:set_focused(false)
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:set_focused(true)

func _exit_tree()->void:
 _stop()
 var road_index:=AudioServer.get_bus_index(traffic_bus)
 if road_index>0:AudioServer.remove_bus(road_index)
 var index:=AudioServer.get_bus_index(bed_bus)
 if index>0:AudioServer.remove_bus(index)
