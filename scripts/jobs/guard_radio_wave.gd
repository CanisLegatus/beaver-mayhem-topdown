extends RefCounted
## Optional warning event; each concurrent visitor owns an independent watched route.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Ledger=preload("res://scripts/jobs/guard_shift_ledger.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
const WINDOW:=27.0
const LEAD_MIN:=16
const LEAD_MAX:=28
const RADIO_ROLL:=22

static func plan(seed_value:int,raids:Array,force:=false,wanted_override:=0,span:=Watch.DURATION)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard-radio-thrashers-v1",seed_value])
 if rng.randi_range(0,99)>=RADIO_ROLL and not force:return {}
 var rooms:Array[int]=[]
 for at:int in range(84,int(span)-65,4):
  var clear:=true
  for row:Array in raids:
   var tail:=float(row[0]+row[1]+row[2])+Watch.LENGTH.escaped+4.0
   if float(at)<tail and float(at)+WINDOW+4.>=float(row[0]):clear=false;break
  if clear:rooms.append(at)
 if rooms.is_empty():return {}
 var begin:=rooms[rng.randi_range(0,rooms.size()-1)]
 var kind:=rng.randi_range(0,99)
 var wanted:=wanted_override if wanted_override in [1,2,3,5] else (1 if kind<25 else 2 if kind<55 else 3 if kind<86 else 5)
 return {"schema":1,"begin":float(begin),"warn_at":float(begin-rng.randi_range(LEAD_MIN,LEAD_MAX)),
  "wanted":wanted,"warned":false,"started":false,"done":false,"lost":0,"actors":[],
  "dog_id":-1,"dog_due":0.0,"dog_used":false}

static func valid(raw:Variant,clock:float,span:=Watch.SHIFT_DURATION)->bool:
 if raw is Dictionary and raw.is_empty():return true
 if not raw is Dictionary or raw.get("schema")!=1 or raw.get("wanted") not in [1,2,3,5]:return false
 for k:String in ["begin","warn_at","dog_due"]:
  if not raw.get(k) is float or not is_finite(raw[k]) or raw[k]<0. or raw[k]>span:return false
 if raw.begin<84. or raw.begin>span-64. or raw.begin-raw.warn_at<LEAD_MIN or raw.begin-raw.warn_at>LEAD_MAX:return false
 for k:String in ["warned","started","done","dog_used"]:
  if not raw.get(k) is bool:return false
 if not raw.get("lost") is int or raw.lost<0 or raw.lost>raw.wanted:return false
 if not raw.get("dog_id") is int or raw.dog_id< -1 or raw.dog_id>4:return false
 if not raw.get("actors") is Array or raw.actors.size()>raw.wanted:return false
 if raw.started and raw.begin>clock:return false
 if raw.warned and raw.warn_at>clock:return false
 if not raw.started and not raw.actors.is_empty():return false
 var bag_ids:Dictionary={}
 var lost:=0
 for i:int in raw.actors.size():
  var row:Variant=raw.actors[i]
  if not row is Dictionary or row.get("id")!=i or not row.get("bag") is int or row.bag<0 or row.bag>=Watch.LOT or bag_ids.has(row.bag):return false
  bag_ids[row.bag]=true
  if not row.get("recorded") is bool or not Watch.valid(row.get("watch"),true):return false
  if row.watch.schema!=2 or row.watch.seconds>clock or row.watch.raids.size()!=1 or row.watch.raids[0][0]!=int(raw.begin):return false
  if row.recorded:
   if row.watch.lost!=1:return false
   lost+=1
 return lost==raw.lost

static func attach(n:Dictionary)->void:
 if not n.has("radio"):
  if n.has("radio_quota"):
   var quota:int=int(n.radio_quota) if n.radio_quota is int else 0
   n.radio=plan(n.seed,n.get("raids",[]),true,quota,Watch.duration(n)) if n.schema==2 and quota in [1,2,3,5] else {}
  else:
   n.radio=plan(n.seed,n.get("raids",[]),false,0,Watch.duration(n)) if n.schema==2 else {}
  if not n.radio.is_empty() and n.seconds>n.radio.warn_at:n.radio={}
 elif not valid(n.radio,n.seconds,Watch.duration(n)):
  # Leave a corrupted event inert, never reroll a new paid guard shift.
  n.radio={}

static func _cast(n:Dictionary,r:Dictionary)->void:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard/radio/cast",n.seed,r.begin,r.wanted])
 var remaining:Array[int]=Watch.spares(n)
 var entrants:=[]
 var gate_origin:=rng.randi_range(0,5)
 for i:int in mini(r.wanted,remaining.size()):
  var side:=posmod(gate_origin+i,6)
  var pace:=rng.randi_range(0,2)
  var approach:=rng.randi_range(4,5) if pace==0 else rng.randi_range(8,11) if pace==1 else rng.randi_range(14,17)
  var escape:=rng.randi_range(4,5) if pace==0 else rng.randi_range(6,7) if pace==1 else rng.randi_range(7,8)
  var watch:=Watch.create(posmod(n.seed*7+193*i,10000))
  if Watch.duration(n)!=Watch.DURATION:watch.span=Watch.duration(n)
  watch.raids=[[int(r.begin),approach,escape,side,side,rng.randi_range(-100,100),rng.randi_range(-80,80)]]
  watch.seconds=r.begin
  watch.stage="approach";watch.started=r.begin
  entrants.append({"id":i,"bag":remaining[i],"recorded":false,"watch":watch})
 r.actors=entrants
 r.started=true
 if entrants.is_empty():r.done=true

static func active(n:Dictionary)->bool:
 var r:Dictionary=n.get("radio",{})
 return r.get("started",false) and not r.get("done",true)

static func armed(n:Dictionary,actor:Dictionary)->bool:
 var a:Dictionary=actor.watch
 return n.outside and a.stage=="carry" and bool(Watch.pickup_phase(a).get("has_contact",false)) and n.seconds>=float(n.get("reload_until",0.0))

static func shoot(n:Dictionary,actor:Dictionary,hit:bool)->bool:
 if not active(n) or not armed(n,actor):return false
 var a:Dictionary=actor.watch
 a.outside=true
 if not Watch.salt(a,hit):return false
 n.reload_until=float(n.seconds)+Watch.RELOAD_S
 if hit:Ledger.note_interception(n,"rifle")
 return true

static func free_shot(n:Dictionary,actor:Dictionary,hit:bool)->bool:
 if not active(n) or not Watch.free_shot(actor.watch,hit):return false
 if hit:Ledger.note_interception(n,"rifle")
 return true

static func step(n:Dictionary)->Array[String]:
 var signals:Array[String]=[]
 var r:Dictionary=n.get("radio",{})
 if r.is_empty() or r.done or n.finished:return signals
 if not r.warned and n.seconds>=r.warn_at:
  r.warned=true;signals.append("radio")
 if not r.started and n.seconds>=r.begin:
  if n.get("front_guard",false):
   r.started=true;r.done=true
   return signals
  _cast(n,r)
  if not r.done:signals.append("wave")
 if not r.started or r.done:return signals
 var still_here:=0
 for actor:Dictionary in r.actors:
  var a:Dictionary=actor.watch
  if a.index==0:
   var elapsed:=float(n.seconds)-float(a.seconds)
   if n.get("front_guard",false):Watch.presence_retreat(a)
   var cues:=Watch.tick(a,elapsed)
   if cues.has("loss") and not actor.recorded:
    if Watch.register_loss(n,actor.bag):
     r.lost+=1;signals.append("loss")
    actor.recorded=true
  if a.index==0:still_here+=1
 if still_here==0:r.done=true;signals.append("end")
 return signals

static func dog_eligible(n:Dictionary)->bool:
 if not active(n) or n.dogs>0.:return false
 var r:Dictionary=n.radio
 if r.dog_used:return false
 for actor:Dictionary in r.actors:
  if Watch.active(actor.watch):return true
 return false

static func send_dog(n:Dictionary,stock:Dictionary,automatic:bool,miss:=false)->int:
 if not dog_eligible(n):return 0
 if not n.outside and not automatic:return 0
 var r:Dictionary=n.radio
 var satiety:=float(stock.satiety)
 var diet:=Supply.dog_mode(satiety)
 if diet=="refuse":return 0
 var targets:Array[Dictionary]=[]
 for actor:Dictionary in r.actors:
  if Watch.active(actor.watch) and (not miss or Watch.pickup_phase(actor.watch).get("has_contact",false)):
   targets.append(actor)
 targets.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
  var left:Dictionary=a.watch
  var right:Dictionary=b.watch
  if left.stage!=right.stage:return left.stage=="carry"
  return float(left.progress)>float(right.progress))
 var count:=0
 var limit:=3 if satiety>=80. else 2
 for actor:Dictionary in targets:
  if count>=limit:break
  var a:Dictionary=actor.watch
  if not Watch.intercept(a,"dogs",true,Supply.dog_cooldown(satiety),miss and count==0):continue
  if not (miss and count==0):Ledger.note_interception(n,"dog")
  if count==0:r.dog_id=actor.id
  a.dog_slow=satiety<50.
  count+=1
 if count>0:
  r.dog_used=true
  n.dogs=Supply.dog_cooldown(satiety)
  stock.satiety=maxf(0.,satiety-Supply.CHASE_COST-2.0*float(count-1))
 return count

static func dog_step(n:Dictionary,stock:Dictionary)->int:
 if not dog_eligible(n):return 0
 var r:Dictionary=n.radio
 if Supply.dog_mode(stock.satiety)=="auto":return send_dog(n,stock,true)
 if r.dog_due<=0. or n.seconds<r.dog_due:return 0
 return send_dog(n,stock,true,posmod(hash(["slow-radio-dog",n.seed,r.begin]),2)==0)
