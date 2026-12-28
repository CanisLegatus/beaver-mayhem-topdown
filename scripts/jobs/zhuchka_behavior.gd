extends Node
## Room-local dog; never changes the watch clock, wages, alarm, or Durak rules.
signal cue_requested(name: StringName, strength: float)
signal pose_requested(name: StringName)
signal gaze_requested(target: StringName)
signal route_requested(destination: StringName)
signal paw_slot_requested(slot:int)
signal cue_cancelled(name:StringName)

const STEP:=.10
const IDLES: Array[StringName]=[&"curious",&"yawn",&"lick",&"scratch"]
const CUE_LENGTH: Dictionary={
 &"sniff":2.15,&"curious":1.85,&"yawn":2.55,&"lick":.66,&"scratch":1.68,&"stretch":2.45,
 &"card_study":1.7,&"card_paw":1.38,&"card_sigh":1.24,&"card_bark":.67,
 &"card_away":2.1,&"card_rest":4.60,&"pet":2.9}
var rng:=RandomNumberGenerator.new()
var clock:=0.0
var _carry:=0.0
var _next_blink:=0.0
var _next_idle:=0.0
var _next_attention:=0.0
var _settle:=0.0
var _sleep_until:=0.0
var _look_again:=0.0
var _card_wait:=0.0
var _exclusive_until:=0.0
var _exclusive_name: StringName=&""
var cue_length:Callable # Optional runtime driver timing, fallback above for quiet/low-stage tests.
var _paw_must_finish:=false
var _transition:=false
var _paw_deadline:=0.0
var _intent_age:=0.0
var _last_card_think:=false
var _last_idle: StringName=&""
var pose: StringName=&"lying"
var gaze: StringName=&"player"
var alert:=false
var playing:=false
var idle_approach:=true
var live:=true
var ambient_patrol:=false
var feeding_pending:=false
var _next_patrol:=0.
var _patrol_settle:=0.
var ended_round:=false
var _waiting_on_player:=true
var _pet_next:=0.0
var _sound_next: Dictionary={}
var _last_probe:=0.0
var _route: StringName=&"bed"
var _pending_card: Array[Dictionary]=[]

func setup(seed_value: int)->void:
 rng.seed=seed_value
 _next_blink=rng.randf_range(3.,7.)
 _next_idle=rng.randf_range(8.,13.)
 _next_attention=rng.randf_range(26.,51.)
 _settle=rng.randf_range(31.,63.)
 _next_patrol=clock+rng.randf_range(10.,17.)
 _look_again=clock+4.
 pose_requested.emit(pose)
 gaze_requested.emit(gaze)

func _pose(value:StringName)->void:
 if value==pose:return
 pose=value
 pose_requested.emit(value)

func _gaze(value:StringName)->void:
 if value==gaze:return
 gaze=value
 gaze_requested.emit(value)

func _destination(value:StringName)->void:
 if _route==value:return
 _route=value
 route_requested.emit(value)

func _cue(name:StringName,strength:=1.0,force:=false)->bool:
 var duration:=float(CUE_LENGTH.get(name,0.0))
 if duration>0.0 and cue_length.is_valid():
  duration=maxf(duration,float(cue_length.call(name)))
 if duration>0.0:
  if clock<_exclusive_until and not force:return false
  _exclusive_until=clock+duration
  _exclusive_name=name
 cue_requested.emit(name,clampf(strength,0.,1.))
 return true

func _cancel_exclusive(name:StringName)->void:
 if _exclusive_name!=name:return
 _exclusive_until=clock
 _exclusive_name=&""
 cue_cancelled.emit(name)

func travel_started()->void:_transition=true

func travel_finished()->void:
 _transition=false
 # The body still eases into its final posture after the last planted step.
 if playing:_exclusive_until=maxf(_exclusive_until,clock+.92)

func hold_paw_until_contact_finished(seconds:float)->void:
 _paw_must_finish=true
 _paw_deadline=clock+maxf(0.,seconds)+1.2 # Misconfigured/hidden rig can't wedge game presentation.

func cue_finished(name:StringName)->void:
 if name==&"card_paw":_paw_must_finish=false

func _wake()->void:
 if pose!=&"sleeping":return
 _pose(&"lying")
 _settle=clock+rng.randf_range(32.,63.)
 _cue(&"stretch",.70)

func _sense(kind:StringName,focus:StringName,ear:StringName,weight:float)->void:
 if clock<float(_sound_next.get(kind,0.0)) or clock<_last_probe:return
 _sound_next[kind]=clock+4.
 _last_probe=clock+.38
 _wake()
 _gaze(focus)
 _look_again=clock+rng.randf_range(2.,4.)
 _cue(ear,weight)
 _intent_age=clock+5.

func event(kind:StringName,payload:Dictionary={})->void:
 if not live:return
 match kind:
  &"shift_end":
   playing=false;live=false;_pending_card.clear()
   _destination(&"bed");_pose(&"lying")
  &"player_near":
   if clock<float(_sound_next.get(kind,0.)):return
   _sound_next[kind]=clock+11.
   _wake();_gaze(&"player");_cue(&"wag",.86)
   _intent_age=clock+6.
  &"feeding":
   if not playing:
    _wake()
    feeding_pending=bool(payload.get("away",false)) or _route!=&"bed"
    _next_patrol=maxf(_next_patrol,clock+9.)
    if feeding_pending:
     if _route!=&"bed":_destination(&"bed")
     else:route_requested.emit(&"bed")
    else:_eat()

  &"door_open":
   _sense(kind,&"door",&"ear_left",.72)
  &"kettle_on":
   _sense(kind,&"kettle",&"ear_right",.49)
  &"lamp_on":
   if pose==&"sleeping":
    _wake();_gaze(&"lamp");_look_again=clock+2.
  &"outdoor_rustle":
   _sense(kind,&"window",&"ear_right",.88)
  &"stranger":
   var was_alert:=alert
   alert=true
   _sense(kind,&"window",&"ear_left",1.0)
   if not was_alert and not playing:_pose(&"sitting")
  &"yard_clear":
   alert=false
   if not playing:
    _gaze(&"player")
    if _route==&"bed":_pose(&"lying")
    _settle=clock+rng.randf_range(20.,39.)
  &"pet":
   if playing or alert or clock<_pet_next:return
   _pet_next=clock+3.1
   _wake();_gaze(&"player")
   _cue(&"pet",1.,true)
   _intent_age=clock+6.
  &"durak_enter":
   if playing:return
   playing=true;_wake();_destination(&"table");_pose(&"sitting")
   _gaze(&"cards");_card_wait=clock;_last_card_think=false
   _look_again=clock+3.
   if not _transition:_cue(&"card_study",.8)
  &"durak_exit":
   if not playing:return
   playing=false;_pending_card.clear();_paw_must_finish=false
   _cancel_exclusive(&"card_paw");_cancel_exclusive(&"card_rest")
   _destination(&"bed");_pose(&"lying")
   _gaze(&"window" if alert else &"player")
   _settle=clock+rng.randf_range(27.,48.)
   _next_patrol=maxf(_next_patrol,clock+9.)
  &"durak_round":
   ended_round=false;_waiting_on_player=true
   if playing:_card_wait=clock;_last_card_think=false;_gaze(&"cards")
  &"route_arrived":
   if payload.get("mark")==&"bed" and feeding_pending:_eat()
   if payload.get("mark")==&"table" and playing and _pending_card.is_empty():_cue(&"card_study",.8)
   if payload.get("mark")==&"sniff" and not playing:_cue(&"sniff",.9,true);_patrol_settle=clock+2.35
   if payload.get("mark")==&"watch" and not playing:_patrol_settle=clock+5.0
   if payload.get("mark")==&"player" and not playing and _route==&"player":_pose(&"sitting")
  &"durak_action":
   _card_action(payload)

func _eat()->void:
 feeding_pending=false
 _pose(&"sitting");_gaze(&"bowl");_cue(&"lick",.95,true)
 _intent_age=clock+3.0
 _next_patrol=maxf(_next_patrol,clock+8.)

func _card_action(data:Dictionary)->void:
 # Only committed rule actions can enter here. Button focus and previews do not.
 if not playing or ended_round:return
 _card_wait=clock;_last_card_think=false
 _cancel_exclusive(&"card_rest")
 _waiting_on_player=data.get("waiting_on_player",true)
 _gaze(&"cards");_look_again=clock+2.
 if data.get("by_dog",false):
  var action: StringName=StringName(data.get("action",""))
  match action:
   &"attack",&"defend":
    _card_queue(&"card_paw",1.,int(data.get("slot",-1)))
    if data.get("advantage",false):_card_queue(&"wag",.74)
   &"take":_card_queue(&"card_sigh",1.)
 var result: StringName=StringName(data.get("result","live"))
 if result!=&"live":
  ended_round=true
  if result==&"loss":_card_queue(&"card_bark",1.) # result from player's perspective
  elif result==&"win":_card_queue(&"card_away",1.)

func _card_queue(name:StringName,strength:float,slot:=-1)->void:
 # The panel may resolve multiple legal actions while the prior paw is moving.
 # The bounded presentation queue cannot delay or alter the rules engine.
 if _pending_card.size()>=4:
  if name not in [&"card_bark",&"card_away"]:return
  _pending_card.pop_back()
 _pending_card.append({"name":name,"strength":strength,"slot":slot})

func advance(dt:float)->void:
 if not live or not is_finite(dt) or dt<=0.:return
 _carry+=minf(dt,.40)
 while _carry>=STEP:
  _carry-=STEP;clock+=STEP;_tick()

func _tick()->void:
 if pose!=&"sleeping" and clock>=_next_blink:
  _next_blink=clock+rng.randf_range(3.2,8.7)
  if clock>=_exclusive_until or playing:
   _cue(&"blink",rng.randf_range(.85,1.))
 if playing:
  if _paw_must_finish and clock>=_paw_deadline:_paw_must_finish=false
  if not _pending_card.is_empty() and clock>=_exclusive_until and not _paw_must_finish and not _transition:
   var move:Dictionary=_pending_card.pop_front()
   if move.name==&"card_paw":paw_slot_requested.emit(move.slot)
   _cue(move.name,move.strength)
  if _pending_card.is_empty() and clock>=_look_again and not alert and not ended_round:
   _gaze(&"player" if gaze==&"cards" else &"cards")
   _look_again=clock+rng.randf_range(2.6,4.7)
  if _waiting_on_player and not ended_round and not _last_card_think and clock-_card_wait>=13. and not alert:
   if _cue(&"card_rest",1.):_last_card_think=true
  return
 if alert:return
 if ambient_patrol and not _transition and not feeding_pending:
  if _route==&"bed" and clock>=_next_patrol and clock>=_intent_age:
   _wake();_destination(&"sniff");_pose(&"standing")
   _next_patrol=clock+rng.randf_range(19.,34.)
   return
  if _route==&"sniff" and clock>=_patrol_settle:
   _destination(&"watch");_pose(&"sitting");return
  if _route==&"watch" and clock>=_patrol_settle:
   _destination(&"bed");_pose(&"lying");return
 if _route==&"player" and clock>=_intent_age:
  _destination(&"bed");_pose(&"lying")
 if pose==&"sleeping":
  if clock>=_sleep_until:
   _wake();return
  if clock>=_next_idle:
   _next_idle=clock+rng.randf_range(8.,20.)
   _cue(&"dream",rng.randf_range(.36,.60))
  return
 if clock>=_look_again and gaze!=&"player":_gaze(&"player")
 if idle_approach and clock>=_next_attention:
  _next_attention=clock+rng.randf_range(39.,79.)
  _destination(&"player");_pose(&"standing")
  _gaze(&"player");_cue(&"wag",.55)
  _intent_age=clock+rng.randf_range(5.,8.)
  _settle=clock+rng.randf_range(19.,33.)
  return
 if clock>=_settle and clock>=_intent_age and clock>=_exclusive_until and _route==&"bed":
  _pose(&"sleeping");_next_idle=clock+rng.randf_range(7.,15.)
  _sleep_until=clock+rng.randf_range(22.,44.)
  return
 if clock>=_next_idle and clock>=_exclusive_until:
  _next_idle=clock+rng.randf_range(7.,18.)
  var choice: StringName=IDLES[rng.randi_range(0,IDLES.size()-1)]
  if choice==_last_idle:choice=IDLES[(IDLES.find(choice)+1)%IDLES.size()]
  _last_idle=choice;_cue(choice,rng.randf_range(.55,.88))
