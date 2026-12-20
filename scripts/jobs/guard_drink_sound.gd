extends Node
## Three short local Foley sounds follow the kettle/cup animation. The watch
## makes all focus, mute and interruption decisions; no second soundscape bus.
const BOIL:=preload("res://assets/audio/jobs/guard/kettle_boiling.ogg")
const POUR:=preload("res://assets/audio/jobs/guard/kettle_pour.ogg")
const SIP:=preload("res://assets/audio/jobs/guard/cup_sip.ogg")
const DEAD_GAIN:=.001
const POUR_START:=.29
const POUR_END:=1.05
const SIP_CONTACT:=.23
const SIP_RELEASE:=.59
signal started(cue:StringName)
var boil:AudioStreamPlayer
var action:AudioStreamPlayer
var gain:=0.0
var cue:=&""
var enabled:Callable
var outside:Callable
var warning:Callable

func setup(accept_sound:Callable,near_window:Callable,priority_cue:Callable)->void:
 enabled=accept_sound;outside=near_window;warning=priority_cue
 # Still stop local sound when the rules manual suspends table processing.
 process_mode=Node.PROCESS_MODE_ALWAYS
 boil=_player()
 var source:=BOIL.duplicate() as AudioStreamOggVorbis
 source.loop=true
 boil.stream=source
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
  if not boil.playing:boil.play();started.emit(&"boil")
 elif boil.playing:boil.stop()

 if phase=="pour" and from<POUR_START and to>=POUR_START and to<POUR_END:
  _start(&"pour",POUR,-10.,to-POUR_START,atten)
 elif phase=="sip" and from<SIP_CONTACT and to>=SIP_CONTACT and to<SIP_RELEASE:
  _start(&"sip",SIP,-10.,to-SIP_CONTACT,atten)
 if action.playing:
  if (cue==&"pour" and (phase!="pour" or to>=POUR_END)) or (cue==&"sip" and (phase!="sip" or to>=SIP_RELEASE)):
   action.stop();cue=&""
  else:action.volume_db=-10.+atten

func _start(id:StringName,clip:AudioStreamOggVorbis,level:float,offset:float,atten:float)->void:
 action.stream=clip;action.volume_db=level+atten
 cue=id
 action.play(offset);started.emit(id)
