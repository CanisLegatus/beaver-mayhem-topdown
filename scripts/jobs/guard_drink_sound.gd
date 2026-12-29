extends Node
## Recorded Foley follows the kettle/cup animation. The watch
## makes all focus, mute and interruption decisions; no second soundscape bus.
const BOIL:=preload("res://assets/audio/jobs/guard/kettle_boiling.ogg")
const POUR:=preload("res://assets/audio/jobs/guard/kettle_pour.ogg")
const SIP:=preload("res://assets/audio/jobs/guard/cup_sip.ogg")
const SIP_TAKES:=[SIP,
 preload("res://assets/audio/jobs/guard/cup_sip_2.ogg"),
 preload("res://assets/audio/jobs/guard/cup_sip_3.ogg")]
const SIP_LEVEL:=-5.
const ALT:={
 &"boil":preload("res://assets/audio/jobs/guard/kettle_boiling_2.ogg"),
 &"pour":preload("res://assets/audio/jobs/guard/kettle_pour_2.ogg"),
}
const DEAD_GAIN:=.001
const POUR_START:=.29
const POUR_END:=1.05
const SIP_CONTACT:=.62
const SIP_RELEASE:=3.02
const SIP_TOTAL:=3.68
signal started(cue:StringName)
var boil:AudioStreamPlayer
var action:AudioStreamPlayer
var gain:=0.0
var voice_rng:=RandomNumberGenerator.new()
var last_voice:Dictionary={}
var last_take:Dictionary={}
var boil_loops:Array[AudioStreamOggVorbis]=[]
var pour_loops:Array[AudioStreamOggVorbis]=[]
var cue:=&""
var enabled:Callable
var outside:Callable
var warning:Callable

func setup(accept_sound:Callable,near_window:Callable,priority_cue:Callable)->void:
 voice_rng.randomize()
 enabled=accept_sound;outside=near_window;warning=priority_cue
 # Still stop local sound when the rules manual suspends table processing.
 process_mode=Node.PROCESS_MODE_ALWAYS
 boil=_player()
 for take:AudioStreamOggVorbis in [BOIL,ALT[&"boil"]]:
  var source:=take.duplicate() as AudioStreamOggVorbis
  source.loop=true
  boil_loops.append(source)
 boil.stream=boil_loops[0]
 for take:AudioStreamOggVorbis in [POUR,ALT[&"pour"]]:
  var source:=take.duplicate() as AudioStreamOggVorbis
  source.loop=true
  pour_loops.append(source)
 action=_player()
 action.finished.connect(func():cue=&"")

func _player()->AudioStreamPlayer:
 var player:=AudioStreamPlayer.new()
 player.bus=&"SFX"
 add_child(player)
 return player

func _audible()->bool:return enabled.is_valid() and bool(enabled.call())

func silence()->void:
 if not is_instance_valid(boil):return
 if boil.playing:boil.stop()
 if action.playing:action.stop()
 gain=0.0;cue=&""

func _process(_dt:float)->void:
 if not _audible():silence()

func _attenuation()->float:
 var wall:float=-10. if outside.is_valid() and bool(outside.call()) else 0.
 var priority:float=-12. if warning.is_valid() and bool(warning.call()) else 0.
 return wall+priority

func advance(dt:float,heat:float,powered:bool,phase:String,from:float,to:float)->void:
 if not _audible():silence();return
 var atten:=_attenuation()
 var target:=smoothstep(.10,.99,heat) if powered else 0.
 gain=move_toward(gain,target,dt*(3.25 if powered else 5.))
 if gain>DEAD_GAIN:
  boil.volume_db=-11. + linear_to_db(gain)+atten
  if not boil.playing:
   boil.stream=boil_loops[_alternate(&"boil")]
   boil.pitch_scale=_variation(&"boil")
   boil.play(voice_rng.randf_range(0.,boil.stream.get_length()*.9));started.emit(&"boil")
 elif boil.playing:boil.stop()

 if cue==&"drip":
  action.stop();cue=&""
 if phase=="pour" and from<POUR_START and to>=POUR_START and to<POUR_END:
  _start(&"pour",POUR,-10.,to-POUR_START,atten)
 elif phase=="sip" and from<SIP_CONTACT and to>=SIP_CONTACT and to<SIP_RELEASE:
  _start(&"sip",SIP,SIP_LEVEL,to-SIP_CONTACT,atten)
 if action.playing:
  if (cue==&"pour" and (phase!="pour" or to>=POUR_END)) or (cue==&"sip" and phase!="sip"):
   action.stop();cue=&""
  else:action.volume_db=(SIP_LEVEL if cue==&"sip" else -10.)+atten

func coffee_water(dt:float,elapsed:float,duration:float)->void:
 if not _audible():silence();return
 var atten:=_attenuation()
 gain=move_toward(gain,0.0,dt*5.0)
 if gain<=DEAD_GAIN and boil.playing:boil.stop()
 elif boil.playing:boil.volume_db=-11.+linear_to_db(gain)+atten
 if cue!=&"drip" or not action.playing:
  action.stop()
  action.stream=pour_loops[_alternate(&"drip")]
  action.pitch_scale=1.0
  action.volume_db=-40.+atten
  action.play(fposmod(elapsed,action.stream.get_length()))
  cue=&"drip";started.emit(&"drip")
 var edge:=maxf(.015,smoothstep(0.,.10,elapsed)*(1.-smoothstep(duration-.12,duration,elapsed)))
 action.volume_db=-10.+linear_to_db(edge)+atten

func _start(id:StringName,clip:AudioStreamOggVorbis,level:float,offset:float,atten:float)->void:
 action.pitch_scale=_variation(id)
 action.stream=SIP_TAKES[_alternate(id,SIP_TAKES.size())] if id==&"sip" else (clip if _alternate(id)==0 else ALT[id])
 action.volume_db=level+atten
 cue=id
 action.play(offset);started.emit(id)

func _variation(id:StringName)->float:
 # Adjacent actions never pick the same delivery. Keep physical contact timing.
 var previous:=int(last_voice.get(id,-1))
 var index:=voice_rng.randi_range(0,2 if previous<0 else 1)
 if previous>=0 and index>=previous:index+=1
 last_voice[id]=index
 return [.975,1.0,1.035][index]

func _alternate(id:StringName,count:=2)->int:
 var prev:=int(last_take.get(id,-1))
 var index:=voice_rng.randi_range(0,count-1 if prev<0 else count-2)
 if prev>=0 and index>=prev:index+=1
 last_take[id]=index
 return index

func cancel_sip()->void:
 if cue==&"sip":
  action.stop();cue=&""
