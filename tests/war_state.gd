extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
const State=preload("res://scripts/strategy/world_state.gd")
const B=preload("res://scripts/strategy/war_balance.gd")
var failures=0
func check(ok,msg):
 if ok:print("PASS ",msg)
 else:failures+=1;push_error("FAIL "+msg)
func fresh(seed_value=42):
 var d=Data.new();d.generate(seed_value);var s=State.new();s.setup(d);s.tick_interval=1000000;return s
func step(s,seconds):
 for i in range(ceili(seconds*2)):s.advance(.5)
func _initialize():call_deferred("run")
func run():
 var begun=Time.get_ticks_msec();var errors=[]
 for seed_value in range(1,101):
  var d=Data.new();d.generate(seed_value);var s=State.new();s.setup(d)
  if not d.investigation.validate().is_empty():errors.append([seed_value,"investigation"])
  if s.territories.size()!=26 or s.fleet.vehicles.size()!=75:errors.append([seed_value,"world/fleet"])
  for t in s.territories.values():
   if t.id=="frontier":continue
   if t.cells.size()!=9 or t.base.slots.size()!=3:errors.append([seed_value,t.id,"province"])
   if s.logistics.route(t.control,Vector2(400,440)).is_empty():errors.append([seed_value,t.id,"disconnected HQ"])
   for b in d.chunks[t.cell].buildings:
    if b.rect.intersects(t.base.parking) or b.rect.intersects(t.base.driveway) or b.rect.intersects(t.base.rect):errors.append([seed_value,t.id,"parking/home overlap"])
   for slot in t.base.slots:
    if not t.base.parking.encloses(Rect2(slot-Vector2(25,71),Vector2(50,142))):errors.append([seed_value,t.id,"Semi bay clearance"])
  if not s.validate().is_empty():errors.append([seed_value,s.validate()])
 check(errors.is_empty(),"100 seeds: 25 complete provinces, connected roads, accessible HQ/parking, no building overlap, finite fleet "+str(errors).left(1500))
 var s=fresh();var zone="zone-0-3";var dest="zone-0-4"
 var destroyed=s.fleet.available(zone,"infantry")[0];s.fleet.damage(destroyed.id,999)
 var treasury=s.factions.beaver.duplicate(true);var id=s.fleet.buy(zone,"infantry");var spec=B.MODELS.beaver_infantry
 check(id!="" and s.factions.beaver.cash==treasury.cash-spec.cash and s.factions.beaver.wood==treasury.wood-spec.wood and s.factions.beaver.industry==treasury.industry-spec.industry,"purchase atomically spends real faction resources and creates a unique vehicle")
 check(s.fleet.buy(zone,"supply")=="","parking capacity prevents uncontrolled fleet growth")
 var original=[]
 for r in s.territories[zone].militia:original.append(r.id)
 var donor_before=s.territories[zone].militia.size();var aid=s.reinforce(zone,dest,"beaver",6)
 check(aid!="" and s.territories[zone].garrison==donor_before-6 and s.territories[zone].garrison>=s.reserve_floor(s.territories[zone]),"dispatch boards real soldiers and preserves donor floor")
 var o=s.operations[aid];var receiving=s.territories[dest].garrison;var hp=o.soldiers[0].hp;o.soldiers[0].hp=23
 var transported=o.soldiers[0].id;step(s,1)
 check(s.territories[dest].garrison==receiving and o.soldiers.size()==6,"no reinforcement arrives or adds tickets before actual transport arrival")
 var snap=s.snapshot();var restored=State.new();restored.restore(snap.duplicate(true))
 check(restored.validate().is_empty() and restored.fleet.vehicles.size()==s.fleet.vehicles.size(),"save/restore mid-loading retains fleet and soldier accounting")
 step(s,180);step(restored,180)
 check(o.status=="Completed" and s.territories[dest].garrison>=receiving+6,"existing transport delivers real reserves at destination")
 for key in s.snapshot():
  if s.snapshot()[key]!=restored.snapshot()[key]:print("RESTORE_DIFF ",key)
 check(s.snapshot()==restored.snapshot(),"mid-trip restore continues deterministically including tickets, AI and wounds")
 var wounded=false
 for r in s.territories[dest].militia:
  if r.id==transported and r.hp==23:wounded=true
 check(wounded,"same soldier ID and wound survive boarding, transit, unload")
 step(s,180)
 check(s.fleet.available(zone,"infantry").size()==2,"surviving vehicles return to their assigned bays for reuse")
 s=fresh();var cars=s.fleet.available(zone,"infantry")
 for v in cars:v.status="Disabled"
 var count=s.territories[zone].garrison
 check(s.reinforce(zone,dest,"beaver",5)=="" and s.territories[zone].garrison==count,"soldiers and supply trucks cannot replace absent/occupied Infantry Transport")
 s=fresh();var aid2=s.reinforce(zone,dest,"beaver",6);var op=s.operations[aid2];var v=s.fleet.vehicles[op.vehicle_ids[0]]
 var ids=op.soldiers.map(func(r):return r.id);var receiving2=s.territories[dest].garrison
 s.fleet.damage(v.id,999);var losses=op.soldiers.size();s.fleet.damage(v.id,999)
 check(v.status=="Destroyed" and v.passengers.is_empty() and op.soldiers.size()==losses and s.territories[dest].garrison==receiving2,"destroying a loaded transport loses the shipment once; no instant reserves")
 check(s.validate().is_empty(),"wreck survivors retain unique records and wounds")
 s=fresh();var supply=s.dispatch_supply(zone,dest,"beaver");var d=s.deliveries[supply];var stock=s.territories[dest].stock
 s.fleet.damage(d.vehicle_id,999);step(s,100)
 check(d.status=="Failed" and s.territories[dest].stock==stock,"intercepted supply cargo never reaches recipient")
 s=fresh();var convoy=s.dispatch_supply(zone,dest,"beaver");d=s.deliveries[convoy];var same=d.vehicle_id;step(s,400)
 check(d.status=="Completed" and s.fleet.vehicles[same].status=="Parked","supply delivery returns the same physical asset")
 s=fresh();aid=s.reinforce(zone,dest,"beaver",6);o=s.operations[aid];s.change_owner(dest,"redneck");step(s,400)
 check(o.status=="Cancelled" and s.territories[zone].garrison==9 and s.validate().is_empty(),"recipient capture aborts transport and returns original passengers")
 s=fresh();s.reputation.redneck=20;s.trust.redneck=50;s.agreement("redneck","Military Access")
 var guard=s.security;var enemy="zone-0-0";guard.player_position=s.territories[enemy].control;guard.advance(.5)
 check(guard.allowed(enemy),"military access allows lawful local presence")
 s.treaties.clear();guard.advance(.5);var record=guard.record(enemy);record.state="Warn";record.warned_at=s.time
 check(not guard.hostile_player(enemy) and guard.pay(enemy,35),"guard warning and paid territorial pass precede hostility")
 guard.assault(enemy,guard.player_position)
 check(guard.hostile_player(enemy) and not guard.pay(enemy,100),"first attack immediately overrides permits and paid passage")
 check(not guard.may_chase("redneck",s.territories["zone-3-0"].control),"ordinary patrol cannot chase across hostile border")
 s.operations.demo={"id":"demo","target":"zone-3-0","status":"Assaulting"}
 check(guard.may_chase("redneck",s.territories["zone-3-0"].control,"demo"),"authorized invasion may cross its operation target boundary")
 s.operations.clear();s=fresh();var target="zone-2-1";var attacker="zone-1-1"
 s.territories[attacker].garrison=15;s.ensure_rosters()
 var operation=s.order("redneck",target,6,true)
 check(operation!="","funded assault uses finite troop transport")
 if operation!="":
  o=s.operations[operation];step(s,80)
  check(o.status=="Assaulting" and s.battles.battles.has(operation),"army opens local battle after transported troops arrive")
  if o.status=="Assaulting":
   var b=s.battles.battles[operation];var tickets=b.sides.redneck.tickets;var victim=o.soldiers.pop_back()
   s.battles.loss(operation,victim.id,"redneck");s.battles.loss(operation,victim.id,"redneck")
   check(b.sides.redneck.tickets==tickets-1,"one confirmed loss deducts a local ticket exactly once")
   var extra=s.soldier("redneck","extra");s.battles.join(operation,[extra],"redneck");s.battles.join(operation,[extra],"redneck");o.soldiers.append(extra)
   check(b.sides.redneck.tickets==tickets,"one delivered soldier adds one ticket exactly once")
   o.physical=true;var defenders=o.defenders.map(func(r):return r.id);step(s,500)
   check(defenders.all(func(id):return o.defenders.any(func(r):return r.id==id)),"physical battle authority suspends mathematical casualties")
 s=fresh();var legacy=s.snapshot();legacy.erase("fleet");legacy.erase("battles");legacy.erase("security")
 var migrated=State.new();migrated.restore(legacy)
 check(migrated.fleet.vehicles.size()==75 and migrated.validate().is_empty(),"v3 world migrates to one finite fleet without changing soldier identities")
 s=fresh();s.tick_interval=50
 for i in range(1728):s.advance(50)
 check(s.validate().is_empty() and s.operations.size()<=100 and s.news.size()<=160,"24 strategic hours preserve finite operations, fleet and identity invariants: "+str(s.validate()))
 print("WAR_STATE elapsed_ms=",Time.get_ticks_msec()-begun," failures=",failures)
 quit(failures)
