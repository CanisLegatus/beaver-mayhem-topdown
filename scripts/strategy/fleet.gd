extends RefCounted
const B=preload("res://scripts/strategy/war_balance.gd")
var state
var vehicles={}
var last_error=""
func setup(s):state=weakref(s)
func model(v):return B.MODELS[v.model]
func buy(zone,role,free=false)->String:
 var s=state.get_ref()
 if zone=="frontier" or role not in ["supply","infantry"] or not s.territories.has(zone):return ""
 var t=s.territories[zone];var f=t.owner
 if not B.MODELS.has(f+"_"+role):return ""
 var owned=[];var used=[]
 for v in vehicles.values():
  if v.home==zone and v.status!="Destroyed":owned.append(v);used.append(v.slot)
 if owned.size()>=B.FLEET_LIMIT:last_error="Parking is full";return ""
 var spec=B.MODELS[f+"_"+role];var budget=s.factions[f]
 if not free and (budget.cash<spec.cash or budget.wood<spec.wood or budget.industry<spec.industry):last_error="Insufficient faction resources";return ""
 var slot=0
 while slot in used:slot+=1
 if not free:budget.cash-=spec.cash;budget.wood-=spec.wood;budget.industry-=spec.industry
 s.serial+=1;var id="vehicle-"+str(s.serial)
 vehicles[id]={"id":id,"faction":f,"home":zone,"role":role,"model":f+"_"+role,"hp":spec.hp,"status":"Parked","position":t.base.slots[slot],"slot":slot,"route":[],"index":0,"task":"","passengers":[],"cargo":0.0,"physical":false,"heading":0.0,"wait":0.0}
 return id
func bootstrap():
 var s=state.get_ref()
 for t in s.territories.values():
  if t.id=="frontier":continue
  buy(t.id,"supply",true);buy(t.id,"infantry",true);buy(t.id,"infantry",true)
func available(zone,role)->Array:
 var result=[]
 for v in vehicles.values():
  if v.home==zone and v.role==role and v.status=="Parked" and v.hp>0 and v.faction==state.get_ref().territories[zone].owner:result.append(v)
 return result
func capacity(zone)->int:
 var total=0
 for v in available(zone,"infantry"):total+=model(v).capacity
 return total
func assign(v,task,route,passengers=[],cargo=0.0):
 var s=state.get_ref();var home=s.territories[v.home]
 v.task=task;v.passengers=passengers.duplicate();v.cargo=cargo;v.status="Loading";v.wait=2.0;v.index=0
 v["boarding_deadline"]=s.time+120.0
 v.erase("route_origin");v.erase("exit_retries")
 var path=[v.position,Vector2(v.position.x,home.base.road_entry.y),home.base.road_entry]
 path.append_array(Array(route));v.route=path
func advance(dt):
 var s=state.get_ref()
 for v in vehicles.values():
  if v.status=="Destroyed":continue
  if v.status=="Disabled":
   v.wait-=dt
   if v.wait<=0:v.wait=5.0;return_home(v)
   continue
  if v.status=="Traveling" and v.index<v.route.size():
   var zone=s.key(Vector2i(Vector2(v.route[v.index])/800));var owner=s.territories[zone].owner
   if not s.access(v.faction,owner) and zone!=permitted_target(v) and zone!=v.get("route_origin",""):
    if reroute(v):continue
    if s.deliveries.has(v.task) and s.deliveries[v.task].status=="Traveling":s.deliveries[v.task].status="Failed"
    s.event("Convoy aborted: no permitted road remains");return_home(v);continue
  if v.status=="Parked" and s.territories[v.home].owner!=v.faction:return_home(v)
  if v.status in ["Loading","Unloading"]:
   if v.status=="Loading" and not s.passengers_ready(v):
    if not v.has("boarding_deadline"):v["boarding_deadline"]=s.time+120.0
    if s.time>=v.boarding_deadline:
     var o=s.operations.get(v.task,{})
     if not o.is_empty():
      if o.get("purpose","")=="reinforce":s.cancel_reserve(o)
      else:
       o["arrived_vehicles"]=o.get("arrived_vehicles",0)+1
       return_home(v)
     else:return_home(v)
    continue
   v.wait-=dt
   if v.wait<=0:
    if v.status=="Loading":v.status="Traveling"
    else:arrive(v)
   continue
  if v.status not in ["Traveling","Returning"] or v.physical:continue
  var budget=dt*model(v).speed*(.5 if v.hp<model(v).hp*.3 else 1.0)
  while budget>0 and v.index<v.route.size():
   var point=Vector2(v.route[v.index]);var distance=v.position.distance_to(point)
   var direction=(point-v.position).normalized()
   if direction.length()>0:v.heading=direction.angle()+PI/2
   if distance<=budget:v.position=point;budget-=distance;v.index+=1
   else:v.position=v.position.move_toward(point,budget);budget=0
  sync_task(v)
  if v.index>=v.route.size():reached(v)
func permitted_target(v)->String:
 var s=state.get_ref();var o=s.operations.get(v.task,{})
 if o.is_empty():return ""
 if o.get("purpose","")!="reinforce":return o.target
 var assault=s.operations.get(o.get("assault_id",""),{})
 return o.target if assault.get("status","")=="Assaulting" and assault.get("target","")==o.target else ""

func reroute(v,obstacle=Vector2.INF)->bool:
 var s=state.get_ref()
 if v.route.is_empty() or v.status not in ["Traveling","Returning"]:return false
 var start=s.key(Vector2i(v.position/800))
 var home=s.territories[v.home]
 var returning=v.status=="Returning"
 var goal:Vector2=home.base.road_entry if returning else Vector2(v.route[-1])
 var path=s.logistics.route(v.position,goal,v.faction,permitted_target(v),start,obstacle)
 if path.is_empty():return false
 v["route_origin"]=start
 v.route=[v.position];v.route.append_array(Array(path))
 if returning:
  v.route.append(home.base.road_entry)
  v.route.append(Vector2(home.base.slots[v.slot].x,home.base.road_entry.y))
  v.route.append(home.base.slots[v.slot])
 v.index=1
 return true

func sync_task(v):
 var s=state.get_ref()
 if v.status=="Returning":return
 if v.task=="custody":s.target.position=v.position;s.target.cell=Vector2i(v.position/800);s.target["boarding"]=false
 if s.operations.has(v.task):s.operations[v.task].position=v.position
 if s.deliveries.has(v.task):s.deliveries[v.task].position=v.position
func reached(v):
 if v.status=="Returning":
  var s=state.get_ref();var t=s.territories[v.home]
  if t.owner!=v.faction:return_home(v);return
  if v.task=="custody" and s.target.get("vehicle_id","")==v.id:
   s.target.position=v.position;s.target.cell=Vector2i(v.position/800);s.target.state="Under Protection";s.target.owner=t.owner;s.target.erase("vehicle_id")
   for r in s.target.guards:r.position=v.position;r["aboard"]=false;r.physical=false
   t.militia.append_array(s.target.guards);s.target.guards=[];t.garrison=t.militia.size()
  # Aborted trips return their original passengers/cargo exactly once.
  if s.operations.has(v.task):
   var o=s.operations[v.task]
   for r in o.soldiers.duplicate():
    if r.id in v.passengers:r.position=v.position;r["aboard"]=false;r.erase("boarding_vehicle");t.militia.append(r);o.soldiers.erase(r)
   t.garrison=t.militia.size()
   if o.soldiers.is_empty() and o.status=="Traveling":o.status="Cancelled"
  t.stock=minf(100,t.stock+v.cargo);v.cargo=0.0;v.passengers=[];v.task="";v.status="Parked";v.physical=false
 else:v.status="Unloading";v.wait=2.0
func arrive(v):
 var s=state.get_ref()
 var exits=[]
 for i in range(v.passengers.size()):
  var point=s.exit_position(v,i)
  if not point.is_finite():
   v["exit_retries"]=v.get("exit_retries",0)+1
   if v.exit_retries>=4 and relocate_unload(v):return
   v.status="Unloading";v.wait=.5
   return
  exits.append(point)
 if v.task.begins_with("pursuit-pickup:"):v.status="AwaitingBoarding";return
 if v.task=="custody":
  var t=s.territories[s.target.destination]
  if t.owner!=v.faction and not s.allied(t.owner,v.faction):return_home(v);return
  for r in s.target.guards:r.position=v.position;r["aboard"]=false;r.physical=false
  s.target.position=v.position;s.target.cell=Vector2i(v.position/800);s.target.state="Under Protection";s.target.owner=t.owner;s.target.last_move=s.time;s.target.erase("vehicle_id")
  t.militia.append_array(s.target.guards);t.garrison=t.militia.size();s.target.guards=[];v.passengers=[]
  s.event(t.owner+" delivered Trump by existing fleet vehicle")
 elif s.deliveries.has(v.task):
  var d=s.deliveries[v.task]
  if s.territories[d.destination].owner==v.faction or s.access(v.faction,s.territories[d.destination].owner):
   s.complete_delivery(d);v.cargo=0.0
  else:d.status="Failed";s.event("Supply delivery aborted: recipient changed allegiance")
 elif s.operations.has(v.task):
  var o=s.operations[v.task]
  var owner=s.territories[o.target].owner
  if o.get("purpose","")=="reinforce":
   if owner!=v.faction and not s.allied(owner,v.faction) and permitted_target(v)!=o.target:return_home(v);return
   var units=[]
   for r in o.soldiers.duplicate():
    if r.id in v.passengers:units.append(r);o.soldiers.erase(r)
   s.receive_reinforcements(o,units,v.position)
   for i in range(units.size()):units[i].position=exits[i]
   if o.soldiers.is_empty():o.status="Completed";o.outcome="Reserves delivered"
  else:
   if not s.hostile(v.faction,owner):return_home(v);return
   for r in o.soldiers:
    if r.id in v.passengers:r.position=exits[v.passengers.find(r.id)];r["aboard"]=false;r["disembark_until"]=s.time+5.0
   o["arrived_vehicles"]=o.get("arrived_vehicles",0)+1
   if o.arrived_vehicles>=o.get("vehicle_ids",[]).size():o.route_index=o.route.size()
  v.passengers=[]
 return_home(v)
func relocate_unload(v)->bool:
 var s=state.get_ref();var o=s.operations.get(v.task,{})
 if o.is_empty() or o.get("purpose","")!="reinforce":return false
 var t=s.territories[o.target]
 var id=s.logistics.nearest(v.position,o.target)
 if id<0:return false
 var candidates=s.logistics.links.get(id,[])
 for next in candidates:
  var point:Vector2=s.logistics.points[next]
  if not t.bounds.has_point(point) or point.distance_to(v.position)<45:continue
  if s.exit_locator.is_valid() and not s.exit_locator.call(point+Vector2(0,64)).is_finite():continue
  v.route=[v.position,point];v.index=1;v.status="Traveling";v["exit_retries"]=0
  return true
 return false

func return_home(v):
 var s=state.get_ref();var t=s.territories[v.home]
 var operation=s.operations.get(v.task,{})
 if not operation.is_empty():
  for r in operation.soldiers.duplicate():
   if r.id in v.passengers and not r.get("aboard",false) and t.owner==r.get("faction",operation.faction):
    r.erase("boarding_vehicle");r["returning"]=true;t.militia.append(r);operation.soldiers.erase(r);v.passengers.erase(r.id)
  t.garrison=t.militia.size()
 if t.owner!=v.faction:
  var best="";var distance=INF
  for candidate in s.territories.values():
   if candidate.owner!=v.faction or candidate.base.is_empty():continue
   var occupied=0
   for other in vehicles.values():
    if other.id!=v.id and other.home==candidate.id and other.status!="Destroyed":occupied+=1
   if occupied>=B.FLEET_LIMIT:continue
   if candidate.control.distance_to(v.position)<distance and not s.logistics.route(v.position,candidate.control,v.faction,"",s.key(Vector2i(v.position/800))).is_empty():best=candidate.id;distance=candidate.control.distance_to(v.position)
  if best!="":
   v.home=best;t=s.territories[best];var used=[]
   for other in vehicles.values():
    if other.id!=v.id and other.home==best and other.status!="Destroyed":used.append(other.slot)
   v.slot=0
   while v.slot in used:v.slot+=1
  else:v.status="Disabled";v.physical=false;return
 var start=s.key(Vector2i(v.position/800))
 var path=s.logistics.route(v.position,t.base.road_entry,v.faction,"",start)
 if path.is_empty():v.status="Disabled";v.physical=false;return
 v.route=[v.position];v.route.append_array(Array(path));v.route.append(t.base.road_entry);v.route.append(Vector2(t.base.slots[v.slot].x,t.base.road_entry.y));v.route.append(t.base.slots[v.slot]);v.index=0;v.status="Returning";v["route_origin"]=start
func damage(id,amount):
 if not vehicles.has(id):return
 var v=vehicles[id]
 if v.status=="Destroyed":return
 v.hp=maxf(0,v.hp-amount)
 if v.hp>0:return
 var s=state.get_ref();v.status="Destroyed";v.physical=false;v["destroyed_at"]=s.time
 if v.task=="custody" and s.target.get("vehicle_id","")==v.id:
  s.target.state="Escaped";s.target.owner="neutral";s.target.position=v.position;s.target.cell=Vector2i(v.position/800);s.target.erase("vehicle_id")
  for r in s.target.guards.duplicate():
   if absi(r.id.hash())%2==0:r.hp=maxi(1,r.hp-40);r.position=v.position;r["aboard"]=false;r.physical=false
   else:s.target.guards.erase(r)
 if s.operations.has(v.task):
  var o=s.operations[v.task]
  for r in o.soldiers.duplicate():
   if r.id not in v.passengers:continue
   # Half survive the crash, wounded; they must walk to the actual destination.
   if absi(r.id.hash())%2==0:r.hp=maxi(1,r.hp-40);r.position=v.position;r["aboard"]=false;r["stranded"]=true
   else:s.battles.loss(o.id,r.id,o.faction);o.soldiers.erase(r)
  if o.get("purpose","")!="reinforce" and not v.passengers.is_empty():o["arrived_vehicles"]=o.get("arrived_vehicles",0)+1
 if s.deliveries.has(v.task) and s.deliveries[v.task].status=="Traveling":s.deliveries[v.task].status="Failed"
 v.passengers=[];v.cargo=0.0;s.event(v.faction+" "+model(v).name+" destroyed; shipment lost")
func ai_tick():
 var s=state.get_ref()
 for t in s.territories.values():
  if t.id=="frontier" or t.status=="Contested" or t.owner=="outcast":continue
  var budget=s.factions[t.owner]
  if budget.cash<500 or budget.wood<180 or budget.industry<80:continue
  for role in ["infantry","supply"]:
   var count=0
   for v in vehicles.values():
    if v.home==t.id and v.role==role and v.status!="Destroyed":count+=1
   if count<(2 if role=="infantry" else 1):buy(t.id,role);break
func migrate():
 # Bind each legacy in-flight operation to one vehicle; never duplicate its roster.
 var s=state.get_ref()
 if not vehicles.is_empty():return
 bootstrap()
 for o in s.operations.values():
  if o.status not in ["Preparing","Traveling"] or o.faction=="outcast":continue
  var needed=o.soldiers.size();var ids=[]
  while needed>0:
   var cars=available(o.source,"infantry")
   if cars.is_empty():
    var id=buy(o.source,"infantry",true)
    if id=="":break
    cars=[vehicles[id]]
   var v=cars[0];var n=mini(model(v).capacity,needed);var passengers=[]
   for r in o.soldiers.slice(o.soldiers.size()-needed,o.soldiers.size()-needed+n):passengers.append(r.id);r["aboard"]=true;r.physical=false
   assign(v,o.id,o.get("route",[]).slice(o.get("route_index",0)),passengers);v.position=o.position;v.route[0]=o.position;v.route.remove_at(1);v.route.remove_at(1);v.status="Traveling";ids.append(v.id);needed-=n
  for r in o.soldiers:
   if not r.get("aboard",false):r["stranded"]=true;r.position=o.position
  o["vehicle_ids"]=ids;o.status="Traveling"
 for d in s.deliveries.values():
  if d.status!="Traveling":continue
  var cars=available(d.source,"supply")
  if cars.is_empty():continue
  var v=cars[0];assign(v,d.id,d.route.slice(d.index),[],d.cargo);v.position=d.position;v.route[0]=d.position;v.route.remove_at(1);v.route.remove_at(1);v.status="Traveling";d["vehicle_id"]=v.id

func migrate_custody():
 var s=state.get_ref()
 if s.target.state!="In Transit" or s.target.has("vehicle_id"):return
 var zone=s.key(s.target.cell);var home=zone
 if zone=="frontier" or s.territories[zone].owner!=s.target.owner:
  for t in s.territories.values():
   if t.owner==s.target.owner:home=t.id;break
 var cars=available(home,"infantry")
 if cars.is_empty():
  s.target.state="Escaped";s.target.owner="neutral";s.target["boarding"]=false
  for r in s.target.guards:r.position=s.target.position;r["aboard"]=false;r.physical=false
  s.event("Legacy custody transport has no available asset; target and escorts remain at saved position")
  return
 var v=cars[0];var passengers=[s.target.id]
 # Preserve overflow guards as independent existing escorts at the convoy position.
 for r in s.target.guards.duplicate():
  if passengers.size()<model(v).capacity:passengers.append(r.id)
  else:
   r.position=s.target.position;r["aboard"]=false;r.physical=false;r["faction"]=s.target.get("guard_faction",s.target.owner)
   var local=s.territories[zone];local.militia.append(r);local.garrison=local.militia.size();s.target.guards.erase(r)
 assign(v,"custody",s.target.route.slice(s.target.route_index),passengers);v.position=s.target.position;v.route[0]=v.position;v.route.remove_at(1);v.route.remove_at(1);v.status="Traveling";s.target["vehicle_id"]=v.id
