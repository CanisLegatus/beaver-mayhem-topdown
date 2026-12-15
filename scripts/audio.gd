extends Node

const VOICES=16
const QUIET_PITCH=["step_grass","step_stone","step_wood","shot","log","dodge"]
const SFX_ROOT="res://assets/audio/sfx/"
const FALLBACK=["reflect","collision","charge","deploy","electric","shield","radio","engine","orbital","turret","heavy_shot","shot","hit","windup","explosion","coin","victory","step","axe","blueprint","rocket_ignite","rocket_flight","death","wood"]
const MUSIC=["res://assets/audio/music/sirens.ogg","res://assets/audio/music/crystal.ogg","res://assets/audio/music/mysterious.ogg"]
const CLIPS={
 "step_grass":["grass_a","grass_b","grass_c","grass_d","grass_e","grass_f"],"step_stone":["stone_a","stone_b","stone_c","stone_d","stone_e","stone_f"],"step_wood":["woodstep_a","woodstep_b","woodstep_c","woodstep_d","woodstep_e","woodstep_f"],
 "shot":["shot_a","shot_b","shot_c"],"log":["shot_a","shot_b","shot_c"],
 "axe":["swish_a","swish_b"],"dodge":["dodge_push"],"phase":["swish_a"],
 "wood":["wood_a","wood_b"],"hit":["wood_b","wood_a"],"collision":["wood_a","latch"],
 "mist":["swish_a"],"blind":["cloth"],"deploy":["latch"],"unload":["latch","door"],"door":["door"],
 "coin":["coin_a","coin_b"],"ui":["click"],"use_item":["cloth"],"page":["page"],"alert":["latch"]}
const PRIORITY={"home_impact":4,"shot":3,"charge":3,"windup":3,"death":3,"dodge":3,"explosion":2,"hit":2,"mist":2,"blind":3,"rocket_ignite":2,"alert":2,"ui":2}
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
var variant_bags={}
var audio_rng=RandomNumberGenerator.new()

func _ready():
 audio_rng.randomize()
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
 var impact_path:="res://assets/jigota/audio/home_impact.wav"
 if ResourceLoader.exists(impact_path):bank["home_impact"]=[load(impact_path)]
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
 var variant=next_variant(name,clips.size())
 var player=candidate.spatial if position.is_finite() else candidate.flat
 if position.is_finite():player.global_position=position
 player.stream=clips[variant]
 player.volume_db=-2.8 if name=="home_impact" else -9 if priority>=2 else -13
 var spread=.018 if name in QUIET_PITCH else .05
 player.pitch_scale=audio_rng.randf_range(1-spread,1+spread)
 player.play()
 return true

func next_variant(name:String,count:int)->int:
 if count==1:return 0
 var bag:Array=variant_bags.get(name,[])
 if bag.is_empty():
  bag=range(count)
  for i in range(count-1,0,-1):
   var j=audio_rng.randi_range(0,i)
   var previous=bag[i];bag[i]=bag[j];bag[j]=previous
  if bag[-1]==variants.get(name,-1):
   var swap=audio_rng.randi_range(0,count-2)
   var previous=bag[-1];bag[-1]=bag[swap];bag[swap]=previous
  variant_bags[name]=bag
 var selected:int=bag.pop_back()
 variants[name]=selected
 return selected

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
