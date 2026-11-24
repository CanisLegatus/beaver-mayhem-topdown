extends Node

const VOICES=16
const SFX_ROOT="res://assets/audio/sfx/"
const FALLBACK=["reflect","collision","charge","deploy","electric","shield","radio","engine","orbital","turret","heavy_shot","shot","hit","windup","explosion","coin","victory","step","axe","blueprint","rocket_ignite","rocket_flight","death","wood"]
const MUSIC=["res://assets/audio/music/sirens.ogg","res://assets/audio/music/crystal.ogg","res://assets/audio/music/battle.ogg"]
const CLIPS={
 "step_grass":["grass_a","grass_b","grass_c"],"step_stone":["stone_a","stone_b","stone_c"],"step_wood":["woodstep_a","woodstep_b","woodstep_c"],
 "shot":["shot_a","shot_b"],"log":["shot_b"],
 "axe":["swish_a","swish_b"],"dodge":["swish_b","swish_a"],"phase":["swish_a"],
 "wood":["wood_a","wood_b"],"hit":["wood_b","wood_a"],"collision":["wood_a","latch"],
 "mist":["swish_a"],"blind":["cloth"],"deploy":["latch"],"unload":["latch","door"],"door":["door"],
 "coin":["coin_a","coin_b"],"ui":["click"],"use_item":["cloth"],"page":["page"],"alert":["latch"]}
const PRIORITY={"shot":3,"charge":3,"windup":3,"death":3,"dodge":3,"explosion":2,"hit":2,"mist":2,"blind":3,"rocket_ignite":2,"alert":2,"ui":2}
var muted=false:
 set(value):
  muted=value
  mute_bus("SFX",value)
  mute_bus("Ambience",value)
var music_muted=false
var bank={}
var music_player:AudioStreamPlayer
var tracks:Array[AudioStream]=[]
var voices=[]
var stamp=0
var track_index=-1
var variants={}

func _ready():
 muted=DisplayServer.get_name()=="headless"
 for name in FALLBACK:
  var path="res://assets/"+name+".wav"
  if ResourceLoader.exists(path):bank[name]=[load(path)]
 bank["shot"]=bank.get("heavy_shot",bank.get("shot",[]))
 for name in CLIPS:
  var clips=[]
  for clip in CLIPS[name]:
   var path=SFX_ROOT+clip+".ogg"
   if ResourceLoader.exists(path):clips.append(load(path))
  if not clips.is_empty():bank[name]=clips
 bank["step_grass"]=bank.get("step_grass",bank.get("step",[]))
 for i in range(VOICES):
  var flat=AudioStreamPlayer.new()
  flat.bus="SFX"
  add_child(flat)
  var spatial=AudioStreamPlayer2D.new()
  spatial.bus="SFX"
  spatial.max_distance=900
  spatial.attenuation=1.2
  add_child(spatial)
  voices.append({"flat":flat,"spatial":spatial,"stamp":0,"priority":0})
 music_player=AudioStreamPlayer.new()
 music_player.bus="Music"
 music_player.volume_db=-19
 add_child(music_player)
 mute_bus("Music",music_muted)
 if DisplayServer.get_name()=="headless":return
 for path in MUSIC:
  if ResourceLoader.exists(path):tracks.append(load(path))
 if tracks.is_empty() and ResourceLoader.exists("res://assets/music.wav"):tracks.append(load("res://assets/music.wav"))
 if not tracks.is_empty():
  tracks.shuffle()
  music_player.finished.connect(next_track)
  next_track()

func mute_bus(bus:String,value:bool):
 var index=AudioServer.get_bus_index(bus)
 if index>=0:AudioServer.set_bus_mute(index,value)

func next_track():
 if tracks.is_empty():return
 track_index=(track_index+1)%tracks.size()
 music_player.stream=tracks[track_index]
 music_player.play()
 music_player.stream_paused=music_muted

func play_sfx(name:String,position=Vector2.INF)->bool:
 if muted or not bank.has(name) or bank[name].is_empty():return false
 var priority=int(PRIORITY.get(name,1))
 var candidate={}
 for slot in voices:
  if not slot.flat.playing and not slot.spatial.playing:
   candidate=slot
   break
  if slot.priority<priority and (candidate.is_empty() or slot.priority<candidate.priority or (slot.priority==candidate.priority and slot.stamp<candidate.stamp)):
   candidate=slot
 if candidate.is_empty():return false
 candidate.flat.stop()
 candidate.spatial.stop()
 stamp+=1
 candidate.stamp=stamp
 candidate.priority=priority
 var clips=bank[name]
 var variant=(variants.get(name,-1)+1)%clips.size()
 variants[name]=variant
 var player=candidate.spatial if position.is_finite() else candidate.flat
 if position.is_finite():player.global_position=position
 player.stream=clips[variant]
 player.volume_db=-9 if priority>=2 else -13
 player.pitch_scale=randf_range(.95,1.05)
 player.play()
 return true

func toggle_music():
 music_muted=not music_muted
 music_player.stream_paused=music_muted

func _exit_tree():
 for child in get_children():
  if child is AudioStreamPlayer or child is AudioStreamPlayer2D:
   child.stop()
   child.stream=null
 bank.clear()
 tracks.clear()
 voices.clear()
