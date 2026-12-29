extends Node

const VOICES=16
# Two of the existing voices belong to actual foot contacts. An impact storm
# must neither evict the player's feet nor add more players to the pool.
const FOOT_VOICES:=2
const STEP_DB:={"step_grass":-6.0,"step_stone":-5.0,"step_wood":-5.5,"step_tile":-5.5,"step_soft":-5.0}
const QUIET_PITCH=["step_grass","step_stone","step_wood","step_tile","step_soft","shot","log","dodge"]
const SFX_ROOT="res://assets/audio/sfx/"
const FALLBACK=["reflect","collision","charge","deploy","electric","shield","radio","engine","orbital","turret","heavy_shot","shot","hit","windup","explosion","coin","victory","step","axe","blueprint","rocket_ignite","rocket_flight","death","wood"]
const MENU_MUSIC:="res://assets/audio/music/menu_jp.ogg"
const MENU_DB:=-13.0
const MENU_CREDIT:="/jp/ Themesong 2 · Anonymous · CC BY 3.0"
const SILENT_DB:=-72.0
const CLIPS={
 "step_grass":["grass_a","grass_b","grass_c","grass_d","grass_e","grass_f"],"step_stone":["stone_a","stone_b","stone_c","stone_d","stone_e","stone_f"],"step_wood":["woodstep_a","woodstep_b","woodstep_c","woodstep_d","woodstep_e","woodstep_f"],
 "shot":["shot_a","shot_b","shot_c"],"log":["shot_a","shot_b","shot_c"],
 "axe":["swish_a","swish_b"],"dodge":["dodge_push"],"phase":["swish_a"],
 "wood":["wood_a","wood_b"],"hit":["wood_b","wood_a"],"collision":["wood_a","latch"],
 "mist":["swish_a"],"blind":["cloth"],"deploy":["latch"],"unload":["latch","door"],"door":["door"],
 "coin":["coin_a","coin_b"],"ui":["click"],"use_item":["cloth"],"page":["page"],"alert":["latch"]}
const PRIORITY={"home_impact":4,"shot":3,"charge":3,"windup":3,"death":3,"dodge":3,"explosion":2,"hit":2,"mist":2,"blind":3,"rocket_ignite":2,"alert":2,"ui":2}
const PREFERENCES := "user://audio.cfg"
const RADIO_LEVELS := [0,25,50,75,100]
# Headless tools/tests opt in with an isolated path. Game saves never own
# these switches, and loading an older campaign leaves the global mix alone.
var preferences_path := PREFERENCES if DisplayServer.get_name()!="headless" else ""
var preferences_ready:=false
var muted:bool=false:
 set(value):
  var changed:=value!=muted
  muted=value
  mute_bus("SFX",value)
  mute_bus("Ambience",value)
  if value and is_instance_valid(street):street.stop_street()
  if changed:_save_preferences()
var music_muted:bool=false:
 set(value):
  var changed:=value!=music_muted
  music_muted=value
  mute_bus("Music",value)
  if is_instance_valid(music_player):music_player.stream_paused=value
  if value and is_instance_valid(street):street.stop_radio()
  if changed:_save_preferences()
var radio_level:=100:
 set(value):
  var level:=clampi(roundi(value/25.0)*25,0,100)
  var changed:=level!=radio_level
  radio_level=level
  if level==0 and is_instance_valid(street):street.stop_radio()
  if changed:_save_preferences()

var street
var district_sound
var city_horizon
var guard_city_audio_state:Array=[]

var bank={}
var music_player:AudioStreamPlayer
var game
var menu_gain:=0.0
var voices=[]
var stamp=0
var variants={}
var variant_bags={}
var audio_rng=RandomNumberGenerator.new()

func _ready():
 audio_rng.randomize()
 muted=DisplayServer.get_name()=="headless" and preferences_path.is_empty()
 _load_preferences()
 preferences_ready=true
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
 for name in ["step_wood","step_tile","step_soft","step_stone","step_grass"]:
  var samples:Array[AudioStream]=[]
  for suffix in ["a","b","c","d","e","f"]:
   var path:="res://assets/audio/street/%s_%s.ogg"%[name,suffix]
   if ResourceLoader.exists(path):samples.append(load(path))
  if not samples.is_empty():bank[name]=samples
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
 music_player.volume_db=SILENT_DB
 add_child(music_player)
 mute_bus("Music",music_muted)

func attach_street(owner)->void:
 game=owner
 street=preload("res://scripts/systems/street_mix.gd").new()
 add_child(street)
 street.setup(game)
 district_sound=preload("res://scripts/systems/district_soundscapes.gd").install(game,self)
 var bed:=preload("res://scripts/systems/outdoor_bed.gd").new()
 add_child(bed)
 bed.setup(game,street)
 city_horizon=bed

# These city controllers are siblings of World, not part of the guard sound mix.
# Keep the normal horizon release; never mute a bus shared with local guard SFX.
func guard_city_audio(held:bool)->void:
 if held:
  if not guard_city_audio_state.is_empty():return
  for layer in [street,district_sound,city_horizon]:
   guard_city_audio_state.append(layer.is_processing())
  street.stop_street();district_sound._silence()
  street.set_process(false);district_sound.set_process(false)
  city_horizon.guard_sleep_when_quiet=true
  if city_horizon.region_gain<=0.:city_horizon.set_process(false)
 elif guard_city_audio_state.size()==3:
  city_horizon.guard_sleep_when_quiet=false
  var layers:Array=[street,district_sound,city_horizon]
  for i in layers.size():layers[i].set_process(guard_city_audio_state[i])
  guard_city_audio_state.clear()

func _process(dt:float)->void:
 if not is_instance_valid(game):return
 var mode:String=game.mode
 var front:=mode=="menu" or mode.begins_with("menu_")
 if mode=="graphics" and is_instance_valid(game.view):front=game.view.graphics_return.begins_with("menu")
 if mode=="test_options" and is_instance_valid(game.view):front=game.view.test_return.begins_with("menu")
 update_menu_music(front,dt)

func update_menu_music(front:bool,dt:float)->void:
 # No score follows the player; only the start menu can start this stream.
 # A short release avoids a discontinuity when entering the game.
 if front and music_player.stream==null and not music_muted:
  if not ResourceLoader.exists(MENU_MUSIC,"AudioStreamOggVorbis"):return
  var track:=load(MENU_MUSIC).duplicate() as AudioStreamOggVorbis
  track.loop=true
  music_player.stream=track
 if front and not music_muted and not music_player.playing:
  music_player.volume_db=SILENT_DB
  music_player.stream_paused=false
  music_player.play()
 menu_gain=move_toward(menu_gain,1.0 if front and not music_muted else 0.0,dt*(3.8 if front else 5.2))
 music_player.volume_db=MENU_DB+linear_to_db(maxf(.0001,menu_gain))
 if not front and (music_muted or menu_gain<=.0001):
  music_player.stop()
  music_player.stream_paused=false

func cycle_radio()->void:
 radio_level=posmod(radio_level-25,125)

func _load_preferences()->void:
 if preferences_path.is_empty():return
 var settings:=ConfigFile.new()
 if settings.load(preferences_path)!=OK:return
 var sfx:Variant=settings.get_value("audio","sfx_muted",false)
 var music:Variant=settings.get_value("audio","music_muted",false)
 var radio:Variant=settings.get_value("audio","radio_level",100)
 if sfx is bool:muted=sfx
 if music is bool:music_muted=music
 if radio is int and radio in RADIO_LEVELS:radio_level=radio

func _save_preferences()->void:
 if not preferences_ready or preferences_path.is_empty():return
 var settings:=ConfigFile.new()
 settings.set_value("audio","sfx_muted",muted)
 settings.set_value("audio","music_muted",music_muted)
 settings.set_value("audio","radio_level",radio_level)
 var temp:=preferences_path+".tmp"
 var error:=settings.save(temp)
 if error==OK:
  error=DirAccess.rename_absolute(temp,preferences_path)
  if error!=OK:DirAccess.remove_absolute(temp)
 if error!=OK:push_warning("Could not save global audio preferences (%s)"%error)

func mute_bus(bus:String,value:bool):
 var index=AudioServer.get_bus_index(bus)
 if index>=0:AudioServer.set_bus_mute(index,value)

func indoor_step(material:String)->bool:
 match material:
  "linen","moss":return play_sfx("step_soft")
  "stone","workshop","concrete","brick","terracotta","jade","slate","checker":return play_sfx("step_tile")
 return play_sfx("step_wood")

func play_sfx(name:String,position=Vector2.INF)->bool:
 if muted or not bank.has(name) or bank[name].is_empty():return false
 var priority=int(PRIORITY.get(name,1))
 if priority>=2 and is_instance_valid(street):street.emphasis=.32
 var candidate={}
 var foot:=STEP_DB.has(name)
 for index in range(0 if foot else FOOT_VOICES,FOOT_VOICES if foot else VOICES):
  var slot:Dictionary=voices[index]
  if not slot.flat.playing and not slot.spatial.playing:
   candidate=slot
   break
  if (foot or slot.priority<priority) and (candidate.is_empty() or slot.priority<candidate.priority or (slot.priority==candidate.priority and slot.stamp<candidate.stamp)):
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
 player.volume_db=STEP_DB[name] if foot else -2.8 if name=="home_impact" else -9 if priority>=2 else -13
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

func _exit_tree():
 for child in get_children():
  if child is AudioStreamPlayer or child is AudioStreamPlayer2D:
   child.stop()
   child.stream=null
 bank.clear()
 voices.clear()
