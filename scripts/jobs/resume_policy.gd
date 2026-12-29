extends RefCounted
## Pure, bounded validation of unfinished side shifts. Never touch the wallet
## or any surrounding save data. A retired format is not a damaged campaign.
const Survey=preload("res://scripts/jobs/survey_shift.gd")
const Picker=preload("res://scripts/jobs/picker_shift.gd")
const Match=preload("res://scripts/jobs/postal_match.gd")
const Radio=preload("res://scripts/jobs/radio_model.gd")
const GuardNight=preload("res://scripts/jobs/guard_night.gd")

static func accepts(id:String,s:Dictionary)->bool:
 if not _int(s.get("n"),0,9999) or not _int(s.get("errors")):return false
 if not s.get("done") is bool or s.done or not _text(s.get("note"),512):return false
 match id:
  "picker":return _picker(s)
  "sorter":return _sorter(s)
  "saw":return _saw(s)
  "dispatch":return _dispatch(s)
  "fish":return _fish(s)
  "baker":return _baker(s)
  "surveyor":return _surveyor(s)
  "cleaner":return _cleaner(s)
  "farmer":return _farmer(s)
  "plumber":return _plumber(s)
  "radio":return _radio(s)
  "electrician":return _electrician(s)
 return false

static func _int(v:Variant,lo:int=0,hi:int=1_000_000_000)->bool:
 return v is int and v>=lo and v<=hi

static func _real(v:Variant,lo:float=0.,hi:float=1.e9)->bool:
 return (v is float or v is int) and is_finite(float(v)) and v>=lo and v<=hi

static func _text(v:Variant,n:int)->bool:
 return v is String and v.length()<=n

static func _array(a:Variant,lo:int,hi:int)->bool:
 return a is Array and a.size()>=lo and a.size()<=hi

static func _ints(a:Variant,lo_count:int,hi_count:int,lo:int,hi:int,unique:bool=false)->bool:
 if not _array(a,lo_count,hi_count):return false
 var seen={}
 for v in a:
  if not _int(v,lo,hi) or (unique and v in seen):return false
  if unique:seen[v]=true
 return true

static func _flags(a:Variant,n:int)->bool:
 if not _array(a,n,n):return false
 for v in a:
  if not v is bool:return false
 return true

static func _picker(s:Dictionary)->bool:return Picker.valid(s)

static func _saw(s:Dictionary)->bool:
 if not _ints(s.get("deck"),6,6,2,10) or not _int(s.get("log"),0,2):return false
 if not _ints(s.get("lengths"),3,3,0,12) or not _array(s.get("cut"),0,5):return false
 var deck:Array=s.deck.duplicate()
 deck.sort()
 for i in 3:
  if deck[i]+deck[5-i]!=12:return false
 var used=[]
 var lengths=[12,12,12]
 for pair in s.cut:
  if not _array(pair,2,2) or not _int(pair[0],0,2) or not _int(pair[1],0,5) or pair[1] in used:return false
  used.append(pair[1])
  lengths[pair[0]]-=s.deck[pair[1]]
 return lengths==s.lengths

static func _baker(s:Dictionary)->bool:return preload("res://scripts/jobs/bakery_shift.gd").valid(s)

static func _surveyor(s:Dictionary)->bool:return Survey.valid(s)

static func _cleaner(s:Dictionary)->bool:return preload("res://scripts/jobs/clean_shift.gd").valid(s)

static func _farmer(s:Dictionary)->bool:return preload("res://scripts/jobs/farm_shift.gd").valid(s)

static func _plumber(s:Dictionary)->bool:
 if not _int(s.get("source"),0,15) or s.source%4!=0 or not _int(s.get("sink"),0,15) or s.sink%4!=3:return false
 if not _ints(s.get("rot"),16,16,0,3) or not _ints(s.get("proof"),16,16,-1,3):return false
 if not _array(s.get("masks"),16,16) or not s.masks.all(func(v):return v is int and v in [3,5]):return false
 if not s.get("preview") is Dictionary:return false
 if s.preview.is_empty():return true
 return s.preview.get("ok") is bool and s.preview.get("outlet") is bool and _ints(s.preview.get("wet"),0,16,0,15,true) and _ints(s.preview.get("leaks"),0,16,0,15,true)

static func _electrician(s:Dictionary)->bool:
 if not _int(s.get("focus"),0,5) or not _flags(s.get("tripped"),3):return false
 if not _ints(s.get("assigned"),6,6,-1,2) or not _ints(s.get("capacity"),3,3,4,14):return false
 if not _ints(s.get("watts"),6,6,2,7) or not _ints(s.get("solution"),6,6,0,2):return false
 if not _array(s.get("allowed"),6,6):return false
 var authored=[0,0,0]
 for i in 6:
  var mask=s.allowed[i]
  if not mask is int or mask not in [3,5,6]:return false
  if not mask&(1<<s.solution[i]):return false
  if s.assigned[i]>=0 and not mask&(1<<s.assigned[i]):return false
  authored[s.solution[i]]+=s.watts[i]
 return authored==s.capacity

static func _fish(s:Dictionary)->bool:
 if not _int(s.get("fish_format"),1,1) or not _int(s.get("fish"),0,2):return false
 if not _int(s.get("species"),0,2) or not _int(s.get("level"),0,2):return false
 if s.species!=(s.n+s.fish)%3 or s.level!=s.n%3:return false
 if not _text(s.get("phase"),12) or s.phase not in ["idle","wait","bite","hook"] or not _text(s.get("fight"),12) or s.fight not in ["neutral","reel","release"]:return false
 if not _text(s.get("event"),12) or s.event not in ["","miss","snap","cast","reel","nibble","bite","warning","run","strain","hook","payout","land"]:return false
 for field in ["bait","depth","beat"]:
  if not _int(s.get(field),-1,2):return false
 if not _int(s.get("cast")) or not _int(s.get("event_no")) or not _int(s.get("alarm"),0,2):return false
 if not _ints(s.get("lures"),s.fish,s.fish,0,2):return false
 for i in s.fish:
  if s.lures[i]!=(s.n+i)%3:return false
 if not _real(s.get("time")) or not _real(s.get("clock"),s.time):return false
 for field in ["force","profile","distance","strain","risk","slack","fatigue","window","bite_at","sway","weight"]:
  if not _real(s.get(field),0.,20.):return false
 if s.cast>0 and not _int(s.get("qualify"),0,2):return false
 if s.phase=="idle":return s.distance==0.
 if s.bait<0 or s.depth<0 or s.cast<1:return false
 if s.phase=="wait":return s.time<s.bite_at and s.bite_at>=1.
 if not _int(s.get("qualify"),1,2) or s.window<1.:return false
 if s.phase=="bite":return s.time<=s.window
 return s.distance>=.75 and s.distance<19.4 and s.time<=46.

static func _radio(s:Dictionary)->bool:
 if not _int(s.get("radio_format"),1,1) or not _int(s.get("level"),0,2) or s.level!=s.n%3 or not _int(s.get("dial"),0,Radio.TUNE_MAX):return false
 if not s.get("narrow") is bool or not s.get("monitor") is bool:return false
 if not _real(s.get("clock")) or not _real(s.get("record"),0.,Radio.LENGTH+.1) or not _real(s.get("noise_loss"),0.,.68):return false
 var count=3+s.level
 if not _array(s.get("carriers"),count,count) or not _int(s.get("goal"),0,4):return false
 if not _int(s.get("capture"),-1,count-1) or not _int(s.get("tape"),-1,count-1) or not _ints(s.get("entry"),0,3,0,1):return false
 if s.tape==-1 and not s.entry.is_empty():return false
 var code=[]
 var prev=0.0
 for row in s.carriers:
  if not row is Dictionary or not _int(row.get("code"),0,4) or row.code in code:return false
  if not _real(row.get("hz"),prev+.01,52.) or not _real(row.get("gain"),.6,1.) or not _real(row.get("phase"),0.,TAU):return false
  if not _ints(row.get("data"),3,3,0,1):return false
  prev=row.hz;code.append(row.code)
 return s.goal in code

static func _postal_board(v:Variant)->bool:return _ints(v,Match.N,Match.N,0,3)

static func _adjacent(a:int,b:int)->bool:
 return absi(a%Match.W-b%Match.W)+absi(int(a/Match.W)-int(b/Match.W))==1

static func _postal_pair(a:Variant)->bool:
 return _ints(a,2,2,0,Match.N-1) and _adjacent(a[0],a[1])

static func _postal_snapshot(d:Variant,limit:int)->bool:
 if not d is Dictionary or not _postal_board(d.get("board")):return false
 if not _int(d.get("seed"),1,2147483646) or not _int(d.get("moves"),0,limit):return false
 var count=(limit-d.moves)*Match.WAVES*Match.N
 return _ints(d.get("sent"),4,4,0,count) and d.sent[0]+d.sent[1]+d.sent[2]+d.sent[3]<=count and _int(d.get("points"),0,count*89) and _int(d.get("best"),0,Match.WAVES) and _int(d.get("mixes"),0,limit-d.moves)

static func _sorter(s:Dictionary)->bool:
 if not _int(s.get("yard_revision"),2,2) or not _int(s.get("limit"),8,Match.LIMIT):return false
 var limit:int=s.limit
 if not _int(s.get("par"),4,Match.LIMIT) or limit!=clampi(s.par+4,8,Match.LIMIT):return false
 if not _ints(s.get("quota"),4,4,6,9) or s.quota.count(9)!=1 or s.quota.count(6)!=3:return false
 if not _postal_snapshot(s,limit) or not _postal_snapshot(s.get("initial"),limit) or s.initial.moves!=limit:return false
 if not _int(s.get("selected"),-1,Match.N-1) or not _int(s.get("hints")) or not _int(s.get("undo_left"),0,1):return false
 if not _array(s.get("hint"),0,2) or (not s.hint.is_empty() and not _postal_pair(s.hint)):return false
 if not s.get("undo") is Dictionary:return false
 if not s.undo.is_empty() and (not _postal_snapshot(s.undo,limit) or s.undo.moves!=s.moves+1):return false
 if not _real(s.get("time"),0.,.28) or not _array(s.get("fx"),0,Match.WAVES+1):return false
 for fx in s.fx:
  if not fx is Dictionary or not _postal_board(fx.get("before")) or not _real(fx.get("duration"),.11,.29):return false
  if not _text(fx.get("phase"),6):return false
  if fx.phase in ["swap","bounce"]:
   if not _int(fx.get("a"),0,Match.N-1) or not _int(fx.get("b"),0,Match.N-1) or not _adjacent(fx.a,fx.b):return false
  elif fx.phase=="drop":
   if not _int(fx.get("chain"),1,Match.WAVES) or not _ints(fx.get("burst"),3,Match.N,0,Match.N-1,true):return false
   if not _ints(fx.get("fall"),Match.N,Match.N,0,Match.H) or not _postal_board(fx.get("after")):return false
  else:return false
 return true

static func _rail_state(s:Variant)->bool:
 if not s is Dictionary or not _array(s.get("queues"),2,2) or not _ints(s.get("history"),0,8,102,109,true):return false
 var total:int=s.history.size()
 if not _int(s.get("side"),-1,1) or not _int(s.get("minute"),0,50) or not _int(s.get("lateness"),0,400):return false
 if not _int(s.get("late_count"),0,total) or not _int(s.get("errors"),0,total*4) or not s.get("loop_free") is bool:return false
 if not _int(s.get("best"),0,total) or not _int(s.get("streak"),0,s.best):return false
 if (total==0 and s.side!=-1) or (total>0 and s.side!=s.history.back()%2):return false
 var seen:Array=s.history.duplicate()
 for side in 2:
  var q=s.queues[side]
  if not _array(q,0,4):return false
  var previous=0
  for train in q:
   if not _array(train,4,4) or not _int(train[0],102,109) or train[0]%2!=side:return false
   if train[0] in seen or train[0]<=previous:return false
   if not _int(train[1],1,4) or not _int(train[2],train[1],53) or not _int(train[3],0,11):return false
   seen.append(train[0]);previous=train[0]
 if seen.size()!=8 or not _array(s.get("movement"),0,3):return false
 if not s.movement.is_empty():
  if s.movement.size()!=3 or not _int(s.movement[0],0,1) or s.movement[0]!=s.side or not _int(s.movement[1],1,4) or not _int(s.movement[2],102,109) or s.movement[2]!=s.history.back():return false
 return true

static func _dispatch(s:Dictionary)->bool:
 if not _int(s.get("yard_revision"),2,2) or not _rail_state(s) or not _int(s.get("par"),8,50) or not s.get("helped") is bool:return false
 if not _ints(s.get("proof"),8,8,0,3) or not _array(s.get("undo"),s.history.size(),s.history.size()):return false
 for i in s.undo.size():
  if not _rail_state(s.undo[i]) or s.undo[i].history!=s.history.slice(0,i):return false
 return true

## Guard the four specialist validators' assumptions. This code never fixes a
## corrupt save in place or replaces their address, inventory, and rule checks.
static func preflight(id:String,s:Dictionary)->bool:
 match id:
  "courier":return _courier(s)
  "clerk":return _clerk(s)
  "loader":return _loader(s)
  "guard":return _guard(s)
 return false

static func _courier(s:Dictionary)->bool:
 var version=s.get("version",1)
 if not _int(version,1,2) or not _array(s.get("orders"),2,4):return false
 var count:int=s.orders.size()
 if not _int(s.get("target"),0,count-1):return false
 if version==1 and count!=2:return false
 if version==2 and not s.has_all(["intro","on_time","bonus"]):return false
 var intro=s.get("intro",true)
 if not intro is bool or (intro and count!=2) or (version==1 and not intro):return false
 var on_time=s.get("on_time",0)
 var bonus=s.get("bonus",0)
 if not _int(on_time,0,count) or not _int(bonus,0,10*on_time):return false
 var signatures=[]
 var sites=[]
 var bonuses=[]
 var delivered_count=0
 var priorities=[0,0,0]
 for o in s.orders:
  if not o is Dictionary or not _text(o.get("site"),128) or o.site.is_empty() or not o.get("delivered") is bool:return false
  if not _int(o.get("person"),0,5) or not _int(o.get("cargo"),0,5) or not _real(o.get("deadline")):return false
  var a=o.get("address")
  if not _array(a,4,4) or not _text(a[0],64) or not _text(a[1],64) or not a[2] is Vector2 or not a[2].is_finite() or not a[3] is Vector2i:return false
  if a in signatures or (o.site!="lost" and o.site in sites) or (o.site=="lost" and o.delivered):return false
  signatures.append(a);sites.append(o.site)
  if not o.get("rerouted",false) is bool:return false
  if version==2 and not o.has_all(["priority","late_fee","bonus"]):return false
  var priority=o.get("priority",0)
  var fee=o.get("late_fee",16)
  var premium=o.get("bonus",0)
  if not _int(priority,0,2) or not _int(fee,0,16) or not _int(premium,0,10):return false
  if intro:
   if premium!=0 or fee!=16:return false
  elif premium!=[10,5,3][priority] or fee!=[14,8,4][priority]:return false
  priorities[priority]+=1
  if o.delivered:
   delivered_count+=1
   bonuses.append(premium)
 if not intro and priorities!=[1,1,count-2]:return false
 if s.orders[s.target].delivered or on_time>delivered_count:return false
 # At most four deliveries. Bonus must be achievable by exactly the
 # reported on-time subset; legacy two-stop jobs never accrue bonuses.
 for mask in 1<<bonuses.size():
  var earned=0
  var num=0
  for i in bonuses.size():
   if mask&(1<<i):
    earned+=bonuses[i];num+=1
  if earned==bonus and num==on_time:return true
 return false

static func _clerk(s:Dictionary)->bool:
 if not _int(s.get("schema"),3,3) or not _int(s.get("n"),0,9999):return false
 if not _text(s.get("area"),8) or s.area not in ["floor","dock","equip"]:return false
 if not _text(s.get("phase"),8) or s.phase not in ["stock","scan","cash","failed"]:return false
 if not _int(s.get("active"),0,5) or not _int(s.get("sku"),0,2) or not _int(s.get("hand"),-1,2):return false
 if not _int(s.get("promotion"),0,2) or s.promotion!=s.n%3:return false
 if not _int(s.get("served"),0,6) or not _int(s.get("waiting"),3,6) or not _int(s.get("turn")):return false
 if not _array(s.get("orders"),6,6) or not _flags(s.get("card"),6):return false
 for basket in s.orders:
  if not _ints(basket,2,3,0,2):return false
 if not _ints(s.get("queue"),0,3,0,s.waiting-1,true) or not _ints(s.get("lost"),0,5,0,s.waiting-1,true) or not _ints(s.get("held"),0,6,0,s.waiting-1,true):return false
 if s.queue.size()+s.lost.size()+s.served!=s.waiting or s.queue.any(func(j):return j in s.lost):return false
 if not _ints(s.get("mood"),6,6,0,25):return false
 if not s.get("coached") is bool or not _text(s.get("reason"),512) or not _text(s.get("notice"),512):return false
 var extra=s.get("walkin",-1)
 if not _int(extra,-1,2) or not _int(s.get("walkin_sales",0),0,100):return false
 if not _int(s.get("till"),0,17*3*s.served+17*s.get("walkin_sales",0)) or not _int(s.get("total"),0,51) or not _int(s.get("cash"),0,70) or not _int(s.get("change"),0,99):return false
 if not _int(s.get("errors"),0,12) or not _int(s.get("mistakes"),0,1):return false
 if not _ints(s.get("belt"),0,3,0,2) or not _ints(s.get("scanned"),0,s.belt.size(),0,s.belt.size()-1,true):return false
 if s.phase=="failed":return extra==-1 and s.lost.size()>=3
 if s.active not in s.queue or s.lost.size()>=3:return false
 if s.phase=="stock":return extra==-1 and s.belt.is_empty() and s.total==0 and s.cash==0 and s.change==0
 return s.area=="floor" and s.hand<0 and s.belt==([extra] if extra>=0 else s.orders[s.active])

static func _loader(s:Dictionary)->bool:
 if not _int(s.get("steps")) or not _int(s.get("pushes",0),0,s.steps) or not _int(s.get("level",-1),-1,23):return false
 if not _array(s.get("undo"),0,mini(192,s.steps)) or not _array(s.get("walls"),0,42):return false
 if not _array(s.get("boxes"),2,4) or not _array(s.get("goals"),s.boxes.size(),s.boxes.size()):return false
 if not _crate_cell(s.get("hero")) or not _text(s.get("note",""),512):return false
 if not _crate_cells(s.walls) or not _crate_cells(s.goals) or not _crate_cells(s.boxes):return false
 for move in s.undo:
  if not _array(move,2,3) or not _crate_cell(move[0]) or not _array(move[1],s.boxes.size(),s.boxes.size()) or not _crate_cells(move[1]):return false
  if move.size()==3 and not _int(move[2],0,s.steps):return false
 return true

static func _crate_cell(v:Variant)->bool:return v is Vector2i and Rect2i(0,0,7,6).has_point(v)
static func _crate_cells(a:Array)->bool:
 var seen={}
 for v in a:
  if not _crate_cell(v) or v in seen:return false
  seen[v]=true
 return true

static func _guard(s:Dictionary)->bool:
 if not _int(s.get("version"),1,1) or not _int(s.get("variant"),0,9999) or not _int(s.get("moves")):return false
 if not _array(s.get("undo"),0,mini(96,s.moves)):return false
 for entry in s.undo:
  if not entry is Dictionary or not _int(entry.get("moves"),0,s.moves):return false
 # Keep the optional card-complete daytime board; only the morning pays.
 if not s.get("night") is Dictionary:return false
 var n:Dictionary=s.night
 return _int(n.get("schema"),1,2) and (n.schema==1 or _array(n.get("raids"),0,GuardNight.MAX_VISITS)) and _int(n.get("seed"),0,9999) and _text(n.get("stage"),12) and _text(n.get("last"),12)
