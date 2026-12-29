extends RefCounted

const ID="outcast"
const GARRISON=18
const ATTACK_SIZE=12
const ELITE="outcast_leader"
const ELITE_RESPAWN=240.0


static func register(s):
 if not s.factions.has(ID):s.factions[ID]=s.FACTION_BUDGET.duplicate()
 if not s.reputation.has(ID):s.reputation[ID]=-75
 if not s.trust.has(ID):s.trust[ID]=0
 if not s.fear.has(ID):s.fear[ID]=0

static func establish(s,model):
 # New maps start with one complete stronghold. A legacy campaign keeps all
 # existing provinces and receives an Outcast force on a neutral frontier road.
 var location={}
 var value=-INF
 for t in s.territories.values():
  if t.id in ["frontier",s.key(model.trump.cell),s.key(model.tavern.cell),s.key(Vector2i(model.spawn/800))]:continue
  if not t.supplied or s.neighbors(t.id).is_empty():continue
  var contested_border=false
  for id in s.neighbors(t.id):
   if s.territories[id].owner!=t.owner:contested_border=true;break
  var score:float=t.control.distance_to(model.spawn)+(model.world_size() if contested_border else 0)
  if score>value:location=t;value=score
 if not location.is_empty():
  location.owner=ID
  location.garrison=GARRISON

static func introduce_legacy(s,model):
 if model==null:return
 var border=s.territories.frontier
 if border.militia.any(func(r):return r.get("faction","")==ID):return
 var point=Vector2(model.world_size()-400,3*800+440)
 if model.flooded(Rect2(point-Vector2.ONE*130,Vector2.ONE*260)):point.y=440
 for i in range(9):
  var record=s.soldier(ID,"frontier-outcast",point+Vector2((i%3-1)*42,(i/3-1)*42))
  record["frontier_pack"]=true
  record["pack_home"]=record.position
  border.militia.append(record)
 s.event("Изгои появились на нейтральном фронтире.")

const CAMP_MIN=5
const CAMP_MAX=14
const RAID_MIN=4
const RAID_MAX=12
const RAID_DELAY_MIN=130.0
const RAID_DELAY_MAX=230.0
const RECRUIT_DELAY=155.0

static func seed_frontier(s,model):
 var border=s.territories.frontier
 if border.has("camps"):return
 border["camps"]={}
 var rng=RandomNumberGenerator.new()
 rng.seed=s.seed_value*9127+1361
 border["next_raid"]=s.time+rng.randf_range(RAID_DELAY_MIN,RAID_DELAY_MAX)
 var sides=4 if model.province_offset>0 else 2
 var sites=model.frontier_sites()
 var inner=Vector2.ONE*(model.province_offset*800+30)
 var outer=inner+Vector2.ONE*(model.province_count*s.topology.province_span-60)
 for i in range(sites.size()):
  if (i/sides)%2==1 or sites[i].distance_to(model.spawn)<1050:continue
  var target=s.key(Vector2i(sites[i].clamp(inner,outer)/800))
  var road=s.logistics.nearest(sites[i],"frontier")
  if road<0:continue
  var point:Vector2=s.logistics.points[road]
  if point.distance_to(sites[i])>950 or model.flooded(Rect2(point-Vector2.ONE*110,Vector2.ONE*220)):continue
  var id="camp-%d"%i
  var capacity=rng.randi_range(CAMP_MIN,CAMP_MAX)
  var camp={"id":id,"position":point,"target":target,"capacity":capacity,"recruit_at":s.time+RECRUIT_DELAY+rng.randf_range(0,80),"elite_at":s.time+rng.randf_range(80,200)}
  border.camps[id]=camp
  for j in range(capacity):recruit(s,border,camp,j)
  if posmod(border.camps.size()+s.seed_value,4)==0:recruit_elite(s,border,camp)
 if not border.camps.is_empty():s.event("Изгои расселились на нейтральном фронтире.")

static func recruit(s,border,camp,index:int):
 var spread=Vector2.from_angle(index*2.39996)*(19.0+sqrt(float(index))*12.0)
 var record=s.soldier(ID,"frontier-outcast",camp.position+spread)
 record["frontier_pack"]=true
 record["pack_home"]=record.position
 record["camp"]=camp.id
 border.militia.append(record)

static func recruit_elite(s,border,camp):
 var record=s.soldier(ID,"mist-elite",camp.position)
 record.kind=ELITE
 record.hp=preload("res://scripts/balance.gd").ENEMIES[ELITE].hp
 place_elite(border,camp,record)
 camp["elite_at"]=s.time+ELITE_RESPAWN+s.rng.randf_range(0,100)

static func place_elite(border,camp,record):
 record["frontier_pack"]=true
 record["pack_home"]=camp.get("position",record.position)
 record["camp"]=camp.get("id","")
 record["elite_origin"]=record.camp
 border.militia.append(record)

static func adopt_legacy_elite(s):
 var record=s.leaders.records.get(ELITE,{})
 if record.is_empty():return
 s.leaders.records.erase(ELITE)
 if not record.alive:return
 for key in ["leader","alive","raid","raid_arrived","raid_retreat","registered_battle","route","route_index","travel_at"]:record.erase(key)
 record.physical=false
 var zone=s.territories[s.key(Vector2i(record.position/800))]
 if zone.owner==ID and zone.militia.size()<zone.garrison:
  zone.militia.append(record)
  return
 var border=s.territories.frontier
 var nearest={}
 var distance=INF
 for camp in border.get("camps",{}).values():
  var candidate=record.position.distance_squared_to(camp.position)
  if candidate>=distance:continue
  nearest=camp
  distance=candidate
 place_elite(border,nearest,record)
 if not nearest.is_empty():nearest["elite_at"]=s.time+ELITE_RESPAWN

static func advance_frontier(s):
 var border=s.territories.frontier
 if border.get("camps",{}).is_empty() or s.time<border.next_raid:return
 border.next_raid=s.time+s.rng.randf_range(RAID_DELAY_MIN,RAID_DELAY_MAX)
 var by_camp={}
 var elites={}
 var elite_count:=0
 var deployed={}
 var elite_cap=maxi(2,ceili(border.camps.size()/3.0))
 for operation in s.operations.values():
  if operation.source!="frontier" or operation.status not in ["Preparing","Traveling","Assaulting"]:continue
  infer_legacy_origin(border,operation)
  for record in operation.soldiers:
   if record.kind==ELITE:
    elites[record.get("elite_origin",record.id)]=true;elite_count+=1
   else:
    var origin:String=operation.get("camp_origin",record.get("camp",""))
    if origin!="":deployed[origin]=int(deployed.get(origin,0))+1
 for record in border.militia:
  if record.kind==ELITE:
   elites[record.get("elite_origin",record.id)]=true;elite_count+=1
  var id=record.get("camp","")
  if id=="":continue
  if not by_camp.has(id):by_camp[id]=[]
  by_camp[id].append(record)
 for camp in border.camps.values():
  var members=by_camp.get(camp.id,[])
  if not camp.has("elite_at"):camp["elite_at"]=s.time+float(posmod(camp.id.hash(),140))
  if s.time>=camp.elite_at and elite_count<elite_cap and not elites.has(camp.id):
   recruit_elite(s,border,camp)
   elites[camp.id]=true;elite_count+=1
  if s.time<camp.recruit_at:continue
  camp.recruit_at=s.time+RECRUIT_DELAY
  var survivors=members.filter(func(r):return r.kind!=ELITE).size()+int(deployed.get(camp.id,0))
  if survivors<camp.capacity:recruit(s,border,camp,survivors)
 var active=0
 var occupied={}
 for operation in s.operations.values():
  if operation.status not in ["Preparing","Traveling","Assaulting","Intercepting"]:continue
  occupied[operation.target]=true
  if operation.faction==ID:
   active+=1
   if operation.source=="frontier":return
 if active>=2:return
 var candidates=border.camps.values()
 var start=s.rng.randi_range(0,candidates.size()-1)
 for i in range(candidates.size()):
  var camp=candidates[(start+i)%candidates.size()]
  var roster=by_camp.get(camp.id,[])
  if roster.size()<RAID_MIN+1 or occupied.has(camp.target):continue
  if not s.hostile(ID,s.territories[camp.target].owner):continue
  var route=s.logistics.frontier_raid_route(camp.position,s.territories[camp.target].control,ID,camp.target)
  if route.is_empty():continue
  var size=s.rng.randi_range(RAID_MIN,mini(RAID_MAX,roster.size()-1))
  var soldiers=roster.slice(0,size)
  if not soldiers.any(func(r):return r.kind==ELITE) and s.rng.randf()<.55:
   for candidate in roster:
    if candidate.kind==ELITE:soldiers[-1]=candidate;break
  for record in soldiers:
   border.militia.erase(record)
   record.erase("frontier_pack")
   record["camp_slot"]=record.get("pack_home",camp.position)
   record.erase("patrol_goal")
  var oid:String=s.begin_assault(ID,"frontier",camp.target,soldiers,camp.position,route)
  var op:Dictionary=s.operations[oid]
  op["camp_origin"]=camp.id
  op["camp_phase"]="assemble"
  op["camp_deadline"]=s.time+45.0
  op["camp_start_size"]=soldiers.size()
  op.status="Preparing"
  op.remaining=45.0
  return

# Camp activity is local and uses persistent records, never a new ambient crowd.
static func patrol_goal(s,r)->Vector2:
 var camp:Dictionary=s.territories.frontier.get("camps",{}).get(r.get("camp",""),{})
 var home:Vector2=r.get("pack_home",r.position)
 if camp.is_empty():return home
 var goal:Vector2=r.get("patrol_goal",Vector2.INF)
 if goal.is_finite() and r.position.distance_to(goal)>28 and s.time<float(r.get("patrol_retry",0.0)):return goal
 var phase:int=int(r.get("patrol_phase",posmod(r.id.hash(),6)))
 var radius:float=80.0 if posmod(r.id.hash(),3)==0 else 170.0
 for i in range(6):
  var candidate:Vector2=camp.position+Vector2.from_angle((phase+i)*TAU/6.0+posmod(r.id.hash(),11)*.13)*radius
  if s.key(Vector2i(candidate/800))!="frontier":continue
  if s.exit_locator.is_valid():
   candidate=s.exit_locator.call(candidate)
   if not candidate.is_finite() or candidate.distance_to(camp.position)>radius+100:continue
  r["patrol_phase"]=phase+i+1
  r["patrol_goal"]=candidate
  r["patrol_retry"]=s.time+12.0
  return candidate
 return home

static func advance_patrols(s,dt):
 if not s.simulates_province("frontier"):return
 for r in s.territories.frontier.militia:
  if not r.get("frontier_pack",false) or r.get("physical",false) or not s.simulates_position(r.position):continue
  var goal:=patrol_goal(s,r)
  # Local abstract movement is bounded; physical bodies use normal navigation.
  var next:Vector2=r.position.move_toward(goal,dt*40.0)
  if s.exit_locator.is_valid():
   var checked:Vector2=s.exit_locator.call(next)
   if not checked.is_finite() or checked.distance_to(next)>3.0:r.erase("patrol_goal");continue
  r.position=next

static func camp_hostile(s,r,player_pos:Vector2)->bool:
 if not r.get("frontier_pack",false) or r.get("faction","")!=ID:return false
 var camp:Dictionary=s.territories.frontier.get("camps",{}).get(r.get("camp",""),{})
 if camp.is_empty():return false
 var retaliation:bool=camp.get("alert_until",0.0)>s.time
 if s.pact("player",ID) and not retaliation:return false
 return s.key(Vector2i(player_pos/800))=="frontier" and player_pos.distance_to(camp.position)<(450.0 if retaliation else 300.0)

static func mark_attack(s,r):
 if not r.get("frontier_pack",false) or r.get("faction","")!=ID:return
 var camp:Dictionary=s.territories.frontier.get("camps",{}).get(r.get("camp",""),{})
 if not camp.is_empty():camp["alert_until"]=s.time+30.0

static func advance_assembly(s,o,dt):
 var camp:Dictionary=s.territories.frontier.get("camps",{}).get(o.get("camp_origin",""),{})
 if camp.is_empty():o.status="Traveling";o.erase("camp_phase");return
 if o.soldiers.is_empty():o.status="Failed";o.outcome="Camp lost";o.erase("camp_phase");return
 var ready:=true
 for r in o.soldiers:
  if not r.get("physical",false):
   r.position=r.position.move_toward(camp.position,dt*65.0)
  if r.position.distance_to(camp.position)>95.0:ready=false
 if ready:
  o.status="Traveling";o.remaining=50.0;o.erase("camp_phase")
 elif s.time>=o.camp_deadline:
  restore_home(s,o,"Assembly cancelled")

static func restore_home(s,o,result:String):
 var border:Dictionary=s.territories.frontier
 var camp:Dictionary=border.get("camps",{}).get(o.get("camp_origin",""),{})
 for r in o.soldiers:
  r["frontier_pack"]=true
  r["camp"]=o.get("camp_origin",r.get("camp",""))
  r["pack_home"]=r.get("camp_slot",camp.get("position",r.position))
  for k in ["walk_path","walk_goal","walk_index","camp_slot","patrol_goal","camp_return_index"]:r.erase(k)
  border.militia.append(r)
 o.soldiers=[];o.status="Completed" if result=="Territory captured" else "Failed";o.outcome=result
 o.erase("camp_phase")

static func start_return(s,o,result:String):
 if o.soldiers.is_empty():return
 o["camp_result"]=result
 o["camp_phase"]="return"
 o["camp_return_path"]=o.route.duplicate()
 o.camp_return_path.reverse()
 o.camp_return_path.append(s.territories.frontier.camps[o.camp_origin].position)
 o["camp_return_index"]=0
 o.status="Traveling"
 o.erase("far_march");o.erase("far_battle")
 for r in o.soldiers:
  r["camp_return_index"]=0
  for k in ["walk_path","walk_goal","walk_index"]:r.erase(k)

static func return_goal(o,r)->Vector2:
 var route:Array=o.get("camp_return_path",[])
 if route.is_empty():return r.position
 var i:int=int(r.get("camp_return_index",0))
 while i<route.size()-1 and r.position.distance_to(Vector2(route[i]))<90:i+=1
 r["camp_return_index"]=i
 return Vector2(route[mini(i,route.size()-1)])

static func advance_return(s,o,dt):
 if o.soldiers.is_empty():o.status="Failed";o.outcome="Retreat lost";o.erase("camp_phase");return
 var home:Vector2=o.camp_return_path[-1]
 var ready:=true
 for r in o.soldiers:
  var goal:=return_goal(o,r)
  if not r.get("physical",false):
   r.position=r.position.move_toward(goal,dt*85.0)
  if r.position.distance_to(home)>100.0:ready=false
 o.position=o.soldiers[0].position
 if ready:restore_home(s,o,str(o.camp_result))

static func infer_legacy_origin(border,o):
 # Legacy operations erased the camp identifier. Only accept an exact
 # nearby road origin; never invent a camp or teleport saved soldiers.
 if o.has("camp_origin") or o.source!="frontier" or o.faction!=ID or o.get("route",[]).is_empty():return
 for candidate in border.get("camps",{}).values():
  if Vector2(o.route[0]).distance_to(candidate.position)<100.0:
   o["camp_origin"]=candidate.id
   o["camp_start_size"]=o.soldiers.size()
   return

static func migrate_camps(s):
 var border:Dictionary=s.territories.frontier
 for r in border.militia:
  if r.get("frontier_pack",false) and r.kind in ["outcast",ELITE]:r["faction"]=ID
 for o in s.operations.values():
  if o.status in ["Preparing","Traveling","Assaulting"]:infer_legacy_origin(border,o)

static func maybe_retreat(s,o)->bool:
 if o.status!="Assaulting" or not o.has("camp_origin") or o.soldiers.is_empty():return false
 var initial:int=int(o.get("camp_start_size",0))
 if initial<4 or o.soldiers.size()>maxi(1,floori(initial*.4)) or o.defenders.size()<o.soldiers.size()*2:return false
 var t:Dictionary=s.territories[o.target]
 s.battles.end(o.id)
 t.militia.append_array(o.defenders)
 t.garrison=t.militia.size()
 o.defenders.clear()
 s.clear_defense(t)
 t.status="Recovering"
 t.history.append({"time":s.time,"operation":o.id,"outcome":"Raid repelled"})
 start_return(s,o,"Raid repelled")
 return true
