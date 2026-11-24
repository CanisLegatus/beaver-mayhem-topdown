extends "res://tests/war_state.gd"
func run():
 var s=fresh();var source="zone-2-0";var target="zone-2-1"
 var id=s.reinforce(source,target,"spacex",6);var o=s.operations[id]
 check(o.vehicle_ids.size()==2 and s.fleet.vehicles[o.vehicle_ids[0]].passengers.size()<=4,"Cybertruck seats require multiple actual vehicles for a six-soldier detachment")
 var receiver=s.territories[target].garrison;var first=s.fleet.vehicles[o.vehicle_ids[0]];var second=s.fleet.vehicles[o.vehicle_ids[1]]
 s.fleet.damage(first.id,999);second.position=o.route[-1];second.status="Unloading";s.fleet.arrive(second)
 check(s.territories[target].garrison==receiver+2 and o.soldiers.all(func(r):return r.get("stranded",false)),"partial convoy adds only soldiers delivered by the surviving vehicle; wreck survivors must walk")
 check(s.validate().is_empty(),"partial delivery preserves all live IDs and transport accounting")
 s=fresh();source="zone-0-3";target="zone-0-2"
 s.treaties[s.pair("beaver","redneck")]={"kind":"Alliance","until":10000.0}
 s.report_attack(target,s.territories[target].control)
 id=s.reinforce(source,target,"beaver",6)
 check(id!="","allied provinces can send actual reserves over authorized roads")
 s.territories[target].reserves_sent=true
 step(s,200)
 var allied=s.territories[target].militia.filter(func(r):return r.get("faction","")=="beaver")
 check(allied.size()==6 and s.battles.battles["patrol:"+target].sides.beaver.tickets==6,"delivered allied troops retain their faction and add exactly their own local tickets")
 check(s.validate().is_empty(),"allied reinforcement accounting remains consistent")
 s=fresh();s.treaties[s.pair("beaver","redneck")]={"kind":"Military Access","until":10000.0}
 var shipment=s.dispatch_supply("zone-0-3","zone-0-4","beaver")
 check(shipment!="","supply trip reserves an actual Supply Truck")
 # Fill an infantry seat pool with busy vehicles; no free fallback vehicle may appear.
 for v in s.fleet.available("zone-0-3","infantry"):v.status="Returning"
 var count=s.fleet.vehicles.size();var waiting_roster=s.territories["zone-0-3"].garrison
 check(s.reinforce("zone-0-3","zone-0-4","beaver",6)=="" and s.fleet.vehicles.size()==count and s.territories["zone-0-3"].garrison==waiting_roster,"busy transport neither mints vehicles nor removes waiting garrison soldiers")
 s=fresh();s.treaties[s.pair("beaver","redneck")]={"kind":"Alliance","until":10000.0}
 id=s.reinforce("zone-0-3","zone-0-2","beaver",6);o=s.operations[id];s.treaties.clear();step(s,400)
 check(o.status=="Cancelled" and s.territories["zone-0-3"].garrison==9,"revoked road access aborts the route and returns the same soldiers")
 # Custody convoys also return or release their actual escorts instead of trapping them.
 s=fresh();s.target.position=s.territories["zone-0-3"].control;s.target.cell=s.territories["zone-0-3"].cell;s.target.owner="beaver";s.target.state="Under Protection"
 check(s.transport("zone-0-4"),"custody convoy uses available Infantry Transport and actual escorts")
 s.change_owner("zone-0-4","redneck");step(s,400)
 check(s.target.state=="Under Protection" and s.territories["zone-0-3"].garrison==9 and s.target.guards.is_empty() and s.validate().is_empty(),"aborted custody convoy returns Trump and every original escort to the home province")
 s=fresh();s.target.position=s.territories["zone-0-3"].control;s.target.cell=s.territories["zone-0-3"].cell;s.target.owner="beaver";s.target.state="Under Protection";s.transport("zone-0-4")
 var escorts=s.target.guards.map(func(r):return r.id);var custody=s.target.vehicle_id;s.fleet.damage(custody,999)
 check(s.target.state=="Escaped" and s.target.guards.all(func(r):return r.id in escorts and r.hp<100 and not r.get("aboard",false)) and s.validate().is_empty(),"destroyed custody transport releases the same wounded survivors at the wreck without cloning Trump")
 s=fresh();s.target.position=s.territories["zone-0-3"].control;s.target.cell=s.territories["zone-0-3"].cell;s.target.owner="beaver";s.target.state="Under Protection";s.transport("zone-0-4")
 custody=s.target.vehicle_id;step(s,400);s.fleet.damage(custody,999)
 check(s.key(s.target.cell)=="zone-0-4" and s.target.state=="Under Protection","returning or destroying an empty custody truck never moves the delivered target back home")
 # Old large custody escorts cannot silently exceed new Cybertruck seating.
 s=fresh();source=s.key(s.target.cell);target="zone-2-0";s.transport(target)
 for i in range(4):s.target.guards.append(s.territories[source].militia.pop_back())
 s.territories[source].garrison=s.territories[source].militia.size()
 var legacy=s.snapshot().duplicate(true);legacy.erase("fleet");legacy.target.erase("vehicle_id")
 var migrated=State.new();migrated.restore(legacy)
 check(migrated.target.guards.size()==3 and migrated.territories[source].militia.size()==6 and migrated.validate().is_empty(),"legacy oversized custody escort retains all IDs while only three guards board the Cybertruck")
 # All landed IDs remain eligible, including sides beyond the dispatch threshold.
 s=fresh();var attackers=[];var defenders=[]
 for t in s.territories.values():
  if t.owner=="redneck":attackers.append_array(t.militia)
  elif t.owner=="spacex":defenders.append_array(t.militia)
 var rosters=[]
 for index in range(2):
  var oid="cap-battle-"+str(index);var a=attackers.slice(index*24,(index+1)*24);var d=defenders.slice(index*24,(index+1)*24)
  s.battles.begin({"id":oid,"faction":"redneck","target":"zone-2-0","soldiers":a,"defenders":d})
  rosters.append({"operation":oid,"faction":"redneck","records":a});rosters.append({"operation":oid,"faction":"spacex","records":d})
 var slots=s.battles.slots(rosters)
 var everyone=0
 for roster in rosters:everyone+=roster.records.size()
 check(everyone>40 and slots.size()==everyone,"landed soldiers are eligible above the former side and global limits")
 var one=s.battles.battles["cap-battle-0"];var victim=rosters[0].records[0];var tickets=one.sides.redneck.tickets
 s.battles.loss(one.id,victim.id,"redneck");rosters[0].records.erase(victim);var immediate=s.battles.slots(rosters)
 check(not immediate.has(victim.id) and one.sides.redneck.tickets==tickets-1,"dead active ID is removed immediately without an immediate unbounded replacement wave")
 s=fresh();source="zone-2-0";target="zone-2-1"
 var destination=s.territories[target]
 var count_before=s.operations.size()
 s.request_reserves(destination,"spacex",15,22,"")
 check(s.operations.size()==count_before,"15 local soldiers suppress dispatch even against 22 opponents")
 s.request_reserves(destination,"spacex",14,22,"")
 check(s.operations.size()==count_before+1,"below the threshold a real road reserve is sent")
 s.request_reserves(destination,"spacex",14,22,"")
 check(s.operations.size()==count_before+1,"troops already assigned count toward the reinforcement threshold")
 s=fresh();id=s.reinforce(source,target,"spacex",4);o=s.operations[id]
 var truck=s.fleet.vehicles[o.vehicle_ids[0]]
 truck.status="Unloading";truck.position=s.territories[target].control
 var identities=o.soldiers.map(func(r):return r.id)
 o.soldiers[0].hp=29
 var preferred=s.exit_position(truck,0)
 s.vehicle_exit_locator=func(_v,point,_used):return Vector2.INF if point.is_equal_approx(preferred) else point
 s.fleet.arrive(truck)
 check(truck.passengers.size()==1 and o.soldiers.size()==1 and o.delivered==3 and o.soldiers[0].hp==29,"three free exits unload while the blocked wounded passenger waits")
 s.vehicle_exit_locator=Callable()
 s.fleet.arrive(truck)
 var arrived=s.territories[target].militia.filter(func(r):return r.id in identities)
 check(truck.passengers.is_empty() and arrived.size()==4 and arrived.any(func(r):return r.hp==29),"the last exit releases its original ID and wound exactly once")
 check(s.validate().is_empty(),"incremental unloading preserves roster and fleet invariants")
 print("WAR_EDGES failures=",failures);quit(failures)
