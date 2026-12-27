extends Node
## Exclusively documented recorded sources. Control and game states drive
## offline seam-matched PCM loops, real spatial Foley and smoothed gain/RPM.
const MIX_GAIN_DB:=7.
const SOUND_ROOT="res://assets/audio/jobs/maritime/"
const GUARD_ROOT="res://assets/audio/jobs/guard/"
const SFX_ROOT="res://assets/audio/sfx/"
const STREET_ROOT="res://assets/audio/street/"
var sea:AudioStreamPlayer
var quay:AudioStreamPlayer
var rain:AudioStreamPlayer
var thunder:AudioStreamPlayer
var hull:AudioStreamPlayer3D
var gull:AudioStreamPlayer3D
var engine:AudioStreamPlayer3D
var engines:Array[AudioStreamPlayer3D]=[]
var winch:AudioStreamPlayer3D
var controls:AudioStreamPlayer
var deck_foley:AudioStreamPlayer3D
var steps:AudioStreamPlayer3D
var library:Dictionary={}
var next_gull:=9.
var thunder_at:=-1.
var last_strike:=-1
var was_winching:=false
var previous_rudder:=0.
var previous_damage:=100.
var previous_throttle:=0.
var previous_running:=false
var engine_started:=false
var engine_power:=0.
var engine_load:=0.
var cabin_mix:=0.
var next_contact:=0.
var event_serial:=0
var cue_counts:Dictionary={}
var first_observe:=true
var previous_clock:=0.
var headless:=false

func _stream_path(p:String,looped:bool=false)->AudioStreamOggVorbis:
 if not ResourceLoader.exists(p):return null
 var source:=load(p) as AudioStreamOggVorbis
 if source==null:return null
 var resource:=source.duplicate() as AudioStreamOggVorbis
 resource.loop=looped;return resource

func _stream(id:String,looped:bool)->AudioStreamOggVorbis:
 var p:=SOUND_ROOT+id+".ogg"
 if id.begins_with("watch_"):
  var existing:=GUARD_ROOT+id+".ogg"
  if ResourceLoader.exists(existing):p=existing
 return _stream_path(p,looped)

func _bed(id:String,looped:bool,db:float)->AudioStreamPlayer:
 var a:=AudioStreamPlayer.new();a.stream=_stream(id,looped);a.volume_db=db;add_child(a);return a

func _spatial(id:String,looped:bool,db:float,parent:Node3D,at:Vector3)->AudioStreamPlayer3D:
 var a:=AudioStreamPlayer3D.new();a.stream=_stream(id,looped);a.volume_db=db
 a.unit_size=3.0;a.max_distance=42.;parent.add_child(a);a.position=at;return a

func setup(ship:Node3D)->void:
 headless=DisplayServer.get_name()=="headless"
 sea=_bed("ocean",true,-24.);quay=_bed("harbor",true,-25.)
 rain=_bed("watch_rain",true,-74.);thunder=_bed("watch_thunder",false,-14.+MIX_GAIN_DB)
 hull=_spatial("cabin_hull",true,-28.,ship,Vector3(0.,.70,-1.7))
 gull=_spatial("gull",false,-16.+MIX_GAIN_DB,ship,Vector3(10,4,-7))
 var engine_at:=Vector3(.1,.20,.50)
 for name:String in ["engine_idle","engine_cruise","engine_load"]:
  var layer:=_spatial(name,true,-78.,ship,engine_at);engines.append(layer)
 engine=engines[1]
 winch=_spatial("winch",false,-13.+MIX_GAIN_DB,ship,Vector3(.65,1.4,1.59))
 controls=_bed("",false,-15.)
 deck_foley=_spatial("",false,-9.,ship,Vector3(1.70,1.04,1.70));deck_foley.max_polyphony=3
 steps=_spatial("",false,-12.,ship,Vector3.ZERO);steps.max_polyphony=2
 for id:String in ["throttle_a","throttle_b","throttle_c","pot_splash","pot_splash_b","rope_catch"]:
  library[id]=_stream(id,false)
 for id:String in ["latch","page","cloth","door"]:
  library[id]=_stream_path(SFX_ROOT+id+".ogg")
 for i in 6:
  var label:=String.chr(97+i)
  library["step_"+label]=_stream_path(STREET_ROOT+"step_wood_"+label+".ogg")
 if headless:return
 for b in [sea,quay,rain,hull]:
  if b.stream!=null:b.play()
 # Distinct lengths and starting offsets prevent synchronised cyclic seams.

func _mark(id:String)->void:
 cue_counts[id]=int(cue_counts.get(id,0))+1
 event_serial+=1

func _choose(keys:Array)->AudioStreamOggVorbis:
 if keys.is_empty():return null
 return library.get(keys[posmod(event_serial,keys.size())],null)

func _one(player:Node,clip:AudioStream,db:float,pitch:float=1.)->void:
 if not is_instance_valid(player) or clip==null:return
 if headless:return
 player.volume_db=db+MIX_GAIN_DB;player.pitch_scale=pitch
 player.stream=clip;player.play()

func cue(event:String,at:Vector3=Vector3.ZERO)->void:
 _mark(event)
 match event:
  "throttle":
   _one(controls,_choose(["throttle_a","throttle_b","throttle_c"]),-10.)
  "instrument","button","blocked":
   _one(controls,_choose(["latch"]),-19. if event=="blocked" else -15.)
  "map","chart","close_chart":
   _one(controls,_choose(["page"]),-16.)
  "helm","rudder","rudder_release":
   _one(controls,_choose(["latch"]),-17. if event!="rudder_release" else -23.,1.02 if event=="helm" else .93)
  "pot","line","release":
   deck_foley.position=at
   _one(deck_foley,_choose(["pot_splash","pot_splash_b"]),-9. if event=="pot" else -15.)
  "sort":
   deck_foley.position=at
   _one(deck_foley,_choose(["cloth"]),-12.)
  "moor","contact","haul_done":
   deck_foley.position=at
   _one(deck_foley,_choose(["rope_catch"]),-9. if event=="contact" else -13.)
  "step_bridge","step_deck":
   steps.position=at
   _one(steps,_choose(["step_a","step_b","step_c","step_d","step_e","step_f"]),-15. if event=="step_bridge" else -11.,.94+.10*sin(event_serial*2.35))

func _ease(value:float,goal:float,dt:float,tau:float)->float:
 return lerpf(value,goal,1.-exp(-dt/maxf(.01,tau)))

func observe(v,weather:Vector4,in_bridge:bool,delta:float=.0166667)->void:
 var dt:=clampf(delta,0.,.2)
 var dist:float=v.p.distance_to(v.berth)
 var blend:=smoothstep(10.,168.,dist)
 cabin_mix=_ease(cabin_mix,1. if in_bridge else 0.,dt,.32)
 var motion:=clampf(absf(v.speed)/7.0,0.,1.)
 var pose:Vector3=v.pose()
 var rolling:=clampf(absf(pose.z)*2.5+absf(pose.y)*2.,0.,1.)
 sea.volume_db=_ease(sea.volume_db,lerpf(-24.,-13.,blend)+5.*v.sea_state+3.*motion-7.*cabin_mix+MIX_GAIN_DB,dt,.55)
 quay.volume_db=_ease(quay.volume_db,lerpf(-23.,-66.,blend)-6.*cabin_mix+MIX_GAIN_DB,dt,.70)
 rain.volume_db=_ease(rain.volume_db,lerpf(-74.,-18.,weather.x)-9.*cabin_mix+MIX_GAIN_DB,dt,.42)
 hull.volume_db=_ease(hull.volume_db,-29.+10.*cabin_mix+6.*v.sea_state+5.*rolling+2.*motion+MIX_GAIN_DB,dt,.38)
 var running:bool=not v.docked and v.fuel>0. and v.hull>0.
 var throttle:=absf(float(v.throttle))
 var target_load:=clampf(.78*throttle+.22*motion,0.,1.) if running else 0.
 engine_load=_ease(engine_load,target_load,dt,.46 if target_load>engine_load else 1.05)
 engine_power=_ease(engine_power,1. if running else 0.,dt,.48 if running else .85)
 if running and not engine_started:
  engine_started=true;_mark("engine_start")
  if not headless:
   for i in engines.size():
    var player:=engines[i]
    if player.stream!=null:
     player.volume_db=-78.;player.play(fmod(float(i)*7.31+float(v.elapsed)*.37,maxf(1.,player.stream.get_length()-.1)))
 # All three are recordings taken from the same real engine, at different
 # stages of the voyage. Independently seam-matched loops, equal-power
 # weights, smooth master envelope: no fixed-speed artificial buzz.
 var middle:=smoothstep(.10,.60,engine_load)
 var high:=smoothstep(.55,1.0,engine_load)
 var layers:=[sqrt(maxf(0.,1.-middle)),sqrt(maxf(0.,middle*(1.-high))),sqrt(maxf(0.,high))]
 for i in engines.size():
  var player:=engines[i]
  var volume:=maxf(.00012,engine_power*float(layers[i]))
  var goal:=linear_to_db(volume)-17.+6.*engine_load+1.5*cabin_mix+MIX_GAIN_DB
  player.volume_db=_ease(player.volume_db,goal,dt,.23)
  var rpm_base:=[.91,.96,.96][i] as float
  var pitch:=rpm_base+engine_load*([.11,.15,.22][i] as float)
  player.pitch_scale=_ease(player.pitch_scale,pitch,dt,.42)
 if not running and engine_started and engine_power<.003:
  engine_started=false;_mark("engine_stop")
  if not headless:
   for player in engines:player.stop()
 if first_observe:
  previous_damage=float(v.hull);previous_rudder=float(v.rudder);previous_throttle=throttle;first_observe=false
 if absf(float(v.rudder)-previous_rudder)>.45:
  cue("rudder" if absf(v.rudder)>.1 else "rudder_release")
 previous_rudder=float(v.rudder);previous_throttle=throttle
 if float(v.hull)<previous_damage-2. and v.elapsed>=next_contact:
  next_contact=v.elapsed+.8;cue("contact",Vector3(1.90,.20,-1.9))
 previous_damage=float(v.hull)
 var hauling:bool=v.work_id>=0
 if hauling and not was_winching:
  _mark("winch_start")
  if not headless and winch.stream!=null:winch.play()
 if not hauling and was_winching:
  _mark("winch_stop")
  if not headless and winch.playing:winch.stop()
  if not v.pending.is_empty():cue("haul_done",Vector3(1.79,1.04,1.35))
 was_winching=hauling
 if v.elapsed>=next_gull and gull.stream!=null:
  next_gull=v.elapsed+13.+11.*sin(v.elapsed*.17)
  if dist<400. and weather.x<.61:
   _mark("gull");gull.position.x=14.*sin(v.elapsed*.53)
   if not headless:gull.play()
 var strike:=roundi(weather.w)
 if strike>=0 and strike!=last_strike and weather.z>0.:
  last_strike=strike
  var strike_distance:=lerpf(240.,1250.,.5+.5*sin(float(strike)*9.71))
  thunder_at=v.elapsed+strike_distance/343.;_mark("lightning_wait")
 if strike<0:last_strike=-1
 if thunder_at>=0. and v.elapsed>=thunder_at:
  thunder_at=-1.;_mark("thunder")
  if not headless and thunder.stream!=null:thunder.play()

func stop_all()->void:
 for a in [sea,quay,rain,thunder,gull,hull,winch,controls,deck_foley,steps]+engines:
  if is_instance_valid(a):a.stop()
