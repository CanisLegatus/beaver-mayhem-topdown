extends RefCounted

const Trip=preload("res://scripts/strategy/strategic_trip.gd")
const CHANCE=.36
const MIN_HEALTH_FRACTION=.45
const MIN_TROOPS=6
const REASSIGN_DELAY=210.0
const MARCH_SPEED=171.0

static func consider(s,records,o,eligible):
 if o.soldiers.size()<MIN_TROOPS:return
 for r in records.values():
  if r.kind=="musk" or not r.alive or r.faction!=o.faction or r.has("raid") or r.has("far_trip") or r.get("raid_at",0)>s.time:continue
  if r.hp<eligible[r.kind].hp*MIN_HEALTH_FRACTION or s.key(Vector2i(r.position/800))!=o.source:continue
  if o.source=="frontier" and r.position.distance_to(o.position)>950:continue
  if s.rng.randf()>=CHANCE:continue
  var route=s.logistics.route(r.position,s.territories[o.target].control,r.faction,o.target)
  if route.is_empty():continue
  r["raid"]=o.id
  r["raid_at"]=s.time+REASSIGN_DELAY
  r["raid_arrived"]=false
  r.route=Array(route)
  r.route_index=0
  s.event(r.kind+" marches with "+o.faction+" toward "+s.place(o.target))
  return

static func advance(s,r,dt:float)->bool:
 if not r.has("raid"):return false
 var o=s.operations.get(r.raid,{})
 if o.get("status","") not in ["Traveling","Assaulting"] or not s.hostile(r.faction,s.territories[o.target].owner):
  Trip.materialize_record(s,r,"route_index")
  r.erase("raid")
  r.erase("raid_arrived")
  var current=s.key(Vector2i(r.position/800))
  var source=o.get("source","")
  r.route=[]
  r.route_index=0
  if s.territories.has(source) and s.territories[source].owner==r.faction:
   r.route=Array(s.logistics.route(r.position,s.territories[source].control,r.faction,"",current))
  if not r.route.is_empty():r["raid_retreat"]=current
  r.travel_at=s.time+REASSIGN_DELAY
  return true
 if not r.get("physical",false) and not r.raid_arrived:
  var remote=Trip.advance_record(s,r,"route_index",MARCH_SPEED,r.faction,o.target)
  if remote<0:r.erase("raid");r.erase("raid_arrived");return true
  if remote>0:
   update_arrival(s,r,o)
   return true
  var budget=dt*MARCH_SPEED
  while budget>0 and r.route_index<r.route.size():
   var point:Vector2=r.route[r.route_index]
   var zone=s.key(Vector2i(point/800))
   if zone!=o.target and not s.access(r.faction,s.territories[zone].owner):
    var reroute=s.logistics.route(r.position,s.territories[o.target].control,r.faction,o.target)
    r.route=Array(reroute);r.route_index=0
    if r.route.is_empty():
     r.erase("raid");r.erase("raid_arrived")
    return true
   var distance=r.position.distance_to(point)
   r.position=r.position.move_toward(point,budget)
   budget-=distance
   if distance<=0.01 or r.position.distance_to(point)<1:r.route_index+=1
 update_arrival(s,r,o)
 return true

static func update_arrival(s,r,o):
 if s.key(Vector2i(r.position/800))==o.target and r.position.distance_to(s.territories[o.target].control)<750:
  r["raid_arrived"]=true
