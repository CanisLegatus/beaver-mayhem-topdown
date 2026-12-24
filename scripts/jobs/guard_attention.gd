extends RefCounted
## Active shift time, never an app-wide cooldown. State lives in the same saved watch as raids.
const AWAKE_TIME:=218.0
const SLEEP_SKIP:=120.0
const SLEEP_SECONDS:=4.0
const KETTLE_STRESS:=.26
const SEQUENCE_LENGTH:=5
const PULSE:=.67
const GAP:=.29
const INTRO:=.72
var state:Dictionary
var sequence:=PackedInt32Array()
var reading:=false
var step:=0
var pick:=0
var elapsed:=0.0
var retry:=false

func setup(n:Dictionary)->void:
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

func sleeping()->bool:return state.sleep_left>0.0

func advance(dt:float)->float:
 state.stress=maxf(0.0,state.stress-dt/1650.0)
 if sleeping():
  var asleep:=minf(dt,float(state.sleep_left))
  state.sleep_left=maxf(0.0,state.sleep_left-asleep)
  if not sleeping():state.energy=.49
  return dt-asleep+asleep*SLEEP_SKIP/SLEEP_SECONDS
 state.energy=maxf(0.0,state.energy-dt/AWAKE_TIME)
 if state.energy<=0.0:state.sleep_left=SLEEP_SECONDS
 return dt

func veil(seconds:float)->float:
 if sleeping():return smoothstep(0.0,.38,minf(SLEEP_SECONDS-state.sleep_left,state.sleep_left))
 if state.energy>.32:return 0.0
 var exhaustion:float=1.0-state.energy/.32
 var cadence:=lerpf(12.0,3.8,exhaustion)
 var duration:=lerpf(.18,1.10,exhaustion)
 var blink:=fposmod(seconds,cadence)
 return smoothstep(0.0,.12,blink)*(1.0-smoothstep(duration*.66,duration,blink))*lerpf(.59,1.0,exhaustion)

func sip()->void:
 state.energy=minf(1.0,state.energy+.13)

func heat_started()->bool:
 if not state.power:return false
 state.heats+=1
 state.stress=minf(1.0,state.stress+KETTLE_STRESS)
 var risk:=smoothstep(.42,.93,float(state.stress))*.57
 var chance:=float(posmod(hash([state.seed,"booth/power",state.heats]),10001))/10000.0
 if chance>=risk:return false
 state.power=false
 state.faults+=1
 state.attempt=0
 return true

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
  retry=true;begin()
  return -1
 step+=1;pick=0
 if step<sequence.size():return 1
 state.power=true
 state.stress=.07
 retry=false
 sequence.clear()
 return 2
