extends SceneTree
# Opt-in: prove accelerated strategic calculations against the ordinary
# route solver and previous economic cohort on the packaged V7 game.
const Game=preload("res://scripts/game.gd")
const Search=preload("res://scripts/strategy/road_search.gd")
var failures:=0
var checks:=0

func _initialize()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL ",label)
func old_allowed(s,faction:String,allow_target:String="",allow_origin:String="")->Dictionary:
 var allowed={}
 if faction!="":
  for zone:String in s.territories:
   if zone in [allow_target,allow_origin] or s.access(faction,s.territories[zone].owner):allowed[zone]=true
  if allowed.is_empty():allowed[""]=true
 allowed.make_read_only()
 return allowed
func old_supply(s)->Array:
 var queries=[]
 for faction:String in s.FACTIONS:
  var capital=""
  var strength=-1
  var zones={}
  for t:Dictionary in s.territories.values():
   if t.owner!=faction:continue
   zones[t.id]=t.control
   var score:int=t.garrison+s.level(t,"workshop")*5
   if score>strength:capital=t.id;strength=score
  if capital!="":queries.append({"capital":capital,"position":zones[capital],"zones":zones,"allowed":old_allowed(s,faction)})
 return queries
func old_fleet_ai(s)->void:
 for t:Dictionary in s.territories.values():
  if t.id=="frontier" or t.status=="Contested" or t.owner=="outcast":continue
  var budget:Dictionary=s.factions[t.owner]
  if budget.cash<500 or budget.wood<180 or budget.industry<80:continue
  for role:String in ["infantry","supply"]:
   var count:=0
   for v:Dictionary in s.fleet.vehicles.values():
    if v.home==t.id and v.role==role and v.status!="Destroyed":count+=1
   if count<(2 if role=="infantry" else 1):s.fleet.buy(t.id,role);break
func _stats(data:Array)->Array:
 data.sort()
 return [data[ceili(data.size()*.50)-1],data[ceili(data.size()*.95)-1],data[-1]]

func _run()->void:
 if "--district-identity-v7" not in OS.get_cmdline_user_args():push_error("Pass -- --district-identity-v7");quit(2);return
 var g=Game.new()
 root.add_child(g)
 var deadline:=Time.get_ticks_msec()+120000
 while not is_instance_valid(g.player) and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.player):push_error("V7 entry failed");quit(1);return
 var s=g.strategy.state
 var roads:Dictionary=s.logistics.roads
 var previous:Script=Search
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--reference-search="):previous=load(arg.trim_prefix("--reference-search="))
 var start_us:=0
 var camp_times=[[],[]]
 var supply_times=[[],[]]
 var fleet_times=[[],[]]
 var finite:=0
 var unreachable:=0
 var camps:Array=s.territories.frontier.camps.values()
 print("R28_WAR_EXACT_FIXTURE roads=",roads.points.size()," camps=",camps.size()," fleet=",s.fleet.vehicles.size())
 # Half-open policy comparison incl. neutral origin override, capture, and
 # exact treaty expiry, then real authored roads and all original camps.
 for policy in 4:
  s.time=float(policy)*10.
  s.treaties.clear()
  if policy>0:s.treaties[s.pair("outcast","redneck")]={"until":20.,"kinds":["Military Access"],"kind":"Military Access"}
  if policy>1:s.treaties[s.pair("outcast","beaver")]={"until":100.,"kinds":["Alliance"],"kind":"Alliance"}
  if policy==3:
   var target:String=camps[0].target
   s.territories[target].owner="outcast"
  for i in 200:
   var qa:Array
   var qb:Array
   for repeat in 2:
    var direction:bool=(i+repeat)%2==0
    start_us=Time.get_ticks_usec()
    if direction:qa=old_supply(s)
    else:qb=s.logistics.supply_queries(s)
    supply_times[int(not direction)].append(Time.get_ticks_usec()-start_us)
   check(qa==qb and var_to_bytes(qa)==var_to_bytes(qb),"exact capital/stock policy ordering")
  for camp:Dictionary in camps:
   var dest:Dictionary=s.territories[camp.target]
   var req:Dictionary=s.logistics.request(camp.position,dest.control,"outcast",camp.target)
   check(req.allowed==old_allowed(s,"outcast",camp.target),"current borders and treaties")
   var old:PackedVector2Array
   var candidate:PackedVector2Array
   for pass_index in 2:
    var reference_now:bool=(pass_index+policy)%2==0
    start_us=Time.get_ticks_usec()
    if reference_now:old=previous.route(roads,req)
    else:candidate=s.logistics.frontier_raid_route(camp.position,dest.control,"outcast",camp.target)
    camp_times[int(not reference_now)].append(Time.get_ticks_usec()-start_us)
   check(old==candidate and var_to_bytes(old)==var_to_bytes(candidate),"exact camp road "+camp.id)
   var again:PackedVector2Array=s.logistics.frontier_raid_route(camp.position,dest.control,"outcast",camp.target)
   check(again==candidate,"same-policy cached path")
   if not again.is_empty():
    again[0]=Vector2.INF
    check(s.logistics.frontier_raid_route(camp.position,dest.control,"outcast",camp.target)==candidate,"cache is not externally mutable")
   if candidate.is_empty():unreachable+=1
   else:finite+=1
 # Use the same ordered purchases, foreign-owned parked fleet, destroyed
 # vehicles, reduced budgets and contested districts in both implementations.
 for v:Dictionary in s.fleet.vehicles.values():
  if v.slot==1 and v.faction!="outcast":v.status="Destroyed"
 for t:Dictionary in s.territories.values():
  if t.id!="frontier" and int(t.zone.x)%3==0:t.status="Contested"
 var base_fleet:Dictionary=s.fleet.vehicles.duplicate(true)
 var base_factions:Dictionary=s.factions.duplicate(true)
 var serial:int=s.serial
 for i in 64:
  var results:Array=[{},{}]
  for repeat in 2:
   var old_case:bool=(i+repeat)%2==0
   s.fleet.vehicles=base_fleet.duplicate(true);s.factions=base_factions.duplicate(true);s.serial=serial;s.fleet.last_error=""
   start_us=Time.get_ticks_usec()
   if old_case:old_fleet_ai(s)
   else:s.fleet.ai_tick()
   var idx:=int(not old_case)
   fleet_times[idx].append(Time.get_ticks_usec()-start_us)
   results[idx]={"fleet":s.fleet.vehicles,"factions":s.factions,"serial":s.serial,"error":s.fleet.last_error}
  check(results[0]==results[1] and var_to_bytes(results[0])==var_to_bytes(results[1]),"ordered exact purchases and resources")
 check(finite>0,"real camp routes found")
 check(s.logistics.frontier_routes.size()<=s.logistics.FRONTIER_ROUTE_SLOTS,"route cache bounded")
 print("R28_WAR_EXACT paths_found=",finite," unreachable=",unreachable," p50/p95/max(us)")
 print("R28_WAR_RAIDROUTES old=",_stats(camp_times[0])," candidate=",_stats(camp_times[1]))
 print("R28_WAR_SUPPLY_QUERIES old=",_stats(supply_times[0])," candidate=",_stats(supply_times[1]))
 print("R28_WAR_FLEET_ECON old=",_stats(fleet_times[0])," candidate=",_stats(fleet_times[1]))
 print("R28_WAR_EXACT ",checks-failures,"/",checks)
 g.queue_free()
 await process_frame
 await process_frame
 quit(failures)
