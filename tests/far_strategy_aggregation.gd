extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
const State=preload("res://scripts/strategy/world_state.gd")
const Trip=preload("res://scripts/strategy/strategic_trip.gd")
var failures=0
var checks=0
func check(ok,msg):
 checks+=1
 if ok:print("PASS ",msg)
 else:failures+=1;push_error("FAIL "+msg)
func fresh():
 var d=Data.new()
 d.generate(42)
 var s=State.new()
 s.setup(d)
 s.tick_interval=1000000.0
 s.local_simulation_center=Vector2(40000,40000)
 s.local_simulation_radius=1700
 return [d,s]
func step(s,seconds):
 for i in range(ceili(seconds*2)):s.advance(.5)
func _initialize():call_deferred("run")
func run():
 var fixture=fresh()
 var s=fixture[1]
 var source="zone-0-3";var destination="zone-0-4"
 var militia=s.territories[source].militia[0]
 var untouched=militia.position
 var remote=s.reinforce(source,destination,"beaver",6)
 check(remote!="","remote reinforcement reserves a real truck")
 var o=s.operations[remote]
 var original=o.soldiers[0].id
 o.soldiers[0].hp=23
 var v=s.fleet.vehicles[o.vehicle_ids[0]]
 for i in range(90):
  if v.has("far_trip"):break
  step(s,.5)
 step(s,.5)
 check(v.status=="Traveling" and v.has("far_trip"),"far soldiers board and a remote convoy has an ETA")
 var held=v.position;var held_index=v.index
 var marker=s.fleet.peek_pose(v)
 check(not marker.is_equal_approx(held),"map can project progress without changing physical position")
 step(s,1.0)
 check(held==v.position and held_index==v.index and not marker.is_equal_approx(s.fleet.peek_pose(v)),"ETA advances with strategic time; waypoint and pose are not written every tick")
 check(militia.position==untouched and s.pending_patrols.is_empty(),"no patrol queue or movement outside the locality")
 var snapshot=s.snapshot()
 var restored=State.new()
 restored.restore(snapshot)
 restored.local_simulation_center=s.local_simulation_center
 restored.local_simulation_radius=s.local_simulation_radius
 var restored_v=restored.fleet.vehicles[v.id]
 check(restored.fleet.peek_pose(restored_v).is_equal_approx(s.fleet.peek_pose(v)),"save retains ETA pose and truck identity")
 s.local_simulation_center=s.fleet.peek_pose(v)
 check(s.fleet.materialize_local(v) and not v.has("far_trip") and v.position.is_equal_approx(s.local_simulation_center),"approaching the convoy materializes the same truck at its current progress")
 s.local_simulation_center=Vector2(40000,40000)
 step(s,210);step(restored,210)
 var survivors=s.territories[destination].militia
 check(o.status=="Completed" and survivors.filter(func(r):return r.id==original and r.hp==23).size()==1,"remote unload writes each original soldier and wounds once")
 check(s.fleet.vehicles[v.id].status=="Parked" and restored_v.status=="Parked" and s.validate().is_empty() and restored.validate().is_empty(),"ETA return parks the same asset; both saved and materialized paths preserve invariants")
 fixture=fresh();s=fixture[1]
 var supply=s.dispatch_supply(source,destination,"beaver")
 var d=s.deliveries[supply]
 step(s,4)
 check(s.fleet.vehicles[d.vehicle_id].has("far_trip"),"supply truck moves under same ETA model")
 s.change_owner(destination,"redneck")
 step(s,150)
 check(d.status=="Failed" and s.validate().is_empty(),"changed recipient ownership is reconciled without phantom supplies")
 fixture=fresh();s=fixture[1]
 var boss=s.leaders.records.musk
 var boss_start=boss.position
 boss.route=[boss_start+Vector2(350,0)];boss.route_index=0
 step(s,1.0)
 check(boss.has("far_trip") and boss.position==boss_start and boss.route_index==0,"a named leader's remote journey uses a deadline, not waypoint ticks")
 step(s,8)
 check(not boss.has("far_trip") and boss.position!=boss_start and boss.alive,"the same named leader arrives once with preserved identity")
 var supply_start=s.territories[destination].control
 s.deliveries.legacy={"id":"legacy","faction":"beaver","source":destination,"destination":destination,"position":supply_start,"route":[supply_start+Vector2(450,0)],"index":0,"status":"Traveling","hp":120.0,"cargo":20.0,"physical":false,"assisted":0.0,"distance":0.0}
 step(s,1.0)
 check(s.deliveries.legacy.has("far_trip") and s.deliveries.legacy.position==supply_start,"vehicle-less legacy shipment also stops updating its far pose")
 step(s,8)
 check(s.deliveries.legacy.status=="Completed","legacy supply transfer still fires its arrival event")
 fixture=fresh();s=fixture[1]
 var assault=s.order("redneck","zone-2-1",6,true)
 check(assault!="","strategic assault fixture dispatched")
 if assault!="":
  o=s.operations[assault]
  step(s,90)
  check(o.status=="Assaulting" and o.get("far_battle",false),"remote siege stays open for the intervention window")
  if o.status=="Assaulting":
   var battle_position=o.soldiers[0].position
   var waiting_hp=o.soldiers[0].hp
   step(s,4)
   check(o.soldiers[0].position==battle_position and o.soldiers[0].hp==waiting_hp,"remote siege does not move infantry or simulate combat substeps")
   var old_roster=o.soldiers.map(func(r):return r.id)
   s.local_simulation_center=s.territories[o.target].control
   s.prepare_operation_area(o)
   check(not o.has("far_battle") and o.soldiers.map(func(r):return r.id)==old_roster,"approaching a siege arranges existing combatants instead of cloning")
   o.physical=true;o.remaining=0;step(s,1)
   check(o.status=="Assaulting" and o.soldiers[0].hp==waiting_hp,"physical battle is authoritative even when intervention clock has ended")
   s.local_simulation_center=Vector2(40000,40000)
   o.physical=false;step(s,1)
   check(o.status in ["Completed","Failed"] and s.battles.battles[o.id].status=="Ended" and s.validate().is_empty(),"one aggregate resolution commits winner, losses and ticket consistency")
 print("FAR_STRATEGY checks=",checks," failures=",failures)
 quit(failures)
