extends RefCounted

const ID="outcast"
const GARRISON=18
const ATTACK_SIZE=12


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
 var outer=inner+Vector2.ONE*(model.province_count*2400-60)
 for i in range(sites.size()):
  if (i/sides)%2==1 or sites[i].distance_to(model.spawn)<1050:continue
  var target=s.key(Vector2i(sites[i].clamp(inner,outer)/800))
  var road=s.logistics.nearest(sites[i],"frontier")
  if road<0:continue
  var point:Vector2=s.logistics.points[road]
  if point.distance_to(sites[i])>950 or model.flooded(Rect2(point-Vector2.ONE*110,Vector2.ONE*220)):continue
  var id="camp-%d"%i
  var capacity=rng.randi_range(CAMP_MIN,CAMP_MAX)
  var camp={"id":id,"position":point,"target":target,"capacity":capacity,"recruit_at":s.time+RECRUIT_DELAY+rng.randf_range(0,80)}
  border.camps[id]=camp
  for j in range(capacity):recruit(s,border,camp,j)
 if not border.camps.is_empty():s.event("Изгои расселились на нейтральном фронтире.")

static func recruit(s,border,camp,index:int):
 var spread=Vector2.from_angle(index*2.39996)*(19.0+sqrt(float(index))*12.0)
 var record=s.soldier(ID,"frontier-outcast",camp.position+spread)
 record["frontier_pack"]=true
 record["pack_home"]=record.position
 record["camp"]=camp.id
 border.militia.append(record)

static func advance_frontier(s):
 var border=s.territories.frontier
 if border.get("camps",{}).is_empty() or s.time<border.next_raid:return
 border.next_raid=s.time+s.rng.randf_range(RAID_DELAY_MIN,RAID_DELAY_MAX)
 var by_camp={}
 for record in border.militia:
  var id=record.get("camp","")
  if id=="":continue
  if not by_camp.has(id):by_camp[id]=[]
  by_camp[id].append(record)
 for camp in border.camps.values():
  if s.time<camp.recruit_at:continue
  camp.recruit_at=s.time+RECRUIT_DELAY
  var survivors=by_camp.get(camp.id,[]).size()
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
  for record in soldiers:
   border.militia.erase(record)
   for key in ["frontier_pack","pack_home","camp"]:record.erase(key)
  s.begin_assault(ID,"frontier",camp.target,soldiers,camp.position,route)
  return
