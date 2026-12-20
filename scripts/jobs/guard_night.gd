extends RefCounted
## Active-play clock, independent from card undo and the real-world clock.
## One solved deal locks in the full card score; only the morning pays.
const Rules=preload("res://scripts/jobs/freecell.gd")
const Catalog=preload("res://scripts/jobs/catalog.gd")
const DURATION=720.0
const SHIFT_MINUTES=13*60
const START=20*60
const PENALTY=20
const COOLDOWN=65.0
const APPROACH=12.0
const RETURN=10.0
const ARRIVALS=[55,106,269,418,470,648]
const LENGTH={"approach":APPROACH,"carry":RETURN,"escaped":2.0,"flee":3.0}
const LOT=6

static func create(seed_value:int)->Dictionary:
 return {"schema":1,"seed":seed_value,"seconds":0.0,"lost":0,"dogs":0.0,"index":0,
  "outside":false,"stage":"quiet","progress":0.0,"last":"","finished":false,"started":0.0}

static func _arrival(n:Dictionary)->float:
 if n.index>=LOT:return DURATION
 # Tight early pairs guarantee at least one decision during cooldown.
 return float(ARRIVALS[n.index]+posmod(hash([n.seed,n.index,"watch"]),11)-5)

static func active(n:Dictionary)->bool:return n.stage in ["approach","carry"]

static func _enter(n:Dictionary,stage:String)->void:
 n.stage=stage;n.progress=0.0;n.started=n.seconds

static func clock(n:Dictionary)->String:
 var minutes:=posmod(START+floori(n.seconds*SHIFT_MINUTES/DURATION),1440)
 return "%02d:%02d"%[minutes/60,minutes%60]

static func earned_cards(state:Dictionary)->int:
 return 52 if state.night.get("solved_deal",false) else Rules.count_home(state)

static func gross(state:Dictionary)->int:
 return roundi(Catalog.wage("guard")*earned_cards(state)/52.0)

static func pay(state:Dictionary)->int:return maxi(0,gross(state)-state.night.lost*PENALTY)

static func percent(state:Dictionary)->int:return roundi(earned_cards(state)*100.0/52.0)

static func intercept(n:Dictionary,command:String)->bool:
 if not n.outside or not active(n):return false
 if command=="dogs" and n.dogs<=0.0:n.dogs=COOLDOWN
 elif command!="bang" or n.dogs<=0.0:return false
 n.last=command
 _enter(n,"flee")
 return true

static func tick(n:Dictionary,dt:float)->Array:
 var cues=[]
 if not is_finite(dt) or dt<=0 or n.finished:return cues
 var until:=minf(DURATION,n.seconds+dt)
 # Step on each boundary, not a random chance per frame. A dropped frame
 # cannot charge for the same bag twice or hide a phase from save/replay.
 while n.seconds<until:
  var boundary:float=_arrival(n) if n.stage=="quiet" else n.started+LENGTH[n.stage]
  var sample:=minf(until,boundary)
  n.dogs=maxf(0.0,n.dogs-(sample-n.seconds))
  n.seconds=sample
  if sample<boundary:
   if n.stage!="quiet":n.progress=(sample-n.started)/LENGTH[n.stage]
   break
  if sample>=DURATION:
   n.finished=true;_enter(n,"end");cues.append("morning");break
  match n.stage:
   "quiet":_enter(n,"approach");n.last="";cues.append("warning")
   "approach":_enter(n,"carry");cues.append("grab")
   "carry":n.lost+=1;n.last="loss";_enter(n,"escaped");cues.append("loss")
   "flee","escaped":n.index+=1;_enter(n,"quiet")
 return cues

static func valid(n:Variant,allow_end:=false)->bool:
 if not n is Dictionary or n.get("schema")!=1:return false
 for key in ["index","lost","seed"]:
  if not n.get(key) is int:return false
 if n.index<0 or n.index>LOT or n.lost<0 or n.lost>LOT:return false
 for key in ["seconds","started","dogs","progress"]:
  if not n.get(key) is float or not is_finite(n[key]) or n[key]<0:return false
 if n.seconds>DURATION or n.started>n.seconds or n.dogs>COOLDOWN or n.progress>1:return false
 if n.has("solved_deal") and not n.solved_deal is bool:return false
 if not n.get("outside") is bool or not n.get("finished") is bool:return false
 if n.get("last") not in ["","dogs","bang","loss"] or not n.get("stage") is String:return false
 if n.lost>n.index+int(n.stage=="escaped"):return false
 if n.finished:return allow_end and n.seconds==DURATION and n.index==LOT and n.stage=="end"
 if n.seconds>=DURATION:return false
 if n.stage=="quiet":return n.seconds<_arrival(n)
 if not LENGTH.has(n.stage) or n.index>=LOT or n.seconds>=n.started+LENGTH[n.stage]:return false
 if n.started<_arrival(n) or n.started>_arrival(n)+APPROACH+RETURN:return false
 if n.stage=="approach" and n.started!=_arrival(n):return false
 if n.stage=="carry" and n.started!=_arrival(n)+APPROACH:return false
 if n.stage=="escaped" and n.last!="loss":return false
 if n.stage=="flee" and n.last not in ["dogs","bang"]:return false
 return true
