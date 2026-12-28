extends RefCounted
## Integrated electrical load hazard. Watts are approximate nameplate values,
## scaled to an old 2.0 kW feeder, not Godot light-energy multipliers.
const CAPACITY_W:=2000.
const BASE_W:=35.
const DESK_W:=60.
const CEILING_W:=100.
const KETTLE_W:=1600.
const CIRCUITS:Array[String]=["central","street_left","gate","street_right","rear_left","rear_right","rear_door","desk","ceiling"]
const LABELS:Array[String]=["Двор","Улица слева","Ворота","Улица справа","Тыл слева","Тыл справа","Задняя дверь","Настольный свет","Свет в сторожке"]
const WATTS:Array[float]=[220.,150.,110.,150.,140.,140.,55.,DESK_W,CEILING_W]
const ALL_MASK:=(1<<9)-1
const OUTSIDE_MASK:=(1<<7)-1
const DESK:=7
const CEILING:=8
# After repair a hot breaker needs a brief recovery interval. Exponential
# threshold sampled only once per fault ordinal; no per-frame PRNG calls.
const RECOVERY_S:=24.
var state:Dictionary={}
var attention:Dictionary={}
var seed_value:=0

func setup(n:Dictionary,source:Dictionary)->void:
 attention=source
 seed_value=int(n.get("seed",0))
 var saved:Variant=source.get("grid",{})
 state=saved if saved is Dictionary else {}
 attention.grid=state
 var live:bool=attention.get("power",true)!=false
 state.mask=clampi(int(state.get("mask",0)),0,ALL_MASK)
 if not live:state.mask=0
 var hazard:float=float(state.get("hazard",0.))
 state.hazard=clampf(hazard,0.,100.) if is_finite(hazard) else 0.
 var recovery:float=float(state.get("recovery",0.))
 state.recovery=clampf(recovery,0.,RECOVERY_S) if is_finite(recovery) else 0.

func is_on(index:int)->bool:
 return index>=0 and index<CIRCUITS.size() and (int(state.mask)&(1<<index))!=0

func mask()->int:return int(state.mask)

func toggle(index:int)->bool:
 if index<0 or index>=CIRCUITS.size() or not attention.get("power",true):return false
 state.mask=int(state.mask)^(1<<index)
 return true

func power_changed(live:bool)->void:
 if not live:
  state.mask=0
  state.hazard=0.
  state.recovery=RECOVERY_S
 # Recovery starts counting only while mains are live; never auto-toggle
 # outdoor circuits, including when a saved repaired shift is restored.

func note_heat()->void:
 attention.heats=mini(10000,int(attention.get("heats",0))+1)

static func load_watts(kettle:bool,load_mask:int)->float:
 var watts:=BASE_W+(KETTLE_W if kettle else 0.)
 for i in CIRCUITS.size():
  if (load_mask&(1<<i))!=0:watts+=WATTS[i]
 return watts

static func hazard_rate(watts:float)->float:
 # About one trip per ~16 min at 1 kW; ~20% chance per full 18s
 # heat with every lamp on. Even base load can trip, albeit rarely.
 var fraction:=clampf(watts/CAPACITY_W,0.,2.)
 return .00010+.0038*pow(fraction,3.)+.0032*pow(maxf(0.,fraction-1.),2.)

func threshold()->float:
 var u:float=(float(posmod(hash([seed_value,"guard/grid/r15",int(attention.get("faults",0))]),1000000))+.5)/1000000.
 return -log(1.-u)

func advance(dt:float,watts:float)->bool:
 if not attention.get("power",true) or not is_finite(dt) or dt<=0.:return false
 var rest:=minf(dt,float(state.recovery))
 state.recovery=maxf(0.,float(state.recovery)-rest)
 var active:=dt-rest
 if active<=0.:return false
 state.hazard=float(state.hazard)+hazard_rate(watts)*active
 if float(state.hazard)+1.e-10<threshold():return false
 attention.power=false
 attention.faults=mini(10000,int(attention.get("faults",0))+1)
 attention.attempt=0
 power_changed(false)
 return true
