extends Node
## A quiet stereo horizon. Near-field cars, radios, water and people are
## separate location-owned emitters; no extra map scans or NPCs are spawned.
const CIV=preload("res://scripts/strategy/civilian_life.gd")
const PATHS:=["res://assets/audio/street/horizon_day.ogg","res://assets/audio/street/horizon_night.ogg"]
const SLEEP:=.003

var game
var local_mix
var beds:Array[AudioStreamPlayer]=[]
var region_gain:=0.
var daylight:=.8
var traffic_gain:=.65
var home_focus:=true
var guard_sleep_when_quiet:=false

func setup(owner,mix)->void:
 game=owner;local_mix=mix
 for i in PATHS.size():
  var p:=AudioStreamPlayer.new()
  p.bus=&"Ambience"
  p.volume_db=-80.
  add_child(p);beds.append(p)

func _awake()->bool:
 if not home_focus or not is_instance_valid(game) or game.sound.muted:return false
 if not is_instance_valid(game.player) or not is_instance_valid(game.world):return false
 return (game.mode=="playing" and game.world.can_process() and not game.player.dead) or (game.mode=="transit" and not local_mix.transit_run.is_empty())

static func day_amount(hour:float)->float:
 return smoothstep(5.15,8.05,hour)*(1.-smoothstep(18.5,22.,hour))

func _process(dt:float)->void:
 var is_audible:=_awake()
 if is_instance_valid(game) and game.sound.muted:
  _stop()
  if guard_sleep_when_quiet:set_process(false)
  return
 region_gain=move_toward(region_gain,1. if is_audible else 0.,dt*(1.9 if is_audible else 2.5))
 if is_audible and is_instance_valid(game.strategy):
  var world_time:float=game.strategy.state.time
  var hour:=fposmod(world_time+CIV.OPEN,CIV.DAY)*24./CIV.DAY
  daylight=lerpf(daylight,day_amount(hour),1.-exp(-dt*1.65))
 # Atmosphere recedes with no nearby traffic, behind bus doors or a siren.
 var density:=.58
 if is_audible:
  for motor in local_mix.motors:
   if not motor.token.is_empty():density+=.12*clampf(1.-motor.distance/690.,0.,1.)
  density*=lerpf(1.,.53,local_mix.cabin_blend)
  if local_mix.siren.playing or local_mix.emphasis>.0:density*=.68
 traffic_gain=lerpf(traffic_gain,density,1.-exp(-dt*3.0))
 _listen(0,region_gain*traffic_gain*sqrt(daylight))
 _listen(1,region_gain*traffic_gain*sqrt(1.-daylight))
 if guard_sleep_when_quiet and region_gain<=0.:set_process(false)

func _listen(i:int,gain:float)->void:
 var voice:=beds[i]
 if gain<=SLEEP:
  if voice.playing:voice.stop()
  return
 if voice.stream==null:
  var leaf:String=PATHS[i]
  if not ResourceLoader.exists(leaf,"AudioStreamOggVorbis"):return
  var data:=load(leaf).duplicate() as AudioStreamOggVorbis
  data.loop=true
  voice.stream=data
 voice.volume_db=(-19. if i==0 else -22.)+linear_to_db(gain)
 if not voice.playing:voice.play()

func _stop()->void:
 region_gain=0.
 for player in beds:
  player.stop();player.volume_db=-80.

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
  home_focus=false
  _stop()
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:home_focus=true
