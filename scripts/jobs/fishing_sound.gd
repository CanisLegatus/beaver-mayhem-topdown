extends Node
## Owns one transient and one sustained line voice, only while this shift is open.
const ROOT:="res://assets/audio/jobs/fishing/"
var ui
var state:Dictionary
var transient:AudioStreamPlayer
var line:AudioStreamPlayer
var samples:Dictionary={}
var seen:=0
var outro:=false

func setup(owner,s:Dictionary)->void:
 ui=owner;state=s;seen=int(s.event_no)
 transient=AudioStreamPlayer.new()
 transient.bus=&"SFX"
 add_child(transient)
 line=AudioStreamPlayer.new()
 line.bus=&"SFX";line.volume_db=-65.
 add_child(line)
 var resource:=_clip("line") as AudioStreamOggVorbis
 if resource!=null:
  var loop:=resource.duplicate() as AudioStreamOggVorbis
  loop.loop=true;line.stream=loop

func _clip(cue:String)->AudioStream:
 if cue not in samples:samples[cue]=load(ROOT+cue+".ogg")
 return samples[cue] as AudioStream

func _process(dt:float)->void:
 if not is_instance_valid(ui) or ui.board.game.mode!="jobs":
  transient.stop();line.stop();queue_free();return
 var active_shift:bool=ui.page=="shift" and ui.board.contract.get("id","")=="fish" and is_same(ui.board.contract.get("shift",{}),state)
 if not active_shift:
  # On success the board immediately replaces the shift with a receipt.
  line.stop()
  if ui.page=="receipt" and state.done and not ui.board.game.sound.muted:
   if not outro:
    outro=true;transient.stream=_clip("land");transient.volume_db=-11.;transient.play()
   elif not transient.playing:queue_free()
  else:transient.stop();queue_free()
  return
 # Only the fishing content changes when a timed slip or bite expiry
 # returns the player to the rig. The scene and audio have no state in a save.
 var phase:=preload("res://scripts/jobs/fishing_shift.gd").layout_phase(state)
 if is_instance_valid(ui.content) and ui.content.get_meta("fish_layout_phase","")!=phase:
  ui.shift()
 var mute:bool=ui.board.game.sound.muted
 if seen!=int(state.event_no):
  seen=int(state.event_no)
  var cue:=str(state.event)
  # A single tactile impulse, not a continuous buzz. Visual and audio
  # indicators remain available when the platform cannot vibrate.
  if OS.has_feature("mobile") and cue in ["bite","strain","land","snap"]:
   Input.vibrate_handheld(45 if cue in ["bite","land"] else 28)
  if not mute:
   var name:String={"warning":"nibble","run":"payout","miss":"nibble"}.get(cue,cue)
   transient.stream=_clip(name)
   transient.volume_db=-11. if cue in ["bite","snap","land"] else -17.
   transient.pitch_scale=1.
   transient.play()
 if mute:
  transient.stop();line.stop();line.volume_db=-65.
  return
 var pressure:float=state.strain if state.phase=="hook" else .0
 var active:=pressure>.17 and line.stream!=null
 line.volume_db=move_toward(line.volume_db,(-32.+20.*pressure) if active else -65.,dt*145.)
 if active:
  line.pitch_scale=lerpf(.72,1.39,clampf(pressure,0.,1.))
  if not line.playing:line.play()
 elif line.volume_db<-56. and line.playing:line.stop()
