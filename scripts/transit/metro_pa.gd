extends RefCounted
## One actual loudspeaker mounted on this consist. It consumes snapshots
## from the timetable: no separate clock, destination selection or TTS process.
const ROOT:="res://assets/audio/metro/pa_ru/"
const NEXT_DELAY:=2.8
const DOOR_WARNING:=3.05
const RADIUS:=22.0
const NAMES=preload("res://scripts/transit/metro_names.gd")

var _recordings:Dictionary={} # Compressed streams; lives only as long as this station.
var speaker:AudioStreamPlayer3D
var stamp:=""
var was_open:=false
var was_moving:=false
var warning_sent:=false
var next_sent:=false
var mix_db:=0.
var last_clip:=""
var last_text:=""
var sequence:=0
var last_duration:=0.0
const FRONTIER_TEXT:="Здесь заканчивается территория. Конечная для этого поезда. Чтобы продолжить поездку, пересядьте на следующий состав."

func setup(train:Node3D,stops:Array=[])->void:
 # Only this world's voiced metro stops; no bus, unknown station, decoded PCM
 # or persistent game-wide cache. The mixer still decodes Vorbis on playback.
 if not stops.is_empty():
  _recording("close")
  _recording("frontier_terminal")
  for stop:Dictionary in stops:
   var key:=str(stop.get("pa_key",""))
   if stop.get("mode","")!="metro" or not NAMES.NAMES.has(key):continue
   _recording("arrival_"+key)
   _recording("next_"+key)
 speaker=AudioStreamPlayer3D.new()
 speaker.bus=&"SFX"
 speaker.unit_size=3.5
 speaker.max_distance=RADIUS
 speaker.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
 speaker.attenuation_filter_cutoff_hz=5700.
 speaker.attenuation_filter_db=-8.
 speaker.max_db=-2.
 speaker.volume_db=-2.
 train.add_child(speaker)
 speaker.position=Vector3(0,1.9,-1.7)

func tick(dt:float,train_visible:bool,listener:Vector3,enabled:bool,service:String,open:bool,moving:bool,dwell:float,travel:float,current:Dictionary,next:Dictionary,frontier:=false)->float:
 if not is_instance_valid(speaker):return 0.0
 if service!=stamp:
  speaker.stop()
  stamp=service
  # A new service must drop any stale announcement immediately. Prime with
  # its actual state so a line change itself isn't interpreted as an arrival.
  was_open=open;was_moving=moving
  warning_sent=open and dwell<=DOOR_WARNING
  next_sent=moving and travel>=NEXT_DELAY
 if not enabled:speaker.stop()
 var nearby:=enabled and train_visible and speaker.global_position.distance_squared_to(listener)<RADIUS*RADIUS
 if open and not was_open:
  warning_sent=false
  # The boundary PA replaces the shorter arrival chime. Next-stop and
  # closing messages remain independent, with 10.95 s for the 8.754 s clip.
  if nearby:_play("frontier_terminal" if frontier else "arrival",current)
 if open and dwell<=DOOR_WARNING and not warning_sent:
  warning_sent=true
  if nearby:_play("close",{})
 if moving and not was_moving:next_sent=false
 if moving and travel>=NEXT_DELAY and not next_sent:
  next_sent=true
  if nearby:_play("next",next)
 var target:=13.0 if nearby and speaker.playing else 0.
 mix_db=move_toward(mix_db,target,dt*(125. if target>mix_db else 23.))
 was_open=open;was_moving=moving
 return mix_db

func _recording(clip:String)->AudioStreamOggVorbis:
 if _recordings.has(clip):return _recordings[clip]
 var path:=ROOT+clip+".ogg"
 var recording:AudioStreamOggVorbis
 if ResourceLoader.exists(path,"AudioStreamOggVorbis"):recording=load(path) as AudioStreamOggVorbis
 elif clip=="frontier_terminal" and FileAccess.file_exists(path):recording=AudioStreamOggVorbis.load_from_file(path)
 _recordings[clip]=recording
 return recording

func _play(kind:String,stop:Dictionary)->void:
 var key:=str(stop.get("pa_key",""))
 # Never substitute a different station for malformed or unvoiced data.
 if kind not in ["close","frontier_terminal"] and not NAMES.NAMES.has(key):return
 var clip:=kind if kind in ["close","frontier_terminal"] else kind+"_"+key
 var recording:=_recording(clip)
 if recording==null:return
 if speaker.playing:speaker.stop()
 speaker.stream=recording
 speaker.play()
 last_clip=clip
 last_duration=recording.get_length()
 last_text="Осторожно, двери закрываются. Поезд отправляется." if kind=="close" else ("Следующая станция: " if kind=="next" else "Станция: ")+str(stop.name)
 if kind=="frontier_terminal":last_text=FRONTIER_TEXT
 sequence+=1

func stop()->void:
 if is_instance_valid(speaker):speaker.stop()
 mix_db=0.
