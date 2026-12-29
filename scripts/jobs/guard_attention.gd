extends RefCounted
## Active shift time, never an app-wide cooldown. State lives in the same saved watch as raids.
## At full energy: 3:58 before the first yawn, 5:50 before unassisted sleep.
const AWAKE_TIME:=350.0
const DROWSY_ENERGY:=.32
const SLEEP_SKIP:=120.0
const SLEEP_SECONDS:=4.0
const SEQUENCE_LENGTH:=5
const PULSE:=.67
const GAP:=.29
const INTRO:=.72
var state:Dictionary
var awake_time:=AWAKE_TIME
var sequence:=PackedInt32Array()
var reading:=false
var step:=0
var pick:=0
var elapsed:=0.0
var retry:=false
var retry_step:=0
# Independent, elapsed-time phases. Never derive blink phase from a changing
# period or the accelerated in-game clock: that can jump between darkness/light.
var warning_elapsed:=-1.0
var warning_wait:=0.0
var warning_hold:=1.0
var closure:=0.0
var sleep_start_closure:=0.0
var yawn_pending:=false

func setup(n:Dictionary)->void:
 # Keep the relative fatigue rhythm on 24-minute paid shifts; old saves
 # and the quarry retain their original pacing.
 awake_time=AWAKE_TIME*1.5 if n.get("checkin",{}).get("duration")==1440. else AWAKE_TIME
 var v:Variant=n.get("attention",{})
 state=v if v is Dictionary else {}
 n.attention=state
 for pair in [["energy",1.0],["stress",0.0],["sleep_left",0.0]]:
  var x:Variant=state.get(pair[0],pair[1])
  var ceiling:=SLEEP_SECONDS if pair[0]=="sleep_left" else 1.0
  state[pair[0]]=clampf(float(x),0.0,ceiling) if (x is int or x is float) and is_finite(float(x)) else pair[1]
 for k in ["heats","faults","attempt"]:
  var x:Variant=state.get(k,0)
  state[k]=clampi(x,0,10000) if x is int else 0
 state.power=state.get("power",true)!=false
 state.seed=int(n.get("seed",0))
 warning_elapsed=-1.0;warning_wait=0.0;closure=0.0;yawn_pending=false
 sleep_start_closure=0.0

func sleeping()->bool:return state.sleep_left>0.0

func advance(dt:float)->float:
 state.stress=maxf(0.0,state.stress-dt/1650.0)
 if sleeping():
  var asleep:=minf(dt,float(state.sleep_left))
  state.sleep_left=maxf(0.0,state.sleep_left-asleep)
  var age:=SLEEP_SECONDS-float(state.sleep_left)
  closure=lerpf(sleep_start_closure,1.0,smoothstep(0.0,.90,age))*(1.0-smoothstep(SLEEP_SECONDS-.85,SLEEP_SECONDS,age))
  if not sleeping():
   state.energy=.49;closure=0.0;warning_elapsed=-1.0;warning_wait=0.0
  return dt-asleep+asleep*SLEEP_SKIP/SLEEP_SECONDS
 state.energy=maxf(0.0,state.energy-dt/awake_time)
 if state.energy<=0.0:
  sleep_start_closure=closure
  state.sleep_left=SLEEP_SECONDS
  warning_elapsed=-1.0;yawn_pending=false
 else:
  _advance_drowsiness(dt)
 return dt

func _advance_drowsiness(dt:float)->void:
 if warning_elapsed>=0.0:
  warning_elapsed+=dt
  var t:=warning_elapsed
  var close_begin:=.55
  var closed_at:=close_begin+.9
  var open_at:=closed_at+warning_hold
  closure=smoothstep(close_begin,closed_at,t)*(1.0-smoothstep(open_at,open_at+.85,t))
  if t>=open_at+.85:
   warning_elapsed=-1.0;closure=0.0
   warning_wait=lerpf(7.0,30.0,clampf(float(state.energy)/DROWSY_ENERGY,0.0,1.0))
  return
 if state.energy>DROWSY_ENERGY:
  warning_wait=0.0;closure=0.0
  return
 warning_wait-=dt
 if warning_wait<=0.0:
  warning_elapsed=0.0
  warning_hold=lerpf(3.0,1.0,clampf(float(state.energy)/DROWSY_ENERGY,0.0,1.0))
  yawn_pending=true

func take_yawn()->bool:
 var started:=yawn_pending;yawn_pending=false;return started

func veil(_seconds:float=0.0)->float:
 return closure

func sip()->void:
 state.energy=minf(1.0,state.energy+.13)

func coffee_sip(final:bool)->void:
 state.energy=1.0 if final else minf(1.0,state.energy+.34)

func heat_started()->bool:
 # Retained only as source-compatible counter for old fixtures. Electrical
 # failure now belongs to the cumulative GuardPowerGrid, never a kettle roll.
 if not state.power:return false
 state.heats+=1
 return false

static func generate(seed_value:int,fault:int,attempt:int)->PackedInt32Array:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash([seed_value,"booth/diagnostics",fault,attempt])
 var patterns:Array[int]=[1,2,3,4,5,6,7]
 for i in range(patterns.size()-1,0,-1):
  var j:=rng.randi_range(0,i)
  var a:=patterns[i];patterns[i]=patterns[j];patterns[j]=a
 return PackedInt32Array(patterns.slice(0,SEQUENCE_LENGTH))

func begin()->void:
 var previous:=sequence
 while true:
  sequence=generate(state.seed,state.faults,state.attempt)
  state.attempt+=1
  if sequence!=previous:break
 step=0;pick=0;elapsed=0.0;reading=true

func update(dt:float)->void:
 if not reading:return
 elapsed+=dt
 if elapsed>=INTRO+(PULSE+GAP)*SEQUENCE_LENGTH:reading=false

func lamps()->int:
 if not reading:return pick
 if elapsed<INTRO:return 0
 var t:=elapsed-INTRO
 var i:=floori(t/(PULSE+GAP))
 return sequence[i] if i<sequence.size() and fposmod(t,PULSE+GAP)<PULSE else 0

func submit()->int:
 if reading or pick==0 or sequence.is_empty() or state.power:return 0
 if pick!=sequence[step]:
  retry=true;retry_step=step+1;begin()
  return -1
 step+=1;pick=0
 if step<sequence.size():return 1
 state.power=true
 state.stress=.07
 retry=false;retry_step=0
 sequence.clear()
 return 2
