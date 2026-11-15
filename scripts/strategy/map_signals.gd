extends RefCounted
# Read-only map projections. Operations and fleet retain all simulation authority.
static func battle_info(s,t,player_position:Vector2)->Dictionary:
 var active=t.status=="Contested" or t.capture>0
 var deadline=maxf(0,s.capture_duration-t.capture) if active else INF
 var attackers=[]
 for o in s.operations.values():
  if o.target!=t.id or o.status!="Assaulting" or o.get("purpose","assault")=="reinforce":continue
  active=true;deadline=minf(deadline,maxf(0,o.remaining))
  var origin=Vector2(o.position)
  if s.territories.has(o.get("source","")):origin=s.territories[o.source].control
  # The last external road waypoint describes the approach, even after unloading.
  for point in o.get("route",[]):
   if t.bounds.has_point(Vector2(point)):break
   origin=Vector2(point)
  attackers.append({"faction":o.faction,"origin":origin})
 for b in s.battles.battles.values():
  if b.zone!=t.id or b.status!="Active":continue
  active=true
  for faction in b.sides:
   if faction==t.owner:continue
   var known=false
   for attacker in attackers:
    if attacker.faction==faction:known=true;break
   if not known:attackers.append({"faction":faction,"origin":player_position if faction=="player" else Vector2(t.get("attack_position",t.control))})
 if t.has("attack_started") and not t.get("reserves_sent",false):deadline=minf(deadline,maxf(0,30-(s.time-t.attack_started)))
 if t.capture>0:deadline=minf(deadline,maxf(0,s.capture_duration-t.capture))
 if not active:return {}
 if attackers.is_empty():
  attackers.append({"faction":t.claimant if t.claimant!="" else "player","origin":player_position if t.capture>0 else Vector2(t.get("attack_position",player_position))})
 if not is_finite(deadline):deadline=maxf(0,s.capture_duration-t.capture)
 for attacker in attackers:
  var direction=Vector2(attacker.origin)-t.bounds.get_center()
  # An attack at the exact center has no geographic bearing; use a neutral layout.
  attacker["side"]=direction.normalized() if direction.length_squared()>1 else Vector2.LEFT
 return {"zone":t.id,"defender":t.owner,"attackers":attackers,"deadline":deadline}

static func reinforcement_routes(s)->Array:
 var result=[]
 for operation in s.operations.values():
  if operation.get("purpose","")!="reinforce" or operation.status!="Traveling":continue
  if not s.territories.has(operation.source) or not s.territories.has(operation.target):continue
  for id in operation.get("vehicle_ids",[]):
   var vehicle=s.fleet.vehicles.get(id,{})
   if vehicle.is_empty() or vehicle.status!="Traveling" or vehicle.get("hp",0)<=0 or vehicle.get("task","")!=operation.id or vehicle.passengers.is_empty():continue
   var index=int(vehicle.index);var route=vehicle.route
   if index<0 or index>=route.size():continue
   var points=PackedVector2Array()
   for point in route:
    if Vector2(point).is_finite() and (points.is_empty() or points[-1].distance_squared_to(Vector2(point))>.01):points.append(Vector2(point))
   var remaining=PackedVector2Array([Vector2(vehicle.position)])
   for i in range(index,route.size()):
    var point=Vector2(route[i])
    if point.is_finite() and remaining[-1].distance_squared_to(point)>.01:remaining.append(point)
   if points.size()<2 or remaining.size()<2:continue
   result.append({"vehicle":id,"source":operation.source,"target":operation.target,"faction":operation.faction,"points":points,"remaining":remaining,"source_position":s.territories[operation.source].control})
 return result
