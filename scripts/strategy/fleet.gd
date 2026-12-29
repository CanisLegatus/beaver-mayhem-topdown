extends RefCounted
const B=preload("res://scripts/strategy/war_balance.gd")
const Trip=preload("res://scripts/strategy/strategic_trip.gd")
var route_rules=[]
var rules_version=0
var state
var vehicles={}
var pending_reroutes={}
var reroute_batch=[]
var reroute_results=[]
var reroute_cursor=0
var reroute_topology:Dictionary
var last_error=""
func setup(s):
 state=weakref(s);route_rules=[];rules_version=0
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
func city_apron(v,home)->PackedVector2Array:
 var s=state.get_ref()
 if v.get("station","")==v.home:
  var post:Dictionary=s.civic_sites.get(v.home,{}).get("police",{})
  if post.has("metropolis_mouth"):return post.vehicle_access
 if home.base.has("metropolis_driveways"):return home.base.vehicle_access[v.slot]
 return PackedVector2Array()

func assign(v,task,route,passengers=[],cargo=0.0):
 var s=state.get_ref();var home=s.territories[v.home]
 v.task=task;v.passengers=passengers.duplicate();v.cargo=cargo;v.status="Loading";v.wait=2.0;v.index=0
 v["boarding_deadline"]=s.time+120.0
 for key in ["route_origin","exit_retries","unload_relocations","walking_drop","far_trip"]:v.erase(key)
 var path=[v.position,Vector2(v.position.x,home.base.road_entry.y),home.base.road_entry]
 if v.get("station","")==v.home:
  path=[v.position,s.civic_sites[v.home].police.road_entry]
 var apron:=city_apron(v,home)
 if not apron.is_empty():path=Array(apron)
 path.append_array(Array(route));v.route=path
# Only compare border/access state once for the whole fleet, not for each leg.
func refresh_route_rules(s):
 var rules=[]
 for t in s.territories.values():rules.append(t.owner)
 for id in s.treaties:
  var treaty=s.treaties[id]
  if treaty.get("until",0)>s.time:rules.append(id);rules.append_array(treaty.get("kinds",[treaty.get("kind","")]))
 if rules!=route_rules:route_rules=rules;rules_version+=1

func trip_speed(v)->float:
 return model(v).speed*(.5 if v.hp<model(v).hp*.3 else 1.0)

func peek_travel(v)->Dictionary:
 var t=v.get("far_trip",{})
 return {"position":v.position,"index":v.index,"direction":Vector2.ZERO} if t.is_empty() else Trip.pose(t,v.route,state.get_ref().time)

func peek_pose(v)->Vector2:
 return peek_travel(v).position

func nearby_pose(v)->Vector2:
 if not v.has("far_trip"):return v.position
 var s=state.get_ref()
 return peek_pose(v) if Trip.near(v.far_trip,s.local_simulation_center,s.local_simulation_radius) else Vector2.INF

func apply_trip_pose(v, pose:Dictionary):
 v.position=pose.position;v.index=pose.index
 if not Vector2(pose.direction).is_zero_approx():v.heading=Vector2(pose.direction).angle()+PI/2
 v.erase("far_trip")
 sync_task(v)

func materialize_local(v)->bool:
 if not v.has("far_trip"):return false
 var s=state.get_ref()
 if not Trip.near(v.far_trip,s.local_simulation_center,s.local_simulation_radius):return false
 var pose=peek_travel(v)
 if not s.simulates_position(pose.position):return false
 apply_trip_pose(v,pose)
 return true

func travel_far(s,v,background)->bool:
 if v.status not in ["Traveling","Returning"] or v.physical:return false
 if not v.has("far_trip"):
  if s.simulates_position(v.position):return false
  v["far_trip"]=Trip.start(s,v.route,v.index,v.position,trip_speed(v))
 var trip=v.far_trip
 var allowed=permitted_target(v)
 if trip.get("rules",-1)!=rules_version or trip.get("allowed","?")!=allowed:
  var pose=peek_travel(v)
  var origin=s.key(Vector2i(Vector2(pose.position)/800))
  if not Trip.permitted(s,trip,v.faction,allowed,origin,mini(pose.index,v.route.size()-1)):
   apply_trip_pose(v,pose)
   if background:queue_reroute(v,Vector2.INF,"access")
   elif not reroute(v):abort_road(v)
   return true
  trip["rules"]=rules_version;trip["allowed"]=allowed
 if materialize_local(v):return true # Physical loop takes over without a second timestep.
 if s.time>=trip.due:
  apply_trip_pose(v,peek_travel(v))
  reached(v)
 return true

func advance(dt,background=false,rules_current=false):
 var s=state.get_ref()
 if not rules_current:refresh_route_rules(s)
 for v in vehicles.values():
  var status:String=v.status
  if status=="Destroyed" or (background and route_held(v)):continue
  # Same-owner parking needs no trip, boarding, route or movement work.
  if status=="Parked" and s.territories[v.home].owner==v.faction:continue
  if travel_far(s,v,background):continue
  if v.status=="Disabled":
   v.wait-=dt
   if v.wait<=0:v.wait=5.0;return_home(v)
   continue
  if v.status=="Traveling" and v.index<v.route.size():
   var zone=s.key(Vector2i(Vector2(v.route[v.index])/800));var owner=s.territories[zone].owner
   if not s.access(v.faction,owner) and zone!=permitted_target(v) and zone!=v.get("route_origin",""):
    if background:
     queue_reroute(v,Vector2.INF,"access")
    elif not reroute(v):abort_road(v)
    continue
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

func route_identity(v)->Array:
 return [v.task,v.status,v.home,v.slot,v.faction,v.position,v.index,v.route[-1] if not v.route.is_empty() else Vector2.INF]

func route_held(v)->bool:
 return pending_reroutes.has(v.id) and pending_reroutes[v.id].identity==route_identity(v)

func queue_reroute(v,obstacle:Vector2,reason:String):
 if route_held(v):return
 pending_reroutes[v.id]={"identity":route_identity(v),"obstacle":obstacle,"reason":reason}

func reroute_request(v,obstacle:Vector2)->Dictionary:
 if v.route.is_empty() or v.status not in ["Traveling","Returning"]:return {}
 var s=state.get_ref()
 var start=s.key(Vector2i(v.position/800))
 var home=s.territories[v.home]
 var goal:Vector2=home.base.road_entry if v.status=="Returning" else Vector2(v.route[-1])
 return s.logistics.request(v.position,goal,v.faction,permitted_target(v),start,obstacle)

func reroute(v,obstacle=Vector2.INF)->bool:
 var query=reroute_request(v,obstacle)
 if query.is_empty():return false
 var s=state.get_ref()
 var path=s.logistics.Search.route(s.logistics.roads,query)
 if path.is_empty():return false
 apply_reroute(v,path,query.from_zone)
 return true

func pump_reroutes(deadline:int=9223372036854775807):
 if Time.get_ticks_usec()>=deadline:return
 var s=state.get_ref()
 var logistics=s.logistics
 const KEY="fleet-reroutes"
 if logistics.batch_jobs.ready(KEY):
  reroute_results=logistics.batch_jobs.take(KEY)
  reroute_cursor=0
 if not reroute_results.is_empty():
  # Apply and revalidate each vehicle under the shared frame deadline.
  # An unapplied result stays staged, keeping its vehicle at the old waypoint.
  while reroute_cursor<reroute_batch.size():
   if Time.get_ticks_usec()>=deadline:return
   var item=reroute_batch[reroute_cursor]
   var path=reroute_results[reroute_cursor]
   reroute_cursor+=1
   publish_reroute(item,path,logistics)
  reroute_batch=[]
  reroute_results=[]
 if pending_reroutes.is_empty() or logistics.batch_jobs.tasks.has(KEY) or not logistics.batch_available():return
 var queries=[]
 var batch=[]
 for id in pending_reroutes.keys():
  if Time.get_ticks_usec()>=deadline:break
  var v=vehicles.get(id,{})
  if v.is_empty() or not route_held(v):
   pending_reroutes.erase(id)
   continue
  var pending=pending_reroutes[id]
  var query=reroute_request(v,pending.obstacle)
  if query.is_empty():
   pending_reroutes.erase(id)
   if pending.reason=="access":abort_road(v)
   continue
  batch.append({"id":id,"query":query,"pending":pending})
  queries.append(query)
  if batch.size()>=B.VEHICLE_CAP:break
 if not queries.is_empty() and logistics.start_routes(KEY,queries):
  reroute_batch=batch
  reroute_topology=logistics.roads

func publish_reroute(item,path,logistics):
 if not pending_reroutes.has(item.id):return
 var pending=pending_reroutes[item.id]
 if not is_same(pending,item.pending):return
 var v=vehicles.get(item.id,{})
 if v.is_empty() or not route_held(v):
  pending_reroutes.erase(item.id)
  return
 if not is_same(reroute_topology,logistics.roads) or item.query!=reroute_request(v,pending.obstacle):return
 pending_reroutes.erase(item.id)
 if not path.is_empty():apply_reroute(v,path,item.query.from_zone)
 elif pending.reason=="access":abort_road(v)
 elif can_drop_early(v):stop_to_unload(v)

func abort_road(v):
 var s=state.get_ref()
 if s.deliveries.has(v.task) and s.deliveries[v.task].status=="Traveling":s.deliveries[v.task].status="Failed"
 s.event("Convoy aborted: no permitted road remains")
 return_home(v)

func apply_reroute(v,path:PackedVector2Array,start:String):
 v.erase("far_trip")
 var s=state.get_ref()
 var home=s.territories[v.home]
 v["route_origin"]=start
 v.route=[v.position];v.route.append_array(Array(path))
 if v.status=="Returning":
  var apron:=city_apron(v,home)
  if apron.is_empty():
   v.route.append(home.base.road_entry)
   v.route.append(Vector2(home.base.slots[v.slot].x,home.base.road_entry.y))
   v.route.append(home.base.slots[v.slot])
  else:
   apron=apron.duplicate();apron.reverse()
   v.route.append_array(Array(apron))
 v.index=1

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
  if v.get("station","")==v.home:
   var post:Dictionary=s.civic_sites.get(v.home,{}).get("police",{})
   if not post.is_empty():
    v.position=post.vehicle_access[0]
    v.heading=Vector2(post.normal).angle()+PI/2
  elif t.base.has("metropolis_driveways"):
   v.position=t.base.slots[v.slot];v.heading=0.0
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
 if v.has("officers"):
  s.Dispatch.release(s,v);return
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
  unload_troops(v,s.operations[v.task])
  return
 return_home(v)

func unload_troops(v,o):
 var s=state.get_ref()
 var destination=s.territories[o.target]
 var reinforcing=o.get("purpose","")=="reinforce"
 if (reinforcing and not s.allied(destination.owner,v.faction) and permitted_target(v)!=o.target) or (not reinforcing and not s.hostile(v.faction,destination.owner)):
  return_home(v)
  return
 var roster={}
 for r in o.soldiers:roster[r.id]=r
 var exits=[]
 var delivered=[]
 var dropped=0
 var passengers=v.passengers.duplicate()
 for i in range(passengers.size()):
  var id=passengers[i]
  var r=roster.get(id,{})
  if r.is_empty():v.passengers.erase(id);continue
  var point=s.exit_position(v,i,exits)
  if not point.is_finite():continue
  exits.append(point)
  v.passengers.erase(id)
  dropped+=1
  r.position=point
  r["aboard"]=false
  r["physical"]=false
  r["disembark_until"]=s.time+5.0
  r.erase("boarding_vehicle")
  if reinforcing and destination.bounds.has_point(point):
   delivered.append(r);o.soldiers.erase(r)
  elif v.get("walking_drop",false) or reinforcing:r["stranded"]=true
 if dropped>0:s.troops_disembarked.emit(v.position)
 if not delivered.is_empty():
  var positions=delivered.map(func(r):return r.position)
  s.receive_reinforcements(o,delivered,v.position)
  for i in range(delivered.size()):delivered[i].position=positions[i]
 if not v.passengers.is_empty():
  v["exit_retries"]=0 if dropped>0 else v.get("exit_retries",0)+1
  if v.exit_retries>=4 and relocate_unload(v):return
  if v.exit_retries<10:
   v.status="Unloading";v.wait=.5
   return
  s.event(v.id+" could not find an exit; remaining passengers are returning")
 if reinforcing:
  if o.soldiers.is_empty():o.status="Completed";o.outcome="Reserves delivered"
 else:
  o["arrived_vehicles"]=o.get("arrived_vehicles",0)+1
 return_home(v)

func can_drop_early(v)->bool:
 var s=state.get_ref()
 var o=s.operations.get(v.task,{})
 return v.has("officers") or o.get("purpose","") in ["assault","reinforce","intercept"] and not v.passengers.is_empty()

func stop_to_unload(v):
 v["walking_drop"]=true
 v.status="Unloading"
 v.wait=.3

func relocate_unload(v)->bool:
 var s=state.get_ref()
 if not can_drop_early(v) or v.get("unload_relocations",0)>=2:return false
 var zone=s.key(Vector2i(v.position/800))
 var id=s.logistics.nearest(v.position,zone)
 if id<0:return false
 for next in s.logistics.links.get(id,[]):
  var point:Vector2=s.logistics.points[next]
  if s.key(Vector2i(point/800))!=zone or point.distance_to(v.position)<35:continue
  var probe=v.duplicate()
  probe.position=point
  probe.heading=(point-v.position).angle()+PI/2
  if not s.exit_position(probe,0).is_finite():continue
  v.route=[v.position,point];v.index=1;v.status="Traveling";v["exit_retries"]=0
  v["unload_relocations"]=v.get("unload_relocations",0)+1
  v["walking_drop"]=true
  return true
 return false

func return_home(v):
 if v.has("far_trip"):apply_trip_pose(v,peek_travel(v))
 var s=state.get_ref();var t=s.territories[v.home]
 if v.has("officers"):
  v.status="Unloading";v.wait=.3;return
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
 var station=s.civic_sites.get(v.home,{}).get("police",{}) if v.get("station","")==v.home else {}
 var apron:=city_apron(v,t)
 var target:Vector2=station.get("road_entry",t.base.road_entry) if apron.is_empty() else apron[-1]
 var path=s.logistics.route(v.position,target,v.faction,"",start)
 if path.is_empty():v.status="Disabled";v.physical=false;return
 if not apron.is_empty():
  apron=apron.duplicate();apron.reverse()
  v.route=[v.position];v.route.append_array(Array(path));v.route.append_array(Array(apron))
  v.index=1;v.status="Returning";v["route_origin"]=start;return
 if not station.is_empty():
  v.route=[v.position];v.route.append_array(Array(path));v.route.append(station.road_entry);v.route.append(station.vehicle_access[0]);v.index=1;v.status="Returning";v["route_origin"]=start;return
 v.route=[v.position];v.route.append_array(Array(path));v.route.append(t.base.road_entry);v.route.append(Vector2(t.base.slots[v.slot].x,t.base.road_entry.y));v.route.append(t.base.slots[v.slot]);v.index=0;v.status="Returning";v["route_origin"]=start
func damage(id,amount):
 if not vehicles.has(id):return
 var v=vehicles[id]
 if v.status=="Destroyed":return
 if v.has("far_trip"):apply_trip_pose(v,peek_travel(v))
 v.hp=maxf(0,v.hp-amount)
 if v.hp>0:return
 var s=state.get_ref()
 if v.has("officers"):s.Dispatch.release(s,v,true)
 v.status="Destroyed";v.physical=false;v["destroyed_at"]=s.time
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
 # One inventory census for the economic tick, instead of scanning the
 # entire fleet for each role/province. A purchase only changes the current
 # province, which is visited once, and retains the original budget order.
 var counts:Dictionary[String,Vector2i]={}
 for v:Dictionary in vehicles.values():
  if v.status=="Destroyed":continue
  var role:String=v.role
  if role!="infantry" and role!="supply":continue
  var home:String=v.home
  var count:Vector2i=counts.get(home,Vector2i.ZERO)
  if role=="infantry":count.x+=1
  else:count.y+=1
  counts[home]=count
 for t in s.territories.values():
  if t.id=="frontier" or t.status=="Contested" or t.owner=="outcast":continue
  var budget=s.factions[t.owner]
  if budget.cash<500 or budget.wood<180 or budget.industry<80:continue
  var count:Vector2i=counts.get(str(t.id),Vector2i.ZERO)
  if count.x<2:buy(t.id,"infantry")
  elif count.y<1:buy(t.id,"supply")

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
