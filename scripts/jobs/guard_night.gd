extends RefCounted
## Active-play clock, independent from card undo and the real-world clock.
## Each completed deal contributes to the single physical checkout.
const Rules=preload("res://scripts/jobs/freecell.gd")
const Ledger=preload("res://scripts/jobs/guard_shift_ledger.gd")
const DURATION=960.0 # legacy 16-minute watches and quarry
const SHIFT_DURATION:=1440.0 # new paid guard shifts
const LEGACY_DURATION=720.0
const SHIFT_MINUTES=13*60
const START=20*60
# New ordinary guard watches keep civil/astronomical time in lockstep but
# compress the brightly lit ends. Mining and legacy saved watches stay linear.
const CLOCK_PROFILE:=1
const CLOCK_KNOTS=[Vector2(0.,0.),Vector2(.10,90.),Vector2(.18,180.),Vector2(.78,360.),Vector2(.90,480.),Vector2(1.,780.)]
const PENALTY=20
const COOLDOWN=65.0
const APPROACH=12.0
const RETURN=10.0
# Keep the persisted "carry" interval and its original deadline. The first
# part is a stationary lift; only the rest is travel. Times are active seconds.
const PICKUP_S:=1.20
const CONTACT_S:=.48
const ESCAPE_SPRINT:=2.52
const RELOAD_S:=.94
const LEGACY_ARRIVALS=[55,106,269,418,470,648]
const LENGTH={"approach":APPROACH,"carry":RETURN,"escaped":2.0,"flee":3.0}
const LOT=6
const MAX_VISITS:=24
const BUSY_FIRST_MIN:=45
const BUSY_FIRST_MAX:=80
const RADIO_GAP_BONUS:=35

# New shifts roll once. The plan is plain integers in the save, never a per-frame
# random chance; suspending a shift or starting another card deal cannot reroll it.
const OPEN_GRACE:=32
const MIN_SPACING:=38 # max approach (18) + carry (13) + flee (3), then at least 4s quiet
const LAST_START:=int(SHIFT_DURATION)-38
const FIRST_RAID_MIN:=120 # 2 active minutes: time to settle into the shift
const FIRST_RAID_MAX:=240 # no more empty first twelve minutes by design
# Paid shifts draw a hidden intensity once, including all radio visitors.
# The separate radio event is allocated out of this same headcount.
static func shift_budget(seed_value:int)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash("guard/raids/mood/v5:%d"%seed_value)
 var mood:=rng.randi_range(0,99)
 var profile:=0 if mood<30 else 1 if mood<80 else 2 if mood<97 else 3
 var total:=rng.randi_range([3,8,14,20][profile],[6,12,18,24][profile])
 var quota:=0
 if rng.randi_range(0,99)<[0,18,40,75][profile]:
  quota=[1,2,3,5][rng.randi_range(0,2 if profile==1 else 3)]
  if quota>total-2:quota=mini(3,total-2)
 return {"profile":profile,"total":total,"radio":quota}

static func build_plan(seed_value:int,busy:=false)->Array:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(("guard/raids/v5:%d" if busy else "guard/raids/v3:%d")%seed_value)
 var mood:=rng.randi_range(0,99)
 # Even an uneventful shift has two opportunities to actually guard the lot.
 # Existing saved plans remain authoritative (see _valid_plan).
 var count:=2
 if mood>=37 and mood<73:count=rng.randi_range(2,3)
 elif mood>=73:count=rng.randi_range(4,LOT)
 var reserve:=false
 var budget:=shift_budget(seed_value) if busy else {}
 if busy:
  count=int(budget.total)-int(budget.radio)
  reserve=int(budget.radio)>0
 var first:=rng.randi_range(FIRST_RAID_MIN,FIRST_RAID_MAX)
 if busy:
  var profile:int=budget.profile
  first=rng.randi_range([90,75,60,45][profile],[210,160,120,80][profile])
 var radio_gap:=rng.randi_range(1,count-1) if reserve else -1
 var rolls:Array[int]=[0]
 var raids:Array=[]
 var deadline:=LAST_START if busy else int(DURATION)-38
 var slack:=deadline-first-MIN_SPACING*(count-1)-(RADIO_GAP_BONUS if reserve else 0)
 # A minority of heavy shifts cluster after the first visit, preserving
 # clear time for each actor. Radio attacks still own their parallel slots.
 var burst:=not busy and count>=4 and posmod(hash(["guard/raid-wave/v1",seed_value]),4)==0
 for i in range(1,count):
  rolls.append(rng.randi_range(0,mini(51,slack) if burst else slack))
 rolls.sort()
 for i in count:
  var kind:=rng.randi_range(0,99)
  var approach:=rng.randi_range(3,5) if kind<25 else rng.randi_range(8,13) if kind<72 else rng.randi_range(15,18)
  var escape:=rng.randi_range(4,5) if kind<25 else rng.randi_range(7,11) if kind<72 else rng.randi_range(10,13)
  raids.append([first+rolls[i]+MIN_SPACING*i+(RADIO_GAP_BONUS if reserve and i>=radio_gap else 0),approach,escape,
   rng.randi_range(0,5),rng.randi_range(0,5),rng.randi_range(-100,100),rng.randi_range(-80,80)])
 return raids

static func create(seed_value:int)->Dictionary:
 return {"schema":2,"raids":build_plan(seed_value),"seed":seed_value,"seconds":0.0,"lost":0,"dogs":0.0,"index":0,
  "outside":false,"stage":"quiet","progress":0.0,"last":"","finished":false,"started":0.0}

static func duration(n:Dictionary)->float:
 var gate:Variant=n.get("checkin",{})
 var span:Variant=gate.get("duration",n.get("span",DURATION)) if gate is Dictionary else DURATION
 return float(span) if span in [LEGACY_DURATION,DURATION,SHIFT_DURATION] else DURATION

static func create_shift(variant:int,seed_value:int)->Dictionary:
 var state:=Rules.undealt(variant)
 var n:=create(seed_value)
 n[Ledger.KEY]=Ledger.create()
 n.raids=build_plan(seed_value,true)
 n.radio_quota=shift_budget(seed_value).radio
 n.clock_profile=CLOCK_PROFILE
 n.checkin=preload("res://scripts/jobs/shift_check_in.gd").make(SHIFT_DURATION,0)
 state.night=n
 return state

static func sack_mask(n:Dictionary)->int:
 return int(n.get("sack_mask",(1<<clampi(int(n.get("lost",0)),0,LOT))-1))

static func spares(n:Dictionary)->Array[int]:
 var mask:=sack_mask(n)
 var left:Array[int]=[]
 for id:int in LOT:
  if (mask&(1<<id))==0:left.append(id)
 return left

static func next_bag(n:Dictionary)->int:
 var left:=spares(n)
 return left[0] if not left.is_empty() else LOT-1

static func register_loss(n:Dictionary,id:int)->bool:
 if id<0 or id>=LOT or n.lost>=LOT:return false
 var mask:=sack_mask(n)
 if (mask&(1<<id))!=0:return false
 n.sack_mask=mask|(1<<id)
 n.lost+=1
 return true

static func _arrival(n:Dictionary)->float:
 if n.index>=visit_count(n):return duration(n)
 if n.schema==2:return float(n.raids[n.index][0])
 # A suspended pre-update shift keeps its original appointments.
 return float(LEGACY_ARRIVALS[n.index]+posmod(hash([n.seed,n.index,"watch"]),11)-5)

static func visit_count(n:Dictionary)->int:return n.raids.size() if n.schema==2 else LOT

static func visitor_style(n:Dictionary)->String:
 # Existing saved seven-integer rows are authoritative. Derive mannerisms
 # from their duration and path variation rather than rolling a second cast.
 var raids:Variant=n.get("raids",[])
 var index:=int(n.get("index",0))
 if n.get("schema",1)!=2 or index<0 or index>=raids.size():return "steady"
 var row:Array=raids[index]
 if int(row[1])<=5:return "rush"
 if int(row[1])>=14:return "stealth"
 return "steady"

static func step_gain_db(n:Dictionary)->float:
 match visitor_style(n):
  "rush":return 5.
  "stealth":return -80.
 return 0.

static func phase_seconds(n:Dictionary,stage:String)->float:
 if stage=="carry" and n.has("sprint_end"):
  return float(n.sprint_end)-(_arrival(n)+phase_seconds(n,"approach"))
 return _normal_duration(n,stage)

static func _normal_duration(n:Dictionary,stage:String)->float:
 if n.schema==2 and stage in ["approach","carry"]:
  return float(n.raids[n.index][1 if stage=="approach" else 2])
 return float(LENGTH[stage])

static func _carry_sample(started:float,at:float,duration:float)->Dictionary:
 var has_contact:=at>=started+CONTACT_S
 var is_lifting:=at<started+PICKUP_S
 var elapsed:=clampf(at-started,0.,duration)
 # Clamp at the same absolute boundary used for cueing to avoid cancellation
 # artifacts from subtracting the large shift clock at exactly .48 or 1.20.
 if has_contact:elapsed=maxf(elapsed,CONTACT_S)
 if not is_lifting:elapsed=maxf(elapsed,PICKUP_S)
 var pickup_elapsed:=minf(elapsed,PICKUP_S)
 return {"pickup_elapsed":pickup_elapsed,"pickup_progress":pickup_elapsed/PICKUP_S,
  "has_contact":has_contact,"is_lifting":is_lifting,
  "carry_progress":maxf(0.,elapsed-PICKUP_S)/(duration-PICKUP_S)}

static func pickup_phase(n:Dictionary)->Dictionary:
 if n.stage!="carry":return {}
 return _carry_at(n,n.started,n.seconds)

static func _carry_at(n:Dictionary,started:float,at:float)->Dictionary:
 var normal:=_normal_duration(n,"carry")
 var phase:=_carry_sample(started,at,normal)
 if n.has("sprint_at") and at>=float(n.sprint_at):
  var first:=float(_carry_sample(started,n.sprint_at,normal).carry_progress)
  var sprint:=clampf(inverse_lerp(float(n.sprint_at),float(n.sprint_end),at),0.0,1.0)
  phase.carry_progress=lerpf(first,1.,sprint)
  phase.is_lifting=false
 return phase

static func interrupted_phase(n:Dictionary)->Dictionary:
 if n.stage!="flee":return {}
 # "started" is already persisted in both watch schemas: the instant of
 # interception. This recovers the exact phase even in old saves that have
 # neither flee_leg nor flee_at, with no second clock or save migration.
 var arrival:=_arrival(n)
 var approach:=phase_seconds(n,"approach")
 var origin:float=n.started
 if origin<arrival+approach:
  return {"leg":"approach","approach_progress":clampf((origin-arrival)/approach,0.,1.)}
 var phase:=_carry_at(n,arrival+approach,origin)
 phase["leg"]="carry"
 return phase

static func _valid_plan(plan:Variant,span:float)->bool:
 if not plan is Array or plan.size()>(MAX_VISITS if span==SHIFT_DURATION else 20):return false
 var prev:=OPEN_GRACE-MIN_SPACING
 for row in plan:
  if not row is Array or row.size()!=7:return false
  for x in row:
   if not x is int:return false
  if row[0]<prev+MIN_SPACING or row[0]>int(span)-38:return false
  if row[1]<3 or row[1]>18 or row[2]<4 or row[2]>13:return false
  if row[3]<0 or row[3]>5 or row[4]<0 or row[4]>5:return false
  if absi(row[5])>100 or absi(row[6])>80:return false
  prev=row[0]
 return true

static func active(n:Dictionary)->bool:return n.stage in ["approach","carry"]

static func _enter(n:Dictionary,stage:String)->void:
 n.stage=stage;n.progress=0.0;n.started=n.seconds

static func civil_fraction(seconds:float,span:float,profile:int=0)->float:
 var f:=clampf(seconds/span,0.,1.)
 if profile!=CLOCK_PROFILE:return f
 for i in range(1,CLOCK_KNOTS.size()):
  var a:Vector2=CLOCK_KNOTS[i-1];var b:Vector2=CLOCK_KNOTS[i]
  if f<=b.x:return lerpf(a.y,b.y,inverse_lerp(a.x,b.x,f))/SHIFT_MINUTES
 return 1.

static func active_seconds_at_minutes(minutes:float,span:float,profile:int=0)->float:
 var m:=clampf(minutes,0.,SHIFT_MINUTES)
 if profile!=CLOCK_PROFILE:return m*span/SHIFT_MINUTES
 for i in range(1,CLOCK_KNOTS.size()):
  var a:Vector2=CLOCK_KNOTS[i-1];var b:Vector2=CLOCK_KNOTS[i]
  if m<=b.y:return lerpf(a.x,b.x,inverse_lerp(a.y,b.y,m))*span
 return span

static func clock(n:Dictionary)->String:
 var minutes:=posmod(START+floori(civil_fraction(float(n.seconds),duration(n),int(n.get("clock_profile",0)))*SHIFT_MINUTES+.000001),1440)
 return "%02d:%02d"%[minutes/60,minutes%60]

static func earned_cards(state:Dictionary)->int:
 return 52 if state.night.get("solved_deal",false) else Rules.count_home(state)

static func gross(state:Dictionary)->int:
 if state.night.has(Ledger.KEY):return Ledger.breakdown(state.night).gross
 return roundi(100*earned_cards(state)/52.0)

static func pay(state:Dictionary)->int:
 if state.night.has(Ledger.KEY):return Ledger.breakdown(state.night).paid
 return maxi(0,gross(state)-state.night.lost*PENALTY)

static func penalty(state:Dictionary)->int:
 if state.night.has(Ledger.KEY):return Ledger.breakdown(state.night).penalty
 return state.night.lost*PENALTY

static func percent(state:Dictionary)->int:return roundi(earned_cards(state)*100.0/52.0)

static func intercept(n:Dictionary,command:String,automatic:=false,cooldown:=COOLDOWN,miss:=false)->bool:
 if (not n.outside and not automatic) or not active(n):return false
 if command=="dogs" and n.dogs<=0.0:n.dogs=clampf(cooldown,0.,COOLDOWN)
 elif command!="bang" or n.dogs<=0.0:return false
 if n.schema==2:
  n["flee_leg"]=n.stage;n["flee_at"]=n.progress
 n.last="dogs_miss" if miss and command=="dogs" else command
 if command=="dogs" and not miss:Ledger.note_interception(n,"dog")
 _enter(n,"flee")
 return true

# Purely game timing: only a carrying actor in the yard, and a visible reload gate.
static func salt_ready(n:Dictionary)->bool:
 return n.outside and n.stage=="carry" and pickup_phase(n).get("has_contact",false) and n.seconds>=float(n.get("reload_until",0.0))

static func salt(n:Dictionary,match_mark:bool)->bool:
 if not salt_ready(n):return false
 n.reload_until=float(n.seconds)+RELOAD_S
 n["salt_used"]=n.index
 if not match_mark:
  if not n.has("sprint_at"):
   n.sprint_at=float(n.seconds)
   var natural_end:=float(n.started)+_normal_duration(n,"carry")
   n.sprint_end=minf(natural_end,float(n.seconds)+ESCAPE_SPRINT)
  return true
 n["flee_leg"]=n.stage;n["flee_at"]=n.progress
 n.last="salt_hit"
 Ledger.note_interception(n,"rifle")
 _enter(n,"flee")
 return true

static func presence_retreat(n:Dictionary)->bool:
 if not active(n):return false
 if n.schema==2:
  n.flee_leg=n.stage;n.flee_at=n.progress
 n.last="bang"
 _enter(n,"flee")
 return true

static func free_shot(n:Dictionary,hit:bool)->bool:
 if n.get("finished",false) or not active(n):return false
 if not hit:
  if n.stage=="carry" and pickup_phase(n).get("has_contact",false):
   if not n.has("sprint_at"):
    n.sprint_at=float(n.seconds)
    n.sprint_end=minf(float(n.started)+_normal_duration(n,"carry"),float(n.seconds)+ESCAPE_SPRINT)
   return true
  return presence_retreat(n)
 if n.schema==2:
  n.flee_leg=n.stage;n.flee_at=n.progress
 n.last="salt_hit"
 Ledger.note_interception(n,"rifle")
 _enter(n,"flee")
 return true

static func tick(n:Dictionary,dt:float)->Array:
 var cues=[]
 if not is_finite(dt) or dt<=0 or n.finished or n.get("checkin",{}).get("phase","")=="waiting":return cues
 if n.stage=="quiet" and n.lost>=LOT:n.index=visit_count(n)
 var end_time:=duration(n)
 var until:=minf(end_time,n.seconds+dt)
 if n.get("front_guard",false):presence_retreat(n)
 # Step on each boundary, not a random chance per frame. A dropped frame
 # cannot charge for the same bag twice or hide a phase from save/replay.
 while n.seconds<until:
  var boundary:float=_arrival(n) if n.stage=="quiet" else n.started+phase_seconds(n,n.stage)
  var on_contact:bool=n.stage=="carry" and n.seconds<n.started+CONTACT_S
  if on_contact:boundary=n.started+CONTACT_S
  var on_foot:bool=n.stage=="approach" and visitor_style(n)=="rush" and n.seconds<n.started+.65
  if on_foot:boundary=n.started+.65
  var sample:=minf(until,boundary)
  n.dogs=maxf(0.0,n.dogs-(sample-n.seconds))
  n.seconds=sample
  if n.stage!="quiet":n.progress=(sample-n.started)/phase_seconds(n,n.stage)
  if sample<boundary:break
  if sample>=end_time:
   n.finished=true;n.index=visit_count(n);_enter(n,"end");cues.append("morning");break
  if on_contact:
   if visitor_style(n)=="steady":cues.append("grab")
   continue
  if on_foot:
   cues.append("warning")
   continue
  match n.stage:
   "quiet":
    if n.get("front_guard",false):
     n.index+=1
     continue
    _enter(n,"approach");n.last="";n.current_bag=next_bag(n)
   "approach":_enter(n,"carry")
   "carry":
    if register_loss(n,int(n.get("current_bag",next_bag(n)))):cues.append("loss")
    n.last="loss";_enter(n,"escaped")
   "flee","escaped":
    if n.last in ["salt_miss","dogs_miss"] and register_loss(n,int(n.get("current_bag",next_bag(n)))):cues.append("loss")
    n.erase("sprint_at");n.erase("sprint_end")
    n.index+=1;n.erase("current_bag");_enter(n,"quiet")
    if n.lost>=LOT:n.index=visit_count(n)
 return cues

static func valid(n:Variant,allow_end:=false)->bool:
 if not n is Dictionary or n.get("schema") not in [1,2]:return false
 if n.has("span") and (n.has("checkin") or n.span not in [DURATION,LEGACY_DURATION,SHIFT_DURATION]):return false
 if n.schema==2 and not _valid_plan(n.get("raids"),duration(n)):return false
 for key in ["index","lost","seed"]:
  if not n.get(key) is int:return false
 if n.index<0 or n.index>visit_count(n) or n.lost<0 or n.lost>LOT:return false
 for key in ["seconds","started","dogs","progress"]:
  if not n.get(key) is float or not is_finite(n[key]) or n[key]<0:return false
 var end_time:=duration(n)
 if n.seconds>end_time or n.started>n.seconds or n.dogs>COOLDOWN or n.progress>1:return false
 if n.has("checkin"):
  var gate:Variant=n.checkin
  if not gate is Dictionary or gate.get("phase") not in ["waiting","active","finished"] or gate.get("duration") not in [SHIFT_DURATION,DURATION,LEGACY_DURATION] or gate.get("cost")!=0:return false
  if gate.phase=="waiting" and (n.seconds!=0. or n.index!=0 or n.lost!=0 or n.finished):return false
  if gate.phase=="finished" and not n.finished:return false
 if n.has("solved_deal") and not n.solved_deal is bool:return false
 if n.has(Ledger.KEY):
  if not n.has("checkin") or not Ledger.valid(n):return false
  if (n.checkin.phase=="finished") != (n[Ledger.KEY].checkout in ["dialing","ringing","answered","receipt"]):return false
 if not n.get("outside") is bool or not n.get("finished") is bool:return false
 if n.get("last") not in ["","dogs","dogs_miss","bang","loss","salt_hit","salt_miss"] or not n.get("stage") is String:return false
 if n.has("sack_mask"):
  if not n.sack_mask is int or n.sack_mask<0 or n.sack_mask>=(1<<LOT) or LOT-spares(n).size()!=n.lost:return false
 if n.has("current_bag") and (not n.current_bag is int or n.current_bag<0 or n.current_bag>=LOT):return false
 var radio:Variant=n.get("radio",{})
 var radio_losses:Variant=radio.get("lost",0) if radio is Dictionary else -1
 if not radio_losses is int or radio_losses<0 or radio_losses>n.lost:return false
 if n.lost-radio_losses>n.index+int(n.stage=="escaped"):return false
 if n.has("reload_until") and (not n.reload_until is float or not is_finite(n.reload_until) or n.reload_until<0. or n.reload_until>minf(end_time,n.seconds)+RELOAD_S):return false
 if n.has("sprint_at") or n.has("sprint_end"):
  if n.index>=visit_count(n) or n.stage not in ["carry","flee","escaped"]:return false
  if not n.get("sprint_at") is float or not n.get("sprint_end") is float:return false
  var carry_start:=_arrival(n)+phase_seconds(n,"approach")
  if not is_finite(n.sprint_at) or not is_finite(n.sprint_end) or n.sprint_at<carry_start+CONTACT_S or n.sprint_at>n.seconds or n.sprint_end<=n.sprint_at or n.sprint_end>minf(carry_start+_normal_duration(n,"carry"),n.sprint_at+ESCAPE_SPRINT):return false
 if n.has("dog_wait_visit") and (not n.dog_wait_visit is int or n.dog_wait_visit< -1 or n.dog_wait_visit>n.index):return false
 if n.has("dog_wait_at") and (not n.dog_wait_at is float or not is_finite(n.dog_wait_at) or n.dog_wait_at<0. or n.dog_wait_at>end_time+2.):return false
 if n.finished:return allow_end and n.seconds==end_time and n.index==visit_count(n) and n.stage=="end"
 if n.seconds>=end_time:return false
 if n.stage=="quiet":return n.seconds<_arrival(n)
 if not LENGTH.has(n.stage) or n.index>=visit_count(n) or n.seconds>=n.started+phase_seconds(n,n.stage):return false
 if n.started<_arrival(n) or n.started>_arrival(n)+phase_seconds(n,"approach")+phase_seconds(n,"carry"):return false
 if n.stage=="approach" and n.started!=_arrival(n):return false
 if n.stage=="carry" and n.started!=_arrival(n)+phase_seconds(n,"approach"):return false
 if n.stage=="escaped" and n.last!="loss":return false
 if n.stage=="flee":
  if n.last not in ["dogs","dogs_miss","bang","salt_hit","salt_miss"]:return false
  if n.schema==2 and (n.get("flee_leg") not in ["approach","carry"] or not n.get("flee_at") is float or not is_finite(n.flee_at) or n.flee_at<0.0 or n.flee_at>1.0):return false
 return true
