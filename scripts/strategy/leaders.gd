extends RefCounted
const SPECS={"musk":{"faction":"spacex","hp":190,"kind":"musk"},"elder":{"faction":"beaver","hp":850,"kind":"elder"},"raskolnikov":{"faction":"redneck","hp":750,"kind":"raskolnikov"}}
var state_ref
var records={}
func setup(s):state_ref=weakref(s)
func bootstrap():
 var s=state_ref.get_ref()
 # Move the original Musk record, preserving his ID, wounds and ability counters.
 var original={}
 for t in s.territories.values():
  for r in t.militia.duplicate():
   if r.kind=="musk":
    if original.is_empty():original=r
    t.militia.erase(r)
 for o in s.operations.values():
  for roster in [o.soldiers,o.defenders]:
   for r in roster.duplicate():
    if r.kind=="musk":
     if original.is_empty():original=r
     roster.erase(r)
 for r in s.target.guards.duplicate():
  if r.kind=="musk":
   if original.is_empty():original=r
   s.target.guards.erase(r)
 for v in s.fleet.vehicles.values():
  if not original.is_empty():v.passengers.erase(original.id)
 for name in SPECS:
  if records.has(name):records[name].physical=false;records[name]["leader"]=true;continue
  var spec=SPECS[name];var home={}
  for t in s.territories.values():
   if t.owner==spec.faction:home=t;break
  if home.is_empty():continue
  var record=original if name=="musk" and not original.is_empty() else {"id":"leader-"+name,"kind":spec.kind,"faction":spec.faction,"hp":spec.hp,"position":home.control+Vector2(0,50),"cooldowns":{},"waves":0}
  record["faction"]=spec.faction
  record["leader"]=true
  record["alive"]=not (name=="musk" and s.achievements.has("musk-killed"));record["physical"]=false;record["aboard"]=false;record["travel_at"]=s.time+90;record["route"]=[];record["route_index"]=0
  records[name]=record
 s.ensure_rosters()
func advance(dt):
 var s=state_ref.get_ref()
 for r in records.values():
  if not r.alive:continue
  var zone=s.key(Vector2i(r.position/800));var t=s.territories[zone]
  var local_attack=Vector2i(t.get("attack_position",t.control)/800)==Vector2i(r.position/800)
  if local_attack and (t.get("shot_until",0)>s.time or t.get("attack_last",-100.0)+20>s.time):continue
  if s.time>=r.travel_at and r.route.is_empty():
   r.travel_at=s.time+110+posmod(r.id.hash(),55)
   var candidates=s.neighbors(zone).filter(func(id):return s.territories[id].owner==r.faction)
   if not candidates.is_empty():
    var destination=s.territories[candidates[posmod(int(s.time/100)+r.id.hash(),candidates.size())]]
    r.route=Array(s.logistics.route(r.position,destination.control,r.faction));r.route_index=0
  if r.get("physical",false):continue
  var budget=dt*65
  while budget>0 and r.route_index<r.route.size():
   var point=Vector2(r.route[r.route_index])
   if s.territories[s.key(Vector2i(point/800))].owner!=r.faction:r.route=[];break
   var distance=r.position.distance_to(point);r.position=r.position.move_toward(point,budget);budget-=distance
   if r.position.distance_to(point)<1:r.route_index+=1
  if r.route_index>=r.route.size():r.route=[]
func goal(r)->Vector2:
 if r.route_index<r.route.size():return r.route[r.route_index]
 return r.position
func sync_goal(r,pos):
 if r.route_index<r.route.size() and pos.distance_to(r.route[r.route_index])<30:r.route_index+=1
 if r.route_index>=r.route.size():r.route=[]

func defending(o)->Array:
 var s=state_ref.get_ref();var result=[];var t=s.territories[o.target]
 var cell=Vector2i(t.control/800)
 for r in records.values():
  if r.alive and r.faction==t.owner and Vector2i(r.position/800)==cell:result.append(r)
 return result
func kill(r):
 var s=state_ref.get_ref();r.alive=false;r.hp=0;r.physical=false
 if r.kind=="musk":s.achievements["musk-killed"]=true
