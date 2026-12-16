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
 var elite_cap=maxi(2,ceili(border.camps.size()/3.0))
 for operation in s.operations.values():
  if operation.source!="frontier" or operation.status not in ["Preparing","Traveling","Assaulting"]:continue
  for record in operation.soldiers:
   if record.kind==ELITE:elites[record.get("elite_origin",record.id)]=true
 for record in border.militia:
  if record.kind==ELITE:elites[record.get("elite_origin",record.id)]=true
  var id=record.get("camp","")
  if id=="":continue
  if not by_camp.has(id):by_camp[id]=[]
  by_camp[id].append(record)
 for camp in border.camps.values():
  var members=by_camp.get(camp.id,[])
  var has_elite=members.any(func(r):return r.kind==ELITE)
  if not camp.has("elite_at"):camp["elite_at"]=s.time+float(posmod(camp.id.hash(),140))
  if s.time>=camp.elite_at and elites.size()<elite_cap and not elites.has(camp.id):
   recruit_elite(s,border,camp)
   elites[camp.id]=true
  if s.time<camp.recruit_at:continue
  camp.recruit_at=s.time+RECRUIT_DELAY
  var survivors=members.size()-int(has_elite)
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
  var route=s.logistics.route(camp.position,s.territories[camp.target].control,ID,camp.target)
  if route.is_empty():continue
  var size=s.rng.randi_range(RAID_MIN,mini(RAID_MAX,roster.size()-1))
  var soldiers=roster.slice(0,size)
  if not soldiers.any(func(r):return r.kind==ELITE) and s.rng.randf()<.55:
   for candidate in roster:
    if candidate.kind==ELITE:soldiers[-1]=candidate;break
  for record in soldiers:
   border.militia.erase(record)
   for key in ["frontier_pack","pack_home","camp"]:record.erase(key)
  s.begin_assault(ID,"frontier",camp.target,soldiers,camp.position,route)
  return
