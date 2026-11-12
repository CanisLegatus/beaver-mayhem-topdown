extends RefCounted
# Pure persistent simulation. Scene lifetime never owns strategic truth.
const FACTIONS=["beaver","redneck","spacex"]
const BUILDINGS={"fort":{"cash":120,"wood":60,"time":120.0},"barracks":{"cash":100,"wood":35,"time":120.0},"workshop":{"cash":90,"wood":30,"time":100.0},"resource":{"cash":80,"wood":20,"time":90.0},"technology":{"cash":180,"wood":40,"time":180.0}}
const AGREEMENT_MIN={"Non-Aggression":0,"Trade":10,"Military Access":15,"Alliance":45,"Joint Operation":25}
const HOSTILE_THRESHOLD=-15
const COLORS={"beaver":Color("77b58a"),"redneck":Color("d59759"),"spacex":Color("72b7dc"),"neutral":Color("777e78")}
var seed_value=1
var time=0.0
var tick_interval=50.0
var accumulator=0.0
var serial=0
var capture_duration=75.0
var territories={}
var adjacency={}
var factions={}
var operations={}
var treaties={}
var reputation={"beaver":35,"redneck":-35,"spacex":-45}
var trust={"beaver":30,"redneck":0,"spacex":0}
var rewards={}
var news=[]
var intel={}
var achievements={}
var target={}
var contracts=preload("res://scripts/strategy/contracts.gd").new()
var rng=RandomNumberGenerator.new()
func setup(model):
 seed_value=model.world_seed;rng.seed=seed_value
 for f in FACTIONS:
  factions[f]={"cash":450.0,"wood":220.0,"industry":80.0,"tech":0,"research":0.0,"income":0.0,"expenses":0.0,"intent":"Growth","last_diplomacy":0.0}
 for cell in model.chunks:
  var owner="beaver" if cell.y>=11 else "redneck" if cell.x<8 else "spacex"
  if cell.y==0 or cell.x==0 or cell.x==15:owner="neutral"
  var id=key(cell)
  territories[id]={"id":id,"cell":cell,"district":model.investigation.district(cell),"owner":owner,"status":"Secure","garrison":6 if owner!="neutral" else 0,"militia":[],"buildings":{},"queue":[],"history":[],"resources":1+posmod(model.cell_seed(cell),3),"supplied":true,"capture":0.0,"claimant":"","control":Vector2(cell)*800+Vector2(400,440),"site":Vector2(cell)*800+Vector2(400,440),"buildable":false}
 var roads=preload("res://scripts/world/road_network.gd").new();roads.setup(model)
 for t in territories.values():
  var links=[]
  for node in roads.graph.get_point_connections(t.cell.y*16+t.cell.x):links.append(key(Vector2i(node%16,node/16)))
  adjacency[t.id]=links
 target={"id":"trump-unique","position":model.trump.position,"cell":model.trump.cell,"home":model.trump.position,"home_cell":model.trump.cell,"state":"At Residence","owner":territories[key(model.trump.cell)].owner,"escort":"","destination":"","last_move":0.0,"route":[],"route_index":0,"physical":false,"transport_hp":180.0}
 for t in territories.values():
  var base=Vector2(t.cell)*800
  for offset in [Vector2(400,440),Vector2(400,740),Vector2(760,440),Vector2(400,20)]:
   var p=base+offset;var clear=true
   for building in model.chunks[t.cell].buildings:
    if building.rect.grow(30).has_point(p):clear=false
   if clear:t.control=p;break
  for offset in [Vector2(400,440),Vector2(200,440),Vector2(600,440),Vector2(400,740),Vector2(400,250)]:
   var p=base+offset;var clear=true
   for building in model.chunks[t.cell].buildings:
    if Rect2(p-Vector2(90,40),Vector2(180,80)).intersects(building.rect.grow(18)):clear=false
   if clear:t.site=p;t.buildable=true;break
 event("The three factions established their territories.")
func key(cell:Vector2i)->String:return "%d,%d"%[cell.x,cell.y]
func place(id)->String:
 var t=territories[id]
 return "%s · lot %d/%d"%[t.district,t.cell.x+1,t.cell.y+1]
func neighbors(id):return adjacency.get(id,[])
func pair(a,b)->String:return a+":"+b if a<b else b+":"+a
func has_agreement(f,kind)->bool:
 var treaty=treaties.get(pair("player",f),{})
 return treaty.get("until",0.0)>time and kind in treaty.get("kinds",[treaty.get("kind","")])
func pact(a,b):return treaties.get(pair(a,b),{}).get("until",0.0)>time
func hostile(a,b)->bool:
 if a==b or a=="neutral" or b=="neutral":return false
 if a=="player" or b=="player":
  var f=b if a=="player" else a
  return reputation.get(f,0)<HOSTILE_THRESHOLD and not pact("player",f)
 return not pact(a,b)
func event(text):
 news.append({"time":time,"text":text})
 if news.size()>160:news.pop_front()
func observe(id):
 var t=territories[id]
 var known_garrison=t.garrison
 for o in operations.values():
  if o.target==id and o.status in ["Assaulting","Garrison"]:known_garrison+=o.defenders.size()
 intel[id]={"owner":t.owner,"status":t.status,"garrison":known_garrison,"buildings":t.buildings.duplicate(true),"time":time}
func reward(f,id,amount):
 if rewards.has(id):return
 rewards[id]=true;reputation[f]=clampi(reputation[f]+amount,-100,100);trust[f]=clampi(trust[f]+maxi(1,amount/2),0,100)
func aggression(f):
 if not factions.has(f):return
 reputation[f]=maxi(-100,reputation[f]-8);trust[f]=maxi(0,trust[f]-12)
 treaties.erase(pair("player",f))
func agreement(f,kind)->bool:
 var minimum=AGREEMENT_MIN
 if not minimum.has(kind) or reputation[f]<minimum[kind] or trust[f]<5:return false
 var previous=treaties.get(pair("player",f),{})
 var kinds=previous.get("kinds",[]) if previous.get("until",0.0)>time else []
 if kind not in kinds:kinds.append(kind)
 treaties[pair("player",f)]={"kind":kind,"kinds":kinds,"until":time+1800.0}
 if kind in ["Military Access","Alliance","Joint Operation"]:
  for id in territories:
   if territories[id].owner==f:observe(id)
 event("Player signed "+kind+" with "+f);return true
func level(t,building)->int:return int(t.buildings.get(building,{}).get("level",0))
func fort_strength(t)->float:
 var b=t.buildings.get("fort",{})
 return float(b.get("level",0))*float(b.get("hp",0))/100.0
func build(id,kind,f)->bool:
 if not territories.has(id) or not BUILDINGS.has(kind):return false
 var t=territories[id];var budget=factions[f];var cost=BUILDINGS[kind]
 if not t.buildable or t.owner!=f or not t.queue.is_empty() or level(t,kind)>=3 or budget.cash<cost.cash or budget.wood<cost.wood:return false
 budget.cash-=cost.cash;budget.wood-=cost.wood
 t.queue.append({"kind":kind,"remaining":cost.time})
 return true
func repair(id,f)->bool:
 var t=territories[id]
 if t.owner!=f or not t.buildings.has("fort") or t.buildings.fort.hp>=100 or factions[f].cash<40:return false
 factions[f].cash-=40;t.buildings.fort.hp=100;event(f+" repaired a fort at "+id);return true
func can_attack(f,id)->bool:
 if not territories.has(id) or not hostile(f,territories[id].owner):return false
 for n in neighbors(id):
  if territories[n].owner==f and territories[n].garrison>=4:return true
 return false
func order(f,id,size=6,paid=false)->String:
 if size<1 or size>12 or not can_attack(f,id):return ""
 for existing in operations.values():
  if existing.target==id and existing.status not in ["Completed","Failed","Cancelled"]:return ""
 var budget=factions[f]
 if budget.cash<size*14 or budget.wood<size*3:return ""
 var active=0
 for o in operations.values():
  if o.faction==f and o.status not in ["Completed","Failed","Cancelled"]:active+=1
 if active>=2:return ""
 var source=""
 for n in neighbors(id):
  if territories[n].owner==f and territories[n].garrison>=size:source=n;break
 if source=="":return ""
 budget.cash-=size*14;budget.wood-=size*3;territories[source].garrison-=size
 serial+=1;var oid="operation-%d"%serial
 var soldiers=[]
 for i in range(size):
  if not territories[source].militia.is_empty():soldiers.append(territories[source].militia.pop_back())
  else:soldiers.append({"id":oid+"-"+str(i),"hp":75,"kind":"lumberjack" if f!="spacex" else "engineer"})
 operations[oid]={"id":oid,"faction":f,"source":source,"target":id,"paid":paid,"cost":size*14,"status":"Preparing","remaining":50.0,"soldiers":soldiers,"defenders":[],"physical":false,"outcome":"","position":territories[source].control,"morale":1.0,"supply":1.0}
 event(f+" prepares an assault on "+id);return oid
func advance(dt):
 time+=dt;accumulator+=dt
 advance_transport(dt)
 if target.state=="Awaiting Transfer" and time-target.last_move>=120:
  target.state="At Residence";target.position=target.home;target.cell=target.home_cell;target.owner=territories[key(target.cell)].owner
  event("The Roadster returned: more woodland paperwork is required.")
 for t in territories.values():
  if not t.queue.is_empty():
   t.queue[0].remaining-=dt
   if t.queue[0].remaining<=0:
    var kind=t.queue.pop_front().kind
    t.buildings[kind]={"level":level(t,kind)+1,"hp":100.0}
    event(t.owner+" completed "+kind+" at "+place(t.id))
 for o in operations.values():
  if o.status in ["Completed","Failed","Cancelled","Garrison"]:continue
  o.remaining-=dt
  if o.status=="Preparing" and o.remaining<=0:o.status="Traveling";o.remaining=70.0
  elif o.status=="Traveling":
   if o.soldiers.is_empty():o.status="Failed";o.outcome="Army lost in transit";event(o.faction+" lost an army in transit");continue
   if not o.physical:
    for r in o.soldiers:r.erase("position")
   o.position=territories[o.source].control.lerp(territories[o.target].control,clampf(1-o.remaining/70.0,0,1))
   if o.remaining<=0:
    if territories[o.target].owner==o.faction:
     territories[o.target].garrison+=o.soldiers.size();territories[o.target].militia.append_array(o.soldiers);o.soldiers=[];o.status="Completed";o.outcome="Reinforced friendly territory";continue
    o.status="Assaulting";o.remaining=180.0
    var t=territories[o.target];t.status="Contested"
    for i in range(t.garrison):
     if not t.militia.is_empty():o.defenders.append(t.militia.pop_back())
     else:o.defenders.append({"id":o.id+"-def-"+str(i),"hp":75,"kind":"engineer" if t.owner=="spacex" else "lumberjack"})
    t.garrison=0;event(o.faction+" attacks "+place(o.target))
  elif o.status=="Assaulting" and not o.physical:
   for r in o.soldiers+o.defenders:
    if r.has("position"):r.position=r.position.move_toward(territories[o.target].control,dt*45)
   if o.soldiers.is_empty() or o.defenders.is_empty():finish(o)
   elif o.remaining<=0:
    var t=territories[o.target]
    var attack=o.soldiers.size()*(1+.12*factions[o.faction].tech)*o.supply
    var defense=o.defenders.size()*(1+fort_strength(t)*.4)*(1+.12*factions.get(t.owner,{"tech":0}).tech)
    if rng.randf()*(attack+defense)<attack:o.defenders.pop_back()
    else:o.soldiers.pop_back()
    if t.buildings.has("fort"):t.buildings.fort.hp=maxf(0,t.buildings.fort.hp-8)
    o.remaining=12.0
 while accumulator>=tick_interval:
  accumulator-=tick_interval;economic_tick()
func finish(o):
 var t=territories[o.target]
 if o.soldiers.is_empty():
  o.status="Failed";o.outcome="Defenders held";t.garrison=o.defenders.size();t.militia=o.defenders.duplicate(true)
 else:
  o.status="Completed";o.outcome="Territory captured";change_owner(t.id,o.faction);t.garrison=o.soldiers.size();t.militia=o.soldiers.duplicate(true)
  if o.paid:reward(o.faction,o.id,12)
 t.status="Recovering";t.history.append({"time":time,"operation":o.id,"outcome":o.outcome})
 o.soldiers.clear();o.defenders.clear()
 event(o.faction+": "+o.outcome+" at "+place(o.target))
func change_owner(id,f):
 var t=territories[id];t.owner=f;t.capture=0.0;t.claimant=""
 if target.cell==t.cell and target.state!="Escorted":target.owner=f;target.state="Captured"
func economic_tick():
 if operations.size()>100:
  for id in operations.keys():
   if operations[id].status in ["Completed","Failed","Cancelled"]:operations.erase(id)
   if operations.size()<=80:break
 for f in FACTIONS:
  var b=factions[f];var income=0.0;var expense=0.0;var wood=0.0;var labs=0
  for t in territories.values():
   if t.owner!=f:continue
   var connected=0
   for n in neighbors(t.id):
    if territories[n].owner==f:connected+=1
   t.supplied=connected>0
   income+=2.0+level(t,"workshop")*2.0+level(t,"resource")*2.0
   wood+=t.resources*.4+level(t,"resource")
   expense+=t.garrison*(.3 if f=="redneck" else .42 if f=="spacex" else .35)+fort_strength(t)*(1.0 if f=="beaver" else 1.5)
   labs+=level(t,"technology")
   if t.status=="Recovering":t.status="Secure"
   if t.status!="Contested" and t.garrison<6+level(t,"barracks")*2 and b.cash>70 and t.supplied:
    b.cash-=14;t.garrison+=1
  for o in operations.values():
   if o.faction==f and o.status not in ["Completed","Failed","Cancelled","Garrison"]:
    expense+=o.soldiers.size()*.7
    o.supply=1.0 if territories[o.source].owner==f and territories[o.source].supplied else .6
  if f=="beaver" and achievements.has("great-dam"):income+=10;wood+=20
  if target.owner==f and target.state=="Under Protection" and fort_strength(territories[key(target.cell)])>0:
   income+=15;expense+=6
  wood*=1.3 if f=="beaver" else 1.1 if f=="redneck" else .9
  b.income=income;b.expenses=expense;b.cash=clampf(b.cash+income-expense,0,10000);b.wood=minf(3000,b.wood+wood);b.industry=minf(1500,b.industry+income*(.16 if f=="redneck" else .12))
  if b.cash<=0:
   b.intent="Recovery"
   for t in territories.values():
    if t.owner==f and t.garrison>2:
     t.garrison-=1
     if not t.militia.is_empty():t.militia.pop_back()
  else:strategize(f)
  if labs>0 and b.tech<3:
   b.research+=labs*(1.35 if f=="spacex" else 1.0)
   if b.research>=30*(b.tech+1) and b.industry>=40:
    b.industry-=40;b.research=0;b.tech+=1;event(f+" reached technology "+str(b.tech))
  if b.tech==3:achievements["technology-"+f]=true
  if has_agreement(f,"Alliance"):
   for id in territories:
    if territories[id].owner==f:observe(id)
  if time-b.last_diplomacy>900 and b.expenses>b.income*.8:
   var other=FACTIONS[(FACTIONS.find(f)+1)%3]
   var engaged=false
   for o in operations.values():
    if o.status in ["Preparing","Traveling","Assaulting"] and pair(o.faction,territories[o.target].owner)==pair(f,other):engaged=true
   if not engaged:
    var threat=FACTIONS[(FACTIONS.find(f)+2)%3];var holdings=0
    for t in territories.values():
     if t.owner==threat:holdings+=1
    var kind="Alliance" if holdings>territories.size()*.42 else "Ceasefire"
    treaties[pair(f,other)]={"kind":kind,"until":time+(600 if kind=="Alliance" else 220)};b.last_diplomacy=time
    event(f+" and "+other+" signed "+kind)
 var allies=0
 for treaty_key in treaties:
  var treaty=treaties[treaty_key]
  if "player" in treaty_key.split(":") and "Alliance" in treaty.get("kinds",[treaty.kind]) and treaty.until>time:allies+=1
 if allies>=2:achievements["coalition"]=true
func route_ids(start,end)->Array:
 var queue=[start];var previous={start:""}
 while not queue.is_empty():
  var id=queue.pop_front()
  if id==end:break
  for n in neighbors(id):
   if not previous.has(n):previous[n]=id;queue.append(n)
 if not previous.has(end):return []
 var route=[];var cursor=end
 while cursor!="":route.push_front(cursor);cursor=previous[cursor]
 return route
func advance_transport(dt):
 if target.state!="In Transit" or target.get("physical",false):return
 var remaining=dt*90.0
 while remaining>0 and target.route_index<target.route.size():
  var point=Vector2(target.route[target.route_index]);var distance=target.position.distance_to(point)
  if distance<=remaining:
   target.position=point;remaining-=distance;target.route_index+=1
  else:target.position=target.position.move_toward(point,remaining);remaining=0
 target.cell=Vector2i(target.position/800)
 if target.route_index>=target.route.size():
  var t=territories[target.destination]
  target.owner=t.owner;target.state="Under Protection";target.last_move=time
  event(target.owner+" delivered Trump to "+t.id)
func transport_start()->String:
 var best="";var distance=INF
 for id in territories:
  if neighbors(id).is_empty():continue
  var point=Vector2(territories[id].cell)*800+Vector2(400,440)
  var d=target.position.distance_squared_to(point)
  if d<distance:distance=d;best=id
 return best
func transport(destination)->bool:
 if target.state in ["Escorted","In Transit"] or not territories.has(destination):return false
 var route=route_ids(transport_start(),destination)
 if route.size()<2:return false
 target.route=[]
 for id in route:
  if territories[id].owner!=target.owner:return false
  target.route.append(Vector2(territories[id].cell)*800+Vector2(400,440))
 target.route_index=0;target.state="In Transit";target.destination=destination;target.transport_hp=180.0;target.last_move=time
 event(target.owner+" begins a Trump convoy to "+destination);return true
func strategize(f):
 if target.owner==f and time-target.last_move>600 and target.state not in ["Escorted","In Transit"]:
  for t in territories.values():
   if t.owner==f and level(t,"fort")>0 and t.cell!=target.cell:
    if transport(t.id):break
 var b=factions[f];var best="";var score=-INF
 for id in territories:
  var t=territories[id]
  if not can_attack(f,id):continue
  var value=10+t.resources*2-t.garrison*1.5-fort_strength(t)*3
  if value>score:score=value;best=id
 if best!="" and b.cash>350 and score>0:
  b.intent="Territorial Assault";order(f,best,6);return
 b.intent="Defensive Consolidation" if b.cash<200 else "Economic Growth"
 var candidates=[]
 for t in territories.values():
  if t.owner==f and t.queue.is_empty():candidates.append(t.id)
 if not candidates.is_empty():
  var id=candidates[rng.randi_range(0,candidates.size()-1)]
  var kinds=BUILDINGS.keys();build(id,kinds[rng.randi_range(0,kinds.size()-1)],f)
func capture(id,f,dt,allowed)->bool:
 var t=territories[id]
 if not allowed or t.owner==f:t.capture=0.0;return false
 if t.claimant!=f:t.capture=0.0;t.claimant=f
 t.capture+=dt
 if t.capture<capture_duration:return false
 change_owner(id,f);t.garrison=2;t.status="Recovering";event(f+" secured "+id);reward(f,"capture-"+id,8);return true
func snapshot():
 return {"seed":seed_value,"time":time,"tick_interval":tick_interval,"capture_duration":capture_duration,"accumulator":accumulator,"serial":serial,"territories":territories.duplicate(true),"adjacency":adjacency.duplicate(true),"factions":factions.duplicate(true),"operations":operations.duplicate(true),"treaties":treaties.duplicate(true),"reputation":reputation.duplicate(true),"trust":trust.duplicate(true),"rewards":rewards.duplicate(true),"news":news.duplicate(true),"intel":intel.duplicate(true),"achievements":achievements.duplicate(true),"target":target.duplicate(true),"rng":rng.state,"contracts":contracts.accepted.duplicate(true),"contributions":contracts.contributions.duplicate(true)}
func restore(s):
 seed_value=s.seed;time=s.time;tick_interval=s.get("tick_interval",50.0);capture_duration=s.get("capture_duration",75.0);accumulator=s.accumulator;serial=s.serial
 adjacency=s.get("adjacency",{});territories=s.territories;factions=s.factions;operations=s.operations;treaties=s.treaties;reputation=s.reputation;trust=s.trust;rewards=s.rewards;news=s.news;intel=s.intel;achievements=s.achievements;target=s.target;rng.state=s.rng
 target.physical=false
 contracts.accepted=s.get("contracts",{});contracts.contributions=s.get("contributions",{})
 for o in operations.values():o.physical=false
func validate()->Array:
 var errors=[];var ids={}
 if territories.size()!=256:errors.append("world size")
 for t in territories.values():
  if t.get("militia",[]).size()>t.garrison:errors.append("garrison accounting")
  for soldier in t.get("militia",[]):
   if ids.has(soldier.id):errors.append("duplicate garrison soldier")
   ids[soldier.id]=true
   if soldier.hp<=0:errors.append("dead garrison soldier")
  if t.owner not in FACTIONS+["neutral"] or t.garrison<0:errors.append("territory invariant")
 for o in operations.values():
  if not territories.has(o.source) or not territories.has(o.target):errors.append("operation geography")
  if o.source!=o.target and o.target not in neighbors(o.source):errors.append("operation route")
  for soldier in o.soldiers+o.defenders:
   if ids.has(soldier.id):errors.append("duplicate soldier")
   ids[soldier.id]=true
   if soldier.hp<=0:errors.append("dead operation soldier")
 for b in factions.values():
  if b.cash<0 or b.wood<0:errors.append("negative resources")
 if target.get("id","")!="trump-unique" or not territories.has(key(target.cell)):errors.append("unique target")
 return errors

static func valid_soldier(r)->bool:
 return r is Dictionary and r.get("id") is String and r.get("hp") is int and r.hp>0 and r.hp<=1000000 and r.get("kind") in ["lumberjack","engineer","musk"]
static func valid_payload(s)->bool:
 if not s is Dictionary:return false
 for name in ["seed","serial","rng"]:
  if not s.get(name) is int:return false
 for name in ["time","accumulator","tick_interval","capture_duration"]:
  if (not s.get(name) is float and not s.get(name) is int) or not is_finite(float(s[name])):return false
 if s.tick_interval<=0 or s.capture_duration<=0 or s.accumulator<0:return false
 for name in ["territories","adjacency","factions","operations","treaties","reputation","trust","rewards","intel","achievements","target"]:
  if not s.get(name) is Dictionary:return false
 if not s.get("news") is Array or not s.get("time") is float or not is_finite(s.time) or s.time<0:return false
 if s.territories.size()!=256 or s.factions.size()!=3:return false
 for f in FACTIONS:
  if not s.factions.has(f) or not s.reputation.has(f) or not s.trust.has(f):return false
  var b=s.factions[f]
  if not b is Dictionary:return false
  for name in ["cash","wood","industry","tech","research","income","expenses","last_diplomacy"]:
   if not b.get(name) is float and not b.get(name) is int:return false
   if not is_finite(float(b[name])):return false
  if not b.get("intent") is String:return false
 for id in s.territories:
  var t=s.territories[id]
  if not t is Dictionary:return false
  for name in ["id","owner","status","claimant"]:
   if not t.get(name) is String:return false
  if t.id!=id or not t.get("cell") is Vector2i or not t.get("control") is Vector2:return false
  if not t.get("garrison") is int or not t.get("buildings") is Dictionary or not t.get("queue") is Array or not t.get("history") is Array or not t.get("militia") is Array:return false
  if not t.get("capture") is float or not t.get("resources") is int or not t.get("supplied") is bool:return false
  if not t.get("site") is Vector2 or not t.get("buildable") is bool:return false
  if t.cell.x<0 or t.cell.x>15 or t.cell.y<0 or t.cell.y>15 or id!="%d,%d"%[t.cell.x,t.cell.y]:return false
  for r in t.militia:
   if not valid_soldier(r):return false
  if not s.adjacency.get(id) is Array:return false
  for neighbor in s.adjacency[id]:
   if not s.territories.has(neighbor):return false
  for b in t.buildings.values():
   if not b is Dictionary or not b.get("level") is int or (not b.get("hp") is float and not b.get("hp") is int):return false
  for q in t.queue:
   if not q is Dictionary or not BUILDINGS.has(q.get("kind","")) or not q.get("remaining") is float:return false
 for o in s.operations.values():
  if not o is Dictionary:return false
  for name in ["id","faction","source","target","status","outcome"]:
   if not o.get(name) is String:return false
  if not o.get("soldiers") is Array or not o.get("defenders") is Array:return false
  if not o.get("position") is Vector2 or not o.get("remaining") is float:return false
  for r in o.soldiers+o.defenders:
   if not valid_soldier(r):return false
 if s.target.get("owner") not in FACTIONS+["neutral"] or not s.target.get("cell") is Vector2i or not s.target.get("position") is Vector2:return false
 if not s.target.get("route") is Array or not s.target.get("route_index") is int:return false
 if not s.target.get("home") is Vector2 or not s.target.get("home_cell") is Vector2i:return false
 if not s.target.get("state") is String or not s.target.get("destination") is String or not s.target.get("escort") is String:return false
 if not s.target.get("last_move") is float:return false
 if s.target.route_index<0 or s.target.route_index>s.target.route.size():return false
 if s.target.destination!="" and not s.territories.has(s.target.destination):return false
 for p in s.target.route:
  if not p is Vector2:return false
 for id in s.intel:
  var report=s.intel[id]
  if not s.territories.has(id) or not report is Dictionary:return false
  if not report.get("owner") is String or not report.get("status") is String or not report.get("garrison") is int or not report.get("buildings") is Dictionary or not report.get("time") is float:return false
 for n in s.news:
  if not n is Dictionary or not n.get("text") is String or not n.get("time") is float:return false
 for treaty in s.treaties.values():
  if not treaty is Dictionary or not treaty.get("until") is float or not treaty.get("kind") is String:return false
 return true
