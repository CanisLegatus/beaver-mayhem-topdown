extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
const State=preload("res://scripts/strategy/world_state.gd")
var failures=0
var model
func check(ok,msg):
 if ok:print("PASS ",msg)
 else:failures+=1;push_error("FAIL "+msg)
func fresh():
 model=Data.new();model.generate(42);var s=State.new();s.setup(model);s.tick_interval=1000000;return s
func _initialize():call_deferred("run")
func run():
 var s=fresh();var a="zone-0-0";var b="zone-1-0";var guard=s.security
 guard.player_position=s.territories[a].control;guard.advance(.5)
 check(guard.memory("redneck").state=="Patrol","unobserved trespass does not start warning or dialogue")
 check(guard.observe("redneck","guard-A",guard.player_position),"one visible guard claims warning procedure")
 check(not guard.observe("redneck","guard-B",guard.player_position),"second guard cannot duplicate procedure")
 guard.warned("redneck");var deadline=guard.memory("redneck").deadline
 guard.player_position=s.territories[b].control;s.advance(2)
 check(guard.memory("redneck").deadline==deadline and guard.memory("redneck").active,"same-faction province transition preserves original deadline")
 guard.player_position=s.territories["zone-0-3"].control;s.advance(1)
 check(not guard.memory("redneck").active and not guard.hostile_faction("redneck") and guard.memory("redneck").suspicion>0,"compliant departure ends enforcement and retains suspicion")
 guard.player_position=s.territories[a].control;guard.observe("redneck","guard-B",guard.player_position);guard.warned("redneck")
 check(guard.memory("redneck").intrusions==2 and guard.memory("spacex").intrusions==0,"return respects faction memory; factions remain independent")
 var original=guard.memory("redneck").deadline;s.advance(4)
 check(guard.memory("redneck").guard=="","unloaded/dead guard lease expires")
 guard.observe("redneck","guard-C",guard.player_position)
 check(guard.memory("redneck").deadline==original,"replacement guard retains warning deadline")
 s.advance(20)
 check(guard.hostile_faction("redneck"),"ignored warning becomes faction hostility")
 guard.player_position=s.territories["zone-0-3"].control;s.advance(500)
 check(not guard.hostile_faction("redneck") and guard.memory("redneck").suspicion==0,"old hostility and suspicion expire after long quiet absence")
 guard.assault(a,Vector2(1000,1000));s.reputation.redneck=50
 check(guard.hostile_player(b),"local assault remains hostile throughout faction despite friendly global reputation")
 guard.assault(a,guard.player_position,"beaver")
 check(guard.hostile_faction("beaver"),"attacked allied guard retains faction hostility even in another owner's province")
 check(not guard.may_chase("redneck",s.territories["zone-0-3"].control),"territorial movement admission stays independent of shooting")
 var count=model.investigation.people.size();var refs_ok=true;var sellers={}
 for p in model.investigation.people.values():
  refs_ok=refs_ok and p.has("faction") and model.civilians.buildings.has(p.home_building) and model.civilians.buildings.has(p.workplace)
  if p.get("service","")!="":sellers[p.service]=sellers.get(p.service,0)+1
 model.civilians.bootstrap()
 check(count==model.investigation.people.size() and refs_ok,"entire world population has stable IDs, homes/work and no regeneration duplicates")
 check(sellers.get("tavern",0)>=25 and sellers.get("workshop",0)>=25 and sellers.get("armory",0)>=25,"all provinces have three physical services with persistent sellers")
 var resident=model.investigation.people.values().filter(func(p):return p.id.begins_with("citizen-"))[0]
 var resident_id=resident.id;var old_home=resident.home_building;model.civilians.buildings[old_home]["destroyed"]=true;model.civilians.assign(resident)
 check(resident.id==resident_id and resident.home_building!=old_home and model.civilians.usable(resident.home_building),"destroyed home is reassigned without losing resident identity")
 model.civilians.buildings[old_home].destroyed=false
 var vendor
 for p in model.investigation.people.values():
  if p.get("service","")=="tavern":vendor=p;break
 s.time=100;vendor.position=model.civilians.work_point(vendor)
 check(model.civilians.available(vendor,s),"vendor works only at actual service post during working period")
 var vendor_zone=s.key(vendor.home_cell);var old_owner=s.territories[vendor_zone].owner;s.change_owner(vendor_zone,"spacex" if old_owner!="spacex" else "beaver")
 model.civilians.goal(vendor,s)
 check(model.civilians.available(vendor,s) and vendor.task=="Work","occupation preserves local home/work schedule without mandatory evacuation")
 s.change_owner(vendor_zone,old_owner)
 vendor.position+=Vector2(200,0)
 check(not model.civilians.available(vendor,s),"absent vendor cannot sell remotely")
 s.time=400
 model.civilians.goal(vendor,s)
 check(not model.civilians.available(vendor,s) and vendor.task in ["Home","Going home"],"vendor goes home outside work period")
 s=fresh();var t=s.territories[a];var old=t.owner;s.change_owner(a,"spacex")
 check(s.styles.at(t.bounds.position+Vector2(50,50))==old,"capture preserves initial old appearance")
 for i in range(10):s.advance(.5)
 check(s.styles.at(t.bounds.position+Vector2(50,50))=="spacex" and s.styles.at(t.bounds.get_center())==old,"conversion starts at edges while central tiles retain old style")
 var saved=s.snapshot().duplicate(true);var restored=State.new();restored.restore(saved)
 check(restored.territories[a].visual_tiles==t.visual_tiles,"partial visual conversion survives save/restore")
 s.change_owner(a,"beaver")
 for i in range(300):s.advance(.5)
 check(t.visual_tiles.all(func(f):return f=="beaver"),"recapture converges to new owner without changing infrastructure")
 check(s.leaders.records.size()==3 and s.leaders.records.values().map(func(r):return r.id).size()==3,"three unique global leaders exist")
 var elder=s.leaders.records.elder;var before=elder.position;elder.travel_at=0;s.advance(10)
 check(elder.position!=before and elder.route.all(func(point):return s.territories[s.key(Vector2i(point/800))].owner==elder.faction),"leader travels only through its own permitted territories")
 var musk=s.leaders.records.musk
 var in_rosters=false
 for territory in s.territories.values():
  for r in territory.militia:in_rosters=in_rosters or r.id==musk.id
 check(not in_rosters,"original Musk has one independent leader record, outside dispatch rosters")
 musk.hp=33;var id=musk.id;s.leaders.bootstrap()
 check(s.leaders.records.musk.id==id and s.leaders.records.musk.hp==33,"leader bootstrap preserves original ID and wounds")
 musk.alive=false;musk.hp=0;s.leaders.bootstrap()
 check(not musk.alive and musk.hp==0,"dead leader cannot respawn through generation")
 saved=s.snapshot().duplicate(true);restored=State.new();restored.restore(saved)
 check(not restored.leaders.records.musk.alive and restored.validate().is_empty(),"leader death and world accounting persist")
 s=fresh();var old_position=Vector2(3500,5100)
 s.import_patrols({"old-unique-musk":{"kind":"musk","dead":false,"group":"chunk-4-6","position":old_position,"hp":33,"waves":1,"cooldowns":{"orbital_clock":7.0}}})
 check(s.leaders.records.musk.id=="old-unique-musk" and s.leaders.records.musk.hp==33 and s.leaders.records.musk.position==old_position and s.leaders.records.musk.faction=="spacex","legacy original Musk retains identity, wounds, position and faction when adopted as leader")
 check(s.leaders.records.musk.waves==1 and s.leaders.records.musk.cooldowns.orbital_clock==7.0,"legacy Musk ability counters and cooldowns persist")
 s=fresh();s.import_patrols({"old-dead-musk":{"kind":"musk","dead":true,"group":"chunk-4-6","position":old_position,"hp":0}})
 check(not s.leaders.records.musk.alive,"legacy dead Musk is not regenerated by the leader migration")
 print("LIVING_WORLD failures=",failures," population=",count);quit(failures)
