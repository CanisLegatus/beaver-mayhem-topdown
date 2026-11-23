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
