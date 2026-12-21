extends Node
## A small acoustic layer owned by the live FreeCell table. No event is
## synthesized from looking out; the real watch sends warning/grab/etc.
const ROOT := "res://assets/audio/jobs/guard/"
const GuardNight:=preload("res://scripts/jobs/guard_night.gd")
const EFFECTS:={
 "warning":[1,-14.5],"grab":[2,-12.0],"loss":[2,-14.0],
 "dogs":[3,-10.0],"bang":[3,-10.0],"morning":[4,-10.0],
}
const FLOOR_DB:=-78.0
const WALL_DB:=-14.0
const BED_DB:=[-14.5,-21.5,-15.0]
const BED_NAMES:=["evening","night","dawn"]
var table:Control
var one_shot:AudioStreamPlayer
var dog_voice:AudioStreamPlayer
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

func outside(value:bool)->void:
 open_window=value

func set_focused(value:bool)->void:
 focused=value
 if not value:_stop()

func cue(event:String)->void:
 if not is_instance_valid(one_shot) or not EFFECTS.has(event) or not _available():return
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
 one_shot.play()
 if event=="warning":_dog_performance(&"stranger",1.)

func _dog_performance(name:StringName,_strength:float)->void:
 if not is_instance_valid(dog_voice) or not _available():return
 if current=="dogs" and one_shot.playing:return
 var clip:=dog_voice_recordings.get(name) as AudioStreamOggVorbis
 if name==&"stranger":clip=_pick_clip("dog_guard")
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
  if gain>.0001:target=float(BED_DB[i])+linear_to_db(gain)+duck_db+lerpf(WALL_DB,0.,aperture)
  bed.volume_db=move_toward(bed.volume_db,target,dt*(190. if gain>.0001 else 140.))
  if gain<=.0001 and bed.playing and bed.volume_db<=-67.0:_stop_bed(i)
 if one_shot.playing and current in EFFECTS:
  one_shot.volume_db=move_toward(one_shot.volume_db,_cue_db(current),dt*55.)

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
 if is_instance_valid(cards) and cards.playing:cards.stop()
 if is_instance_valid(traffic_voice) and traffic_voice.playing:traffic_voice.stop()
 traffic_was_visible=false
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
