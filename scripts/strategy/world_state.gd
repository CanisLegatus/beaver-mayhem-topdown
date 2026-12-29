extends RefCounted
signal troops_disembarked(position:Vector2)
# Pure persistent simulation. Scene lifetime never owns strategic truth.
const FACTIONS=["beaver","redneck","spacex","outcast"]
const Outcasts=preload("res://scripts/strategy/outcasts.gd")
const FACTION_BUDGET={"cash":650.0,"wood":350.0,"industry":120.0,"tech":0,"research":0.0,"income":0.0,"expenses":0.0,"intent":"Growth","last_diplomacy":0.0}
const BUILDINGS={"fort":{"cash":120,"wood":60,"time":120.0},"barracks":{"cash":100,"wood":35,"time":120.0},"workshop":{"cash":90,"wood":30,"time":100.0},"resource":{"cash":80,"wood":20,"time":90.0},"technology":{"cash":180,"wood":40,"time":180.0}}
const AGREEMENT_MIN={"Non-Aggression":0,"Trade":10,"Military Access":15,"Alliance":45,"Joint Operation":25}
const HOSTILE_THRESHOLD=-15
const W=preload("res://scripts/strategy/war_balance.gd")
const Trip=preload("res://scripts/strategy/strategic_trip.gd")
const COLORS={"beaver":Color("77b58a"),"redneck":Color("d59759"),"spacex":Color("72b7dc"),"outcast":Color("19181e"),"neutral":Color("777e78")}
var seed_value=1
var pending_patrols={}
var local_simulation_zones={}
var local_simulation_center=Vector2.INF
var local_simulation_radius=1700.0

func simulates_position(pos:Vector2)->bool:
 return not local_simulation_center.is_finite() or (pos.is_finite() and pos.distance_squared_to(local_simulation_center)<=local_simulation_radius*local_simulation_radius)

func simulates_province(id:String)->bool:
 return not local_simulation_center.is_finite() or local_simulation_zones.has(id)
var pending_reserves={}
var perf_timings
var time=0.0
var tick_interval=50.0
var accumulator=0.0
var serial=0
var capture_duration=75.0
var territories={}
var adjacency={}
var factions={}
var operations={}
var treaties={}
var reputation={"beaver":35,"redneck":-35,"spacex":-45}
var trust={"beaver":30,"redneck":0,"spacex":0}
var rewards={}
var news=[]
var intel={}
var achievements={}
var target={}
var fear={"beaver":0,"redneck":0,"spacex":0}
var negotiations={}
var logistics=preload("res://scripts/strategy/logistics.gd").new()
var streets=preload("res://scripts/strategy/street_life.gd").new()
var living=preload("res://scripts/strategy/living_world.gd").new()
var deliveries={}
var fleet=preload("res://scripts/strategy/fleet.gd").new()
var battles=preload("res://scripts/strategy/battle_tickets.gd").new()
var styles=preload("res://scripts/strategy/territory_style.gd").new()
var leaders=preload("res://scripts/strategy/leaders.gd").new()
var security=preload("res://scripts/strategy/security.gd").new()
const CivicLaw=preload("res://scripts/strategy/civic_law.gd")
var civic_law:=CivicLaw.new()
var civic_enabled:=false
var civic_sites:Dictionary={}
# Only a runtime that can dispatch, chase and negotiate should enable this.
var response_door:=Vector2.INF
const Dispatch=preload("res://scripts/strategy/civic_dispatch.gd")
var civic_dispatch_ready:=false
var motion=preload("res://scripts/strategy/soldier_motion.gd").new()
var exit_locator=Callable()
var vehicle_exit_locator=Callable()
var siege_step=Callable()
var demand_clock=0.0
var contracts=preload("res://scripts/strategy/contracts.gd").new()
var rng=RandomNumberGenerator.new()
var generation=1
var province_count=5
var province_offset=0
const Topology=preload("res://scripts/world/province_topology.gd")
var topology=Topology.new(1)
func setup(model):
 motion.setup(self)
 var sites:Variant=model.get("civic_sites")
 civic_sites=sites if sites is Dictionary else {}
 civic_enabled=not civic_sites.is_empty()
 civic_dispatch_ready=false
 generation=model.generation
 topology=preload("res://scripts/strategy/geography.gd").topology(model)
 province_count=model.province_count;province_offset=model.province_offset
 seed_value=model.world_seed;rng.seed=seed_value
 for f in FACTIONS:factions[f]=FACTION_BUDGET.duplicate()
 if civic_enabled:
  for f:String in CivicLaw.DEFAULT_FACTIONS:
   reputation[f]=0;trust[f]=0
 Outcasts.register(self)
 _bind_civic_law({})
 territories=preload("res://scripts/strategy/geography.gd").territories(model)
 _fill_population_defaults()
 styles.setup(self)
 logistics.setup(model,self)
 streets.setup(self)
 var connected:Dictionary=logistics.province_components(territories) if generation>=Topology.EXPERIMENT else {}
 for t in territories.values():
  adjacency[t.id]=[]
  if t.id=="frontier":continue
  for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
   var z=t.zone+d;var id="zone-%d-%d"%[z.x,z.y]
   if not territories.has(id):continue
   if generation>=Topology.EXPERIMENT:
    if connected.has(t.id) and connected.has(id) and connected[t.id]==connected[id]:adjacency[t.id].append(id)
   elif not logistics.route(t.control,territories[id].control).is_empty():adjacency[t.id].append(id)
 target={"id":"trump-unique","position":model.trump.position,"cell":model.trump.cell,"home":model.trump.position,"home_cell":model.trump.cell,"state":"At Residence","owner":territories[key(model.trump.cell)].owner,"escort":"","destination":"","last_move":0.0,"route":[],"route_index":0,"physical":false,"transport_hp":180.0,"guards":[],"raid_cooldown":300.0}
 if generation==5:Outcasts.establish(self,model)
 if generation>=model.WIDE_FRONTIER_GENERATION:Outcasts.seed_frontier(self,model)
 living.setup(model,self)
 logistics.supply(self)
 ensure_rosters()
 fleet.setup(self);fleet.bootstrap();battles.setup(self);security.setup(self)
 leaders.setup(self);leaders.bootstrap()
 refresh_economy_display()
 event("%d provinces established. Each province contains %dx%d chunks and a central headquarters."%[territories.size()-1,topology.province_cells,topology.province_cells])
func _fill_population_defaults()->void:
 # Population is a per-sector input knob, not a population-wide AI roster.
 if not civic_enabled:return
 for t:Dictionary in territories.values():
  if not t.has("population_density"):t.population_density=0.0 if t.id=="frontier" else 1.0

func key(cell:Vector2i)->String:return topology.province(cell)
func has_outcast_occupation(id:String)->bool:
 var t=territories.get(id,{})
 return id!="frontier" and t.get("owner","")==Outcasts.ID and t.get("outcast_occupation",false)==true
func place(id)->String:
 var t=territories[id]
 return "%s · province %d/%d"%[t.district,t.zone.x+1,t.zone.y+1] if id!="frontier" else "Border wilderness"
func neighbors(id):return adjacency.get(id,[])
func pair(a,b)->String:return a+":"+b if a<b else b+":"+a
func has_agreement(f,kind)->bool:
 var treaty=treaties.get(pair("player",f),{})
 return treaty.get("until",0.0)>time and kind in treaty.get("kinds",[treaty.get("kind","")])
func pact(a,b):return treaties.get(pair(a,b),{}).get("until",0.0)>time
func allied(a,b)->bool:
 return a==b or (pact(a,b) and "Alliance" in treaties[pair(a,b)].get("kinds",[treaties[pair(a,b)].get("kind","")]))
func access(a,b)->bool:
 if a==b or b=="neutral":return true
 var q=treaties.get(pair(a,b),{})
 if q.get("until",0)<=time:return false
 for kind in q.get("kinds",[q.get("kind","")]):
  if kind in ["Alliance","Military Access","Joint Operation"]:return true
 return false
func hostile(a,b)->bool:
 if a=="bandits" or b=="bandits":return "player" in [a,b]
 if a==b or a=="neutral" or b=="neutral":return false
 if a=="player" or b=="player":
  # Civic standing can restrict services, but is not a switch for
  # ordinary soldiers to attack. The dedicated police response owns that.
  if civic_enabled and civic_dispatch_ready:return false
  var f=b if a=="player" else a
  return reputation.get(f,0)<HOSTILE_THRESHOLD and not pact("player",f)
 return not pact(a,b)
func _bind_civic_law(data:Dictionary)->void:
 if not civic_enabled:return
 for f:String in CivicLaw.DEFAULT_FACTIONS:
  if not reputation.has(f):reputation[f]=0
  if not trust.has(f):trust[f]=0
 civic_law.bind_standing(reputation)
 civic_law.restore(data)

func record_player_crime(zone:String,kind:String,confirmed:bool,aggressive:=false,faction:="",incident_id:="",position:=Vector2.INF)->Dictionary:
 if not civic_enabled or not confirmed:return {}
 var owner:=faction if CivicLaw.DEFAULT_FACTIONS.has(faction) else str(territories.get(zone,{}).get("owner",""))
 if owner=="" or (zone=="frontier" and not CivicLaw.DEFAULT_FACTIONS.has(faction)):return {}
 var result:=civic_law.record_crime(owner,kind,true,aggressive,incident_id)
 if result.is_empty():return result
 if aggressive:
  treaties.erase(pair("player",owner))
  if not civic_dispatch_ready:
   # Until a dispatcher is present, witnessed player attacks still get
   # the existing short guard reaction. This does not set the warrant.
   security.legacy_attack_lease(owner,position if position.is_finite() else security.player_position)
 return result

func clear_player_warrants()->void:
 if not civic_enabled:return
 civic_law.on_death()
 security.clear_enforcement()

func civic_services_allowed(zone:String)->bool:
 if not civic_enabled or zone=="frontier" or not territories.has(zone):return false
 var faction:=str(territories[zone].owner)
 return civic_law.may_enter(faction) and civic_law.may_use_services(faction)

func event(text):
 news.append({"time":time,"text":text})
 if news.size()>160:news.pop_front()
func observe(id):
 var t=territories[id]
 var known_garrison=t.garrison
 for o in operations.values():
  if o.target==id and o.status in ["Assaulting","Garrison"]:known_garrison+=o.defenders.size()
 intel[id]={"owner":t.owner,"status":t.status,"garrison":known_garrison,"buildings":t.buildings.duplicate(true),"time":time}
func reward(f,id,amount):
 if rewards.has(id):return
 rewards[id]=true;reputation[f]=clampi(reputation[f]+amount,-100,100);trust[f]=clampi(trust[f]+maxi(1,amount/2),0,100)
func aggression(f):
 if not factions.has(f):return
 fear[f]=mini(100,fear[f]+4)
 reputation[f]=maxi(-100,reputation[f]-8);trust[f]=maxi(0,trust[f]-12)
 treaties.erase(pair("player",f))
func agreement(f,kind)->bool:
 var minimum=AGREEMENT_MIN
 if not minimum.has(kind) or reputation[f]<minimum[kind] or trust[f]<5:return false
 var previous=treaties.get(pair("player",f),{})
 var kinds=previous.get("kinds",[]) if previous.get("until",0.0)>time else []
 if kind not in kinds:kinds.append(kind)
 treaties[pair("player",f)]={"kind":kind,"kinds":kinds,"until":time+1800.0}
 if kind in ["Military Access","Alliance","Joint Operation"]:
  for id in territories:
   if territories[id].owner==f:observe(id)
 event("Player signed "+kind+" with "+f);return true
func level(t,building)->int:return int(t.buildings.get(building,{}).get("level",0))
func fort_strength(t)->float:
 var b=t.buildings.get("fort",{})
 return float(b.get("level",0))*float(b.get("hp",0))/100.0
func build(id,kind,f)->bool:
 if not territories.has(id) or not BUILDINGS.has(kind):return false
 var t=territories[id];var budget=factions[f];var cost=BUILDINGS[kind]
 if not t.buildable or t.owner!=f or not t.queue.is_empty() or level(t,kind)>=3 or budget.cash<cost.cash or budget.wood<cost.wood:return false
 budget.cash-=cost.cash;budget.wood-=cost.wood
 t.queue.append({"kind":kind,"remaining":cost.time})
 return true
func repair(id,f)->bool:
 var t=territories[id]
 if t.owner!=f or not t.buildings.has("fort") or t.buildings.fort.hp>=100 or factions[f].cash<40:return false
 factions[f].cash-=40;t.buildings.fort.hp=100;t.buildings.fort.erase("segments");event(f+" repaired a fort at "+id);return true
func can_attack(f,id)->bool:
 if id=="frontier" or not territories.has(id) or not hostile(f,territories[id].owner):return false
 for n in neighbors(id):
  if territories[n].owner==f and territories[n].garrison>=4:return true
 return false
func order(f,id,size=6,paid=false)->String:
 fleet.last_error=""
 if size<1 or size>12 or not can_attack(f,id):return ""
 for existing in operations.values():
  if existing.target==id and existing.status not in ["Completed","Failed","Cancelled"]:return ""
 var budget=factions[f]
 if budget.cash<size*14 or budget.wood<size*3:return ""
 var active=0
 for o in operations.values():
  if o.faction==f and o.status not in ["Completed","Failed","Cancelled"]:active+=1
 if active>=2:return ""
 var source=""
 for n in neighbors(id):
  if territories[n].owner==f and territories[n].militia.size()-size>=reserve_floor(territories[n]) and territories[n].supplied and (f==Outcasts.ID or fleet.capacity(n)>=size):source=n;break
 if source=="":fleet.last_error="No free Infantry Transport or insufficient real reserves";return ""
 var march_route=logistics.route(territories[source].control,territories[id].control,f,id)
 if march_route.is_empty():return ""
 budget.cash-=size*14;budget.wood-=size*3;territories[source].garrison-=size;territories[source].stock=maxf(0,territories[source].stock-size*4)
 var soldiers=[]
 for i in range(size):
  if not territories[source].militia.is_empty():
   var soldier_record=territories[source].militia.pop_back()
   battles.withdraw("patrol:"+source,soldier_record.id,soldier_record.get("faction",f))
   soldiers.append(soldier_record)

 return begin_assault(f,source,id,soldiers,territories[source].control,march_route,paid,size*14)

func begin_assault(f,source,id,soldiers:Array,position:Vector2,march_route,paid=false,cost=0)->String:
 serial+=1
 var oid="operation-%d"%serial
 operations[oid]={"id":oid,"faction":f,"source":source,"target":id,"paid":paid,"cost":cost,"status":"Traveling","remaining":50.0,"soldiers":soldiers,"defenders":[],"physical":false,"outcome":"","position":position,"morale":1.0,"supply":1.0,"route":Array(march_route),"route_index":0,"purpose":"assault","destination":id}
 if f!=Outcasts.ID:bind_troop_vehicles(operations[oid],march_route)
 leaders.consider_raid(operations[oid])
 event(f+" prepares an assault on "+id);return oid
func advance(dt,defer_background=false):
 var began=Time.get_ticks_usec() if perf_timings else 0
 advance_motors(dt)
 began=measure_phase("motors",began)
 time+=dt;accumulator+=dt
 fleet.refresh_route_rules(self)
 living.advance(self,dt,defer_background)
 began=measure_phase("living",began)
 leaders.advance(dt)
 began=measure_phase("leaders",began)
 styles.advance()
 security.advance(dt)
 began=measure_phase("security_styles",began)
 if civic_dispatch_ready:Dispatch.step(self)
 fleet.advance(dt,defer_background,true)
 began=measure_phase("fleet",began)
 advance_defense(dt,defer_background)
 Outcasts.advance_patrols(self,dt)
 began=measure_phase("defense",began)
 advance_deliveries(dt)
 measure_phase("deliveries",began)
 target.raid_cooldown=maxf(0,target.get("raid_cooldown",300.0)-dt)
 advance_transport(dt)
 if target.state=="Awaiting Transfer" and time-target.last_move>=120:
  target.state="At Residence";target.position=target.home;target.cell=target.home_cell;target.owner=territories[key(target.cell)].owner
  event("The Roadster returned: more woodland paperwork is required.")
 for t in territories.values():
  if not t.queue.is_empty() and t.sabotaged_until<=time and t.base_hp>0:
   t.queue[0].remaining-=dt
   if t.queue[0].remaining<=0:
    var kind=t.queue.pop_front().kind
    t.buildings[kind]={"level":level(t,kind)+1,"hp":100.0}
    rewards["construction-"+t.id+"-"+kind]=true
    event(t.owner+" completed "+kind+" at "+place(t.id))
 var operations_started=Time.get_ticks_usec() if perf_timings else 0
 for o in operations.values():
  if o.status in ["Completed","Failed","Cancelled","Garrison"]:continue
  if o.get("camp_phase","")=="assemble":
   Outcasts.advance_assembly(self,o,dt);continue
  if o.get("camp_phase","")=="return":
   Outcasts.advance_return(self,o,dt);continue
  o.remaining-=dt
  if o.get("purpose","")=="reinforce" and o.status=="Traveling" and time>=o.get("expires_at",INF):
   cancel_reserve(o);continue
  if o.status=="Preparing" and o.remaining<=0:o.status="Traveling";o.remaining=70.0
  elif o.status=="Traveling":
   if o.soldiers.is_empty():
    if o.get("delivered",0)>0:o.status="Completed";o.outcome="Reserves delivered"
    else:o.status="Failed";o.outcome="Army lost in transit";event(o.faction+" lost an army in transit")
    continue
   if not o.has("vehicle_ids"):
    advance_army(o,dt)
   advance_stranded(o,dt)
   if o.route_index>=o.route.size() and walking_party_arrived(o):
    if o.get("purpose","")=="intercept":o.status="Intercepting";o.remaining=150.0;continue
    if o.get("purpose","")=="reinforce":continue
    if territories[o.target].owner==o.faction:
     if o.has("camp_origin"):
      Outcasts.start_return(self,o,"Friendly province");continue
     territories[o.target].garrison+=o.soldiers.size();territories[o.target].militia.append_array(o.soldiers);o.soldiers=[];o.status="Completed";o.outcome="Reinforced friendly territory";continue
    o.status="Assaulting";o.remaining=intervention_window(o)
    # A projected trip arrived, not the bodies at its obsolete camp coordinates.
    # Make this transition atomic even if the player arrives before the next step.
    if o.get("far_arrived",false) and not o.physical:o["far_battle"]=true
    var t=territories[o.target];t.status="Contested"
    if _police_approach(t.id).is_finite():
     o["civic_wave_size"]=o.soldiers.size()
     _fill_civic_wave(o,t)
    else:
     for i in range(t.garrison):
      if not t.militia.is_empty():o.defenders.append(t.militia.pop_back())
     t.garrison=0
    battles.end("patrol:"+t.id)
    report_attack(t.id,o.position,o.faction)
    battles.begin(o);event(o.faction+" attacks "+place(o.target))
  elif o.status=="Intercepting":
   if target.state!="In Transit":
    territories[o.source].militia.append_array(o.soldiers);territories[o.source].garrison=territories[o.source].militia.size();o.soldiers=[];o.status="Cancelled";continue
   if o.position.distance_to(custody_position())<450:
    if not o.physical and not target.get("physical",false):
     var attack=float(o.soldiers.size())*.9
     var defense=float(target.guards.size())*1.1
     var attackers_win=defense<=0 or (attack>0 and rng.randf()*(attack+defense)<attack)
     if attackers_win:
      apply_losses(o.id,o.soldiers,winning_losses(o.soldiers.size(),attack,defense),o.faction)
      target.guards.clear()
     else:
      apply_losses(o.id,o.soldiers,o.soldiers.size(),o.faction)
      apply_losses(o.id,target.guards,winning_losses(target.guards.size(),defense,attack),target.get("guard_faction",target.owner))
     finish_interception(o)
   elif o.remaining<=0:
    territories[o.source].militia.append_array(o.soldiers);territories[o.source].garrison=territories[o.source].militia.size();o.soldiers=[];o.status="Failed";o.outcome="Convoy escaped"
  elif o.status=="Assaulting" and o.physical:
   if Outcasts.maybe_retreat(self,o):continue
   # A streamed member forbids aggregate resolution, not walking to the stream.
   if siege_step.is_valid():siege_step.call(o,dt)
  elif o.status=="Assaulting" and not o.physical:
   if o.has("civic_wave_size") and not o.soldiers.is_empty():_fill_civic_wave(o,territories[o.target])
   if simulates_province(o.target) and simulates_position(territories[o.target].control):
    prepare_operation_area(o)
    if siege_step.is_valid() and o.has("civic_wave_size"):siege_step.call(o,dt)
    else:
     for r in o.soldiers+o.defenders:
      if r.has("position") and not r.get("physical",false) and simulates_position(r.position):motion.go(r,territories[o.target].control,dt,70,r.get("faction",o.faction),o.target)
   elif local_simulation_center.is_finite():o["far_battle"]=true
   if o.soldiers.is_empty() or o.defenders.is_empty():finish(o)
   elif o.remaining<=0:
    resolve_offscreen(o)
 if perf_timings:perf_timings.record("operations",operations_started)
 while accumulator>=tick_interval:
  # On the fixed campaign service the due tick once its exact supply
  # snapshot is ready. Carry the debt across frames; do not skip ticks,
  # stall the scene thread, or commit a calculation for an old border.
  if defer_background and generation==12 and not logistics.supply_ready(self):break
  accumulator-=tick_interval
  var economy_started=Time.get_ticks_usec() if perf_timings else 0
  economic_tick()
  if perf_timings:perf_timings.record("economy",economy_started)
 Outcasts.advance_frontier(self)
func walking_party_arrived(o)->bool:
 if o.faction!=Outcasts.ID or o.has("vehicle_ids") or o.get("far_arrived",false):return true
 for r in o.soldiers:
  if r.position.distance_to(o.position)<490:return true
 return false

func _police_approach(zone:String)->Vector2:
 return civic_sites.get(zone,{}).get("police",{}).get("approach",Vector2.INF)

func _fill_civic_wave(o,t)->int:
 var door:=_police_approach(t.id)
 if not door.is_finite() or not o.has("civic_wave_size"):return 0
 var available:int=t.militia.size()
 var count:=civic_law.invasion_defenders(o.civic_wave_size,available,o.defenders.size())
 if count<=0:return 0
 var deployed:Array=[]
 # Invisible rosters start outside the door; don't move a live street patrol.
 for physical:bool in [false,true]:
  for i in range(t.militia.size()-1,-1,-1):
   if deployed.size()>=count:break
   var record:Dictionary=t.militia[i]
   if record.get("physical",false)!=physical:continue
   if not physical:
    record.position=door
    if siege_step.is_valid():record["precinct_exit"]=true
    for key in ["walk_path","walk_goal","walk_index","motor_budget","motion"]:record.erase(key)
   deployed.append(record)
   t.militia.remove_at(i)
 if deployed.is_empty():return 0
 o.defenders.append_array(deployed)
 t.garrison=t.militia.size()
 battles.join(o.id,deployed,t.owner)
 return deployed.size()

func finish(o):
 if o.status!="Assaulting":return
 var t=territories[o.target]
 var return_after_capture:=false
 # Also on the physical-runtime completion path: a lost wave requests the
 # next local contingent rather than prematurely changing province ownership.
 if o.has("civic_wave_size") and not o.soldiers.is_empty() and o.defenders.is_empty():
  if _fill_civic_wave(o,t)>0:
   if o.remaining<=0:o.remaining=intervention_window(o)
   return
 if not o.soldiers.is_empty() and o.defenders.is_empty() and not leaders.defending(o).is_empty():
  if not o.physical:resolve_offscreen(o)
  return
 battles.end(o.id)
 if o.soldiers.is_empty():
  o.status="Failed";o.outcome="Defenders held"
  if o.has("civic_wave_size"):t.militia.append_array(o.defenders)
  else:t.militia=o.defenders.duplicate()
  t.garrison=t.militia.size()
 else:
  o.status="Completed";o.outcome="Territory captured"
  var outer_raid=o.faction==Outcasts.ID and o.source=="frontier" and o.get("purpose","")=="assault"
  change_owner(t.id,o.faction,outer_raid)
  if outer_raid and o.has("camp_origin") and o.soldiers.size()>1:
   return_after_capture=true
   var reserve:int=ceili(o.soldiers.size()*.5)
   t.militia=o.soldiers.slice(0,reserve)
   o.soldiers=o.soldiers.slice(reserve)
   for r in t.militia:
    for k in ["camp","camp_slot","pack_home","frontier_pack"]:r.erase(k)
  else:t.militia=o.soldiers.duplicate()
  t.garrison=t.militia.size()
  if o.paid:reward(o.faction,o.id,12)
 clear_defense(t)
 t.status="Recovering";t.history.append({"time":time,"operation":o.id,"outcome":o.outcome})
 if return_after_capture:
  o.defenders.clear();Outcasts.start_return(self,o,"Territory captured");return
 o.soldiers.clear();o.defenders.clear()
 if o.outcome!="Territory captured":event(o.faction+": "+o.outcome+" at "+place(o.target))
func change_owner(id,f,outer_raid:bool=false):
 if id=="frontier":return
 var t=territories[id];var old=t.owner;t.owner=f;t.capture=0.0;t.claimant=""
 if old!=f:
  # Ownership alone is not evidence that the frontier faction won a capture.
  t["outcast_occupation"]=f==Outcasts.ID and outer_raid
  styles.captured(t,old)
  clear_defense(t)
  event(f+" captured "+place(id)+" from "+old)
 if key(target.cell)==id and target.state not in ["Escorted","In Transit"]:target.owner=f;target.state="Captured"
func economic_tick():
 logistics.supply(self)
 if battles.battles.size()>100:
  for id in battles.battles.keys():
   if battles.battles[id].status=="Ended":battles.battles.erase(id)
   if battles.battles.size()<=80:break
 fleet.ai_tick()
 living.on_tick(self)
 maintain_diplomacy()
 if operations.size()>100:
  for id in operations.keys():
   if operations[id].status in ["Completed","Failed","Cancelled"] and operations[id].soldiers.is_empty():operations.erase(id)
   if operations.size()<=80:break
 for f in FACTIONS:
  var b=factions[f];var income=0.0;var expense=0.0;var wood=0.0;var labs=0
  for t in territories.values():
   if t.owner!=f:continue
   income+=(18.0+level(t,"workshop")*5.0+level(t,"resource")*5.0)*(1.0 if t.supplied else .35)*(0.3 if t.sabotaged_until>time else 1.0)
   wood+=t.resources*1.2+level(t,"resource")*3
   expense+=t.garrison*(.3 if f=="redneck" else .42 if f=="spacex" else .35)+fort_strength(t)*(1.0 if f=="beaver" else 1.5)
   labs+=level(t,"technology")
   if t.status=="Recovering":t.status="Secure"
   if t.status!="Contested" and t.garrison<(Outcasts.GARRISON if f==Outcasts.ID else 9)+level(t,"barracks")*3 and b.cash>70 and t.supplied:
    b.cash-=14;t.garrison+=1
    t.militia.append(soldier(f,t.id,Vector2(t.cells[rng.randi_range(0,t.cells.size()-1)])*800+Vector2(400,440)))
  for o in operations.values():
   if o.faction==f and o.status not in ["Completed","Failed","Cancelled","Garrison"]:
    expense+=o.soldiers.size()*.7
    territories[o.source].stock=maxf(0,territories[o.source].stock-o.soldiers.size()*1.5)
    o.supply=1.0 if territories[o.source].owner==f and territories[o.source].supplied and territories[o.source].stock>15 else .6
  if f=="beaver" and achievements.has("great-dam"):income+=10;wood+=20
  if target.owner==f and target.state=="Under Protection" and territories[key(target.cell)].base_hp>0 and territories[key(target.cell)].supplied:
   income+=15;expense+=6
  wood*=1.3 if f=="beaver" else 1.1 if f=="redneck" else .9
  b.income=income;b.expenses=expense;b.cash=clampf(b.cash+income-expense,0,10000);b.wood=minf(3000,b.wood+wood);b.industry=minf(1500,b.industry+income*(.16 if f=="redneck" else .12))
  if b.cash<=0:
   b.intent="Recovery"
   for t in territories.values():
    if t.owner==f and t.garrison>2:
     t.garrison-=1
     if not t.militia.is_empty():
      var departing=t.militia.pop_back()
      battles.withdraw("patrol:"+t.id,departing.id,departing.get("faction",f))
  else:strategize(f)
  if labs>0 and b.tech<3:
   b.research+=labs*(1.35 if f=="spacex" else 1.0)
   if b.research>=30*(b.tech+1) and b.industry>=40:
    b.industry-=40;b.research=0;b.tech+=1;event(f+" reached technology "+str(b.tech))
  if b.tech==3:achievements["technology-"+f]=true
  if has_agreement(f,"Alliance"):
   for id in territories:
    if territories[id].owner==f:observe(id)
  if f!=Outcasts.ID and time-b.last_diplomacy>900 and b.expenses>b.income*.8:
   var other=FACTIONS[(FACTIONS.find(f)+1)%3]
   var engaged=false
   for o in operations.values():
    if o.status in ["Preparing","Traveling","Assaulting"] and pair(o.faction,territories[o.target].owner)==pair(f,other):engaged=true
   if not engaged:
    var threat=FACTIONS[(FACTIONS.find(f)+2)%3];var holdings=0
    for t in territories.values():
     if t.owner==threat:holdings+=1
    var kind="Alliance" if holdings>territories.size()*.42 else "Ceasefire"
    treaties[pair(f,other)]={"kind":kind,"until":time+(600 if kind=="Alliance" else 220)};b.last_diplomacy=time
    event(f+" and "+other+" signed "+kind)
 var allies=0
 for treaty_key in treaties:
  var treaty=treaties[treaty_key]
  if "player" in treaty_key.split(":") and "Alliance" in treaty.get("kinds",[treaty.kind]) and treaty.until>time:allies+=1
 if allies>=2:achievements["coalition"]=true
func route_ids(start,end)->Array:
 var queue=[start];var previous={start:""}
 while not queue.is_empty():
  var id=queue.pop_front()
  if id==end:break
  for n in neighbors(id):
   if not previous.has(n):previous[n]=id;queue.append(n)
 if not previous.has(end):return []
 var route=[];var cursor=end
 while cursor!="":route.push_front(cursor);cursor=previous[cursor]
 return route
func advance_transport(dt):
 if target.state!="In Transit" or target.get("physical",false) or target.has("vehicle_id"):return
 target["boarding"]=false
 var remote=Trip.advance_record(self,target,"route_index",90.0,target.owner)
 if remote<0:
  target.state="Escaped";target.owner="neutral";target.cell=Vector2i(target.position/800);return
 if target.has("far_trip"):return
 var remaining=dt*90.0 if remote==0 else 0.0
 while remaining>0 and target.route_index<target.route.size():
  var point=Vector2(target.route[target.route_index]);var distance=target.position.distance_to(point)
  if distance<=remaining:
   target.position=point;remaining-=distance;target.route_index+=1
  else:target.position=target.position.move_toward(point,remaining);remaining=0
 target.cell=Vector2i(target.position/800)
 if target.route_index>=target.route.size():
  var t=territories[target.destination]
  target.owner=t.owner;target.state="Under Protection";target.last_move=time
  event(target.owner+" delivered Trump to "+t.id)
func transport_start()->String:return key(target.cell)
func transport(destination)->bool:
 if target.state in ["Escorted","In Transit"] or not territories.has(destination):return false
 var route=logistics.route(target.position,territories[destination].control,target.owner)
 if route.size()<2:return false
 var source=territories[key(target.cell)]
 var cars=fleet.available(source.id,"infantry")
 if cars.is_empty():return false
 var car=cars[0]
 target.guards=[];target["guard_faction"]=target.owner
 for i in range(mini(fleet.model(car).capacity-1,maxi(0,source.militia.size()-2))):target.guards.append(source.militia.pop_back())
 source.garrison=source.militia.size()
 target["boarding"]=true
 target.erase("far_trip")
 target.route=Array(route);target.route_index=0;target.state="In Transit";target.destination=destination;target.transport_hp=180.0;target.last_move=time
 var passenger_ids=[target.id]
 for r in target.guards:passenger_ids.append(r.id)
 fleet.assign(car,"custody",route,passenger_ids);target["vehicle_id"]=car.id
 event(target.owner+" begins a protected Trump convoy to "+place(destination));return true
func strategize(f):
 var b=factions[f];var threatened=[];var owned=[]
 for t in territories.values():
  if t.owner==f:owned.append(t)
 for o in operations.values():
  if o.status in ["Preparing","Traveling","Assaulting"] and territories[o.target].owner==f and o.faction!=f:threatened.append(o.target)
 if f!=Outcasts.ID and target.owner==f and time-target.last_move>600 and target.state not in ["Escorted","In Transit"]:
  var safest="";var score=-INF
  for t in owned:
   var defense=t.garrison+fort_strength(t)*4+(10 if t.supplied else 0)-(20 if t.id in threatened else 0)
   if t.id!=key(target.cell) and level(t,"fort")>0 and defense>score:safest=t.id;score=defense
  if safest!="":transport(safest)
 if not threatened.is_empty():
  b.intent="Defend threatened headquarters"
  for id in threatened:
   var t=territories[id]
   if t.queue.is_empty() and level(t,"fort")<2:build(id,"fort",f)
   if t.base_hp<250 and b.cash>=60:b.cash-=60;t.base_hp=minf(400,t.base_hp+120)
  return
 var best="";var best_score=0.0
 for id in territories:
  if not can_attack(f,id):continue
  var t=territories[id];var power=0.0
  for n in neighbors(id):
   if territories[n].owner==f and territories[n].supplied:power=maxf(power,float(territories[n].garrison-2))
  var defense=(t.garrison+fort_strength(t)*4)*(1+.15*factions.get(t.owner,{"tech":0}).tech)
  var score=(power*(1+.15*b.tech)-defense)*2+t.resources+(8 if f==Outcasts.ID else 0)+(15 if key(target.cell)==id and target.owner!=f else 0)
  if score>best_score:best=id;best_score=score
 if best!="" and b.cash>230:
  var amount=Outcasts.ATTACK_SIZE if f==Outcasts.ID else 6 if b.cash<500 else 9
  var id=order(f,best,amount)
  if id!="":b.intent="Assault "+place(best);return
 b.intent="Recovery" if b.cash<160 else "Secure supply and economy"
 for t in owned:
  if t.stock<45:
   for source in owned:
    if source.id!=t.id and source.supplied and source.stock>=60:
     if dispatch_supply(source.id,t.id,f)!="":break
  if not t.queue.is_empty():continue
  var border=false
  for n in neighbors(t.id):
   if hostile(f,territories[n].owner):border=true
  var kind="fort" if border and level(t,"fort")<1 else "barracks" if border and level(t,"barracks")<1 else "resource" if level(t,"resource")<1 else "workshop" if level(t,"workshop")<2 else "technology"
  if build(t.id,kind,f):return
func report_attack(zone,pos,attacker="player"):
 if zone=="frontier":return
 var t=territories[zone]
 if attacker==t.owner:return
 var organized=false
 for o in operations.values():
  if o.target==zone and o.status=="Assaulting":organized=true;break
 var id="patrol:"+zone
 if not organized:
  if battles.battles.get(id,{}).get("status","")!="Active":
   battles.battles.erase(id)
   battles.begin({"id":id,"target":zone,"faction":attacker,"soldiers":[],"defenders":t.militia})
  else:battles.join(id,[],attacker)
 if not t.has("attack_started"):
  t.attack_started=time
  t.reserve_retry_at=time+W.RESERVE_DELAY
  t["defense_strength"]=defense_strength(t)
  t["defense_losses"]=0
  t["reserve_alert"]=false
 if organized:open_reserve_alert(t)
 t["attack_position"]=pos;t["attack_last"]=time

func open_reserve_alert(t):
 if t.get("reserve_alert",false):return
 t["reserve_alert"]=true;t.status="Contested"
 event(t.owner+" requests reserves at "+place(t.id))

func defense_strength(t:Dictionary)->int:
 var size:int=t.militia.size()
 if civic_enabled:
  # Crew in the district's dispatched cars are off the militia array,
  # but have not been lost. Keep the start-of-incident denominator accurate.
  for v:Dictionary in fleet.vehicles.values():
   if v.home==t.id and v.faction==t.owner:size+=v.get("officers",[]).size()
 return size

func patrol_loss(zone:String,attacker:String,at:=Vector2.INF):
 if not territories.has(zone):return
 var t=territories[zone]
 if attacker=="player" and civic_enabled and civic_dispatch_ready and at.is_finite() and zone!="frontier":
  # Routine civic contact need not start a war. A confirmed roster casualty
  # must open/refresh the existing district-defense ledger, even under civic
  # law (where blanket hostility intentionally remains false).
  report_attack(zone,at.clamp(t.bounds.position,t.bounds.end),"player")
 if attacker!="player" or not t.has("attack_started"):return
 t["defense_losses"]=t.get("defense_losses",0)+1
 if t.defense_losses>=ceili(t.get("defense_strength",t.militia.size())*W.PLAYER_DEFENSE_LOSS_FRACTION):open_reserve_alert(t)

func clear_defense(t):
 for key in ["attack_started","attack_last","attack_position","reserves_sent","reserve_retry_at","defense_strength","defense_losses","reserve_alert"]:t.erase(key)
 battles.end("patrol:"+t.id)

func assault_at(zone)->Dictionary:
 for o in operations.values():
  if o.target==zone and o.status=="Assaulting":return o
 return {}

func reserve_floor(t)->int:
 return ceili(maxf(t.militia.size(),(Outcasts.GARRISON if t.owner==Outcasts.ID else 9)+level(t,"barracks")*3)*.25)
func measure_phase(label:String,began:int)->int:
 if not perf_timings:return 0
 perf_timings.record(label,began)
 return Time.get_ticks_usec()

func _needs_patrol_tick(t)->bool:
 if not civic_enabled or not _police_approach(t.id).is_finite():return not t.militia.is_empty()
 if assault_at(t.id).has("civic_wave_size"):return false # withheld reserve stays inside
 for r:Dictionary in t.militia:
  if r.get("physical",false):continue
  if r.get("returning",false) or r.get("rally_until",0.0)>time or r.get("last_contact",-INF)+30>time:return true
 return false

func advance_patrol(t,dt):
 var station:=_police_approach(t.id) if civic_enabled else Vector2.INF
 var civic_garrison:=station.is_finite()
 if civic_garrison and not _needs_patrol_tick(t):return
 var under_attack=t.get("attack_last",-100.0)+20>time
 var rally=Vector2.INF
 for r in t.militia:
  if not r.get("physical",false) and r.get("rally_until",0.0)>time:
   rally=reserve_objective(t)
   break
 for r in t.militia:
  if r.get("physical",false) or not simulates_position(r.get("position",t.control)):continue
  if r.get("returning",false):
   var return_at:Vector2=station if civic_garrison else t.control
   motion.go(r,return_at,dt,W.UNIT_MOTION[r.kind].patrol,t.owner)
   if r.position.distance_to(return_at)<50:r.erase("returning")
   continue
  if not r.get("position",Vector2.INF).is_finite():r.position=t.control
  if r.get("last_contact",-100.0)+30>time and security.may_chase(t.owner,r.get("last_seen",r.position)):
   motion.go(r,r.get("last_seen",r.position),dt,W.UNIT_MOTION[r.kind].combat,t.owner)
  elif rally.is_finite() and r.get("rally_until",0.0)>time and r.position.distance_to(rally)>135:motion.go(r,rally,dt,W.UNIT_MOTION[r.kind].sprint,t.owner,t.id)
  elif not civic_garrison:
   if under_attack:motion.go(r,t.get("attack_position",t.control),dt,W.UNIT_MOTION[r.kind].sprint,t.owner)
   else:motion.go(r,streets.goal(r,t.id,r.position),dt,W.UNIT_MOTION[r.kind].patrol,t.owner)

func pump_patrols(deadline:int):
 if pending_patrols.is_empty():return
 for id in pending_patrols.keys():
  if Time.get_ticks_usec()>=deadline:break
  var dt=pending_patrols[id]
  pending_patrols.erase(id)
  if simulates_province(id):advance_patrol(territories[id],dt)

func advance_defense(dt,defer_patrols=false):
 for t in territories.values():
  if t.id=="frontier":continue
  var civic_siege:bool=civic_enabled and t.get("reserve_alert",false) and assault_at(t.id).has("civic_wave_size")
  if civic_siege or not simulates_province(t.id):pending_patrols.erase(t.id)
  elif defer_patrols:
   if _needs_patrol_tick(t):pending_patrols[t.id]=minf(1.0,dt+pending_patrols.get(t.id,0.0))
   else:pending_patrols.erase(t.id)
  else:advance_patrol(t,dt)
  if not t.has("attack_started"):continue
  if t.get("reserve_alert",false) and time>=t.get("reserve_retry_at",t.attack_started+W.RESERVE_DELAY):
   t.reserve_retry_at=time+W.RESERVE_RETRY
   var assault=assault_at(t.id)
   if not assault.is_empty():
    if not assault.has("civic_wave_size"):
     request_reserves(t,t.owner,assault.defenders.size(),assault.soldiers.size(),"",defer_patrols)
    request_reserves(t,assault.faction,assault.soldiers.size(),assault.defenders.size(),assault.id,defer_patrols)
   elif time-t.get("attack_last",time)<W.DEFENSE_QUIET:
    var losses=t.get("defense_losses",0)
    request_reserves(t,t.owner,t.militia.size(),1+losses*3,"",defer_patrols)
  # An operation scan matters only when the ledger is eligible to expire.
  # Request-reserves above retains its order and can change the operation set.
  if time-t.get("attack_last",time)<=W.DEFENSE_QUIET:continue
  var active:=false
  for o in operations.values():
   if o.target==t.id and o.status in ["Assaulting","Traveling"]:active=true;break
  if not active:
   clear_defense(t)
   if t.claimant=="" and t.status=="Contested":t.status="Secure"
func reserve_shortfall(t,f:String,local:int,assault_id:String)->int:
 var incoming=0
 for o in operations.values():
  if o.target==t.id and o.status in ["Preparing","Traveling"] and o.get("purpose","")=="reinforce" and o.get("assault_id","")==assault_id and allied(o.faction,f):
   incoming+=o.soldiers.size()
 return W.REINFORCEMENT_THRESHOLD-local-incoming

func donor_limits(donor,t,f:String,assault_id:String)->Vector2i:
 var count=donor.militia.size()
 if donor.id==t.id or (donor.owner!=f if assault_id!="" else not allied(donor.owner,f)) or donor.status=="Contested" or count<4:return Vector2i.ZERO
 var minimum=ceili(count*.5)
 var maximum=mini(floori(count*.75),mini(count-reserve_floor(donor),fleet.capacity(donor.id)))
 return Vector2i(minimum,maximum) if maximum>=minimum else Vector2i.ZERO

func reserve_candidates(t,f:String,assault_id:String)->Array:
 var candidates=[]
 var goal=reserve_objective(t)
 for donor in territories.values():
  if donor_limits(donor,t,f,assault_id)==Vector2i.ZERO:continue
  var allow=t.id if assault_id!="" else ""
  var query=logistics.request(donor.base.road_entry,goal,donor.owner,allow)
  candidates.append({"id":donor.id,"owner":donor.owner,"query":query})
 return candidates

func request_reserves(t,f:String,local:int,threat:int,assault_id:String,threaded=false):
 var missing=reserve_shortfall(t,f,local,assault_id)
 if threat<=0 or missing<=0:return
 if threaded:
  var key="reserve:"+t.id+":"+f+":"+assault_id
  if not pending_reserves.has(key):
   pending_reserves[key]={"zone":t.id,"faction":f,"assault":assault_id,"attack":t.get("attack_started",-1.0)}
  return
 var candidates=reserve_candidates(t,f,assault_id)
 var queries=candidates.map(func(candidate):return candidate.query)
 send_reserves(t,f,assault_id,missing,candidates,logistics.Search.route_batch(logistics.roads,queries))

func send_reserves(t,f:String,assault_id:String,missing:int,candidates:Array,paths:Array):
 var ranked=[]
 for i in range(candidates.size()):
  var path=trim_reserve_route(paths[i],t.bounds)
  if path.size()>=2:ranked.append({"candidate":candidates[i],"path":path,"cost":route_distance(path)})
 ranked.sort_custom(func(a,b):return a.cost<b.cost)
 for offer in ranked:
  var donor=territories[offer.candidate.id]
  var limits=donor_limits(donor,t,f,assault_id)
  if limits==Vector2i.ZERO or donor.owner!=offer.candidate.owner:continue
  if reinforce(donor.id,t.id,donor.owner,clampi(missing,limits.x,limits.y),assault_id,offer.path)!="":break

func active_reserve_shortfall(job,t)->int:
 if t.get("attack_started",-2.0)!=job.attack or not t.get("reserve_alert",false):return 0
 var assault=operations.get(job.assault,{}) if job.assault!="" else assault_at(t.id)
 if assault.get("status","")=="Assaulting" and assault.target==t.id:
  if job.assault!="":
   return reserve_shortfall(t,job.faction,assault.soldiers.size(),job.assault) if assault.faction==job.faction and not assault.defenders.is_empty() else 0
  if t.owner!=job.faction or assault.soldiers.is_empty() or assault.has("civic_wave_size"):return 0
  return reserve_shortfall(t,job.faction,assault.defenders.size(),"")
 if job.assault!="" or t.owner!=job.faction or time-t.get("attack_last",-INF)>=W.DEFENSE_QUIET:return 0
 return reserve_shortfall(t,job.faction,t.militia.size(),"")

func pump_reserve_routes(deadline:int):
 for key in pending_reserves.keys():
  if Time.get_ticks_usec()>=deadline:break
  var job=pending_reserves[key]
  var t=territories[job.zone]
  var missing=active_reserve_shortfall(job,t)
  if logistics.batch_jobs.tasks.has(key):
   if not logistics.batch_jobs.ready(key):continue
   var paths=logistics.batch_jobs.take(key)
   if missing<=0:
    pending_reserves.erase(key)
    continue
   var candidates=reserve_candidates(t,job.faction,job.assault)
   if is_same(job.roads,logistics.roads) and candidates==job.candidates:
    pending_reserves.erase(key)
    send_reserves(t,job.faction,job.assault,missing,candidates,paths)
   # Permissions, donors or rally point changed. The next frame submits fresh work.
   continue
  if missing<=0:
   pending_reserves.erase(key)
   continue
  if not logistics.batch_available():break
  var candidates=reserve_candidates(t,job.faction,job.assault)
  if candidates.is_empty():
   pending_reserves.erase(key)
   continue
  var queries=candidates.map(func(candidate):return candidate.query)
  if logistics.start_routes(key,queries):
   job["roads"]=logistics.roads
   job["candidates"]=candidates

func reserve_route(origin,destination,f:String,assault_id:String)->PackedVector2Array:
 var goal=reserve_objective(destination)
 var route=logistics.route(origin.base.road_entry,goal,f,destination.id if assault_id!="" else "")
 return trim_reserve_route(route,destination.bounds)

func trim_reserve_route(route:PackedVector2Array,bounds:Rect2)->PackedVector2Array:
 if route.size()<2:return PackedVector2Array()
 var approach=PackedVector2Array()
 var inner=bounds.grow(-150)
 var inside=false
 for point in route:
  approach.append(point)
  inside=inside or bounds.has_point(point)
  if inner.has_point(point):return approach
 # Older worlds may end exactly at a road on the boundary.
 return approach if inside else PackedVector2Array()

func reserve_objective(t)->Vector2:
 var pos:Vector2=t.get("attack_position",t.control)
 var inner=t.bounds.grow(-250)
 return pos.clamp(inner.position,inner.end)

func reinforce(source,destination,f,size,assault_id="",approach=PackedVector2Array())->String:
 var origin=territories[source];var destination_t=territories[destination]
 var assault=operations.get(assault_id,{})
 var joining_attack=assault.get("status","")=="Assaulting" and assault.get("target","")==destination and allied(assault.get("faction",""),f)
 if origin.owner!=f or (not joining_attack and not allied(destination_t.owner,f)) or size<1 or fleet.capacity(source)<size or origin.militia.size()-size<reserve_floor(origin):return ""
 if approach.is_empty():approach=reserve_route(origin,destination_t,f,assault_id)
 if approach.size()<2:return ""
 var units=[]
 for i in range(size):
  var r=origin.militia.pop_back();battles.withdraw("patrol:"+source,r.id,r.get("faction",f));units.append(r)
 origin.garrison=origin.militia.size();serial+=1;var id="reinforce-"+str(serial)
 operations[id]={"id":id,"faction":f,"source":source,"target":destination,"status":"Traveling","remaining":0.0,"soldiers":units,"defenders":[],"paid":false,"cost":0,"position":approach[0],"physical":false,"outcome":"","morale":1.0,"supply":1.0,"route":approach,"route_index":0,"purpose":"reinforce","assault_id":assault_id,"vehicle_hp":200.0,"expires_at":time+maxf(600.0,route_distance(approach)/95.0+160)}
 bind_troop_vehicles(operations[id],approach)
 event(f+" sends "+str(size)+" soldiers by truck from "+place(source)+" to "+place(destination));return id
func route_distance(path)->float:
 var metric=0.0
 for i in range(path.size()-1):metric+=Vector2(path[i]).distance_to(path[i+1])
 return metric

func bind_troop_vehicles(o,route):
 var remaining=o.soldiers.duplicate();var ids=[]
 for v in fleet.available(o.source,"infantry"):
  if remaining.is_empty():break
  var passengers=[]
  for i in range(mini(fleet.model(v).capacity,remaining.size())):
   var r=remaining.pop_front();passengers.append(r.id);r["boarding_vehicle"]=v.id;r["aboard"]=false;r.erase("far_boarding_at")
  fleet.assign(v,o.id,route,passengers);ids.append(v.id)
 for r in remaining:r["stranded"]=true
 if ids.is_empty():o.erase("vehicle_ids")
 else:o["vehicle_ids"]=ids
func cancel_reserve(o):
 var origin=territories[o.source]
 for v in fleet.vehicles.values():
  if v.task==o.id and v.status not in ["Returning","Destroyed","Disabled"]:fleet.return_home(v)
 for r in o.soldiers.duplicate():
  if r.get("aboard",false):continue
  r.erase("boarding_vehicle");r.erase("stranded");r["returning"]=true
  if origin.owner==r.get("faction",o.faction):origin.militia.append(r)
  else:
   var fallback=""
   for t in territories.values():
    if t.owner==r.get("faction",o.faction) and (fallback=="" or r.position.distance_squared_to(t.control)<r.position.distance_squared_to(territories[fallback].control)):fallback=t.id
   if fallback!="":territories[fallback].militia.append(r);territories[fallback].garrison=territories[fallback].militia.size()
  o.soldiers.erase(r)
 origin.garrison=origin.militia.size()
 o.status="Cancelled";o.outcome="Reinforcement route timed out"
 event(o.faction+" recalled delayed reserves for "+place(o.target))

func advance_stranded(o,dt):
 var destination=territories[o.target]
 var trip=o.get("far_stranded",{})
 if not trip.is_empty():
  prepare_operation_area(o)
  trip=o.get("far_stranded",{})
  if not trip.is_empty() and time<trip.due and not o.physical and not simulates_province(o.target) and not simulates_province(o.source):return
 var arrive_far=not trip.is_empty() and time>=trip.due
 var done=[]
 var remaining_ETA=0.0
 var origin=Vector2.INF
 for r in o.soldiers:
  if not r.get("stranded",false):continue
  var local=simulates_position(r.position) or r.get("physical",false)
  if not local and not arrive_far:
   if not trip.is_empty():continue
   if not origin.is_finite():origin=r.position
   remaining_ETA=maxf(remaining_ETA,r.position.distance_to(destination.control)/70.0)
   continue
  if arrive_far and not local:r.position=destination.control
  elif not r.get("physical",false):motion.go(r,destination.control,dt,70,o.faction,o.target)
  if destination.bounds.has_point(r.position) and o.get("purpose","")=="reinforce":
   done.append(r)
  elif r.position.distance_to(destination.control)<150:r.erase("stranded")
 if arrive_far:o.erase("far_stranded")
 elif origin.is_finite():o["far_stranded"]={"at":time,"due":time+remaining_ETA,"from":origin}
 if not done.is_empty():
  for r in done:o.soldiers.erase(r);r.erase("stranded")
  var arrival=destination.control if arrive_far else done[0].position
  var locations=done.map(func(r):return r.position)
  receive_reinforcements(o,done,arrival)
  if not arrive_far:
   for i in range(done.size()):done[i].position=locations[i]
  if o.soldiers.is_empty():o.status="Completed";o.outcome="Reserves delivered" if o.get("delivered",0)>0 else "Reserves recalled"
 if o.get("purpose","")!="reinforce" and o.get("arrived_vehicles",0)>=o.get("vehicle_ids",[]).size() and not o.get("vehicle_ids",[]).is_empty():
  if not o.soldiers.any(func(r):return r.get("aboard",false) or r.get("stranded",false)):o.route_index=o.route.size()

func receive_reinforcements(o,units,pos):
 var t=territories[o.target]
 var assault=operations.get(o.get("assault_id",""),{})
 var joining_attack=assault.get("status","")=="Assaulting" and assault.get("target","")==t.id and allied(assault.get("faction",""),o.faction)
 if not joining_attack and not allied(t.owner,o.faction):
  for r in units:r["returning"]=true;r["aboard"]=false;r.position=pos
  territories[o.source].militia.append_array(units);territories[o.source].garrison=territories[o.source].militia.size();return
 o.delivered=o.get("delivered",0)+units.size()
 for i in range(units.size()):
  units[i]["faction"]=o.faction;units[i].position=pos+Vector2((i%3-1)*42,(i/3)*42);units[i].physical=false;units[i]["aboard"]=false;units[i]["disembark_until"]=time+5.0;units[i]["rally_until"]=time+100.0
 if joining_attack:
  assault.soldiers.append_array(units);battles.join(assault.id,units,assault.faction)
 else:
  var defending_operation={}
  for other in operations.values():
   if other.id!=o.id and other.target==t.id and other.status=="Assaulting" and hostile(other.faction,t.owner):defending_operation=other;break
  if not defending_operation.is_empty() and not defending_operation.has("civic_wave_size"):
   defending_operation.defenders.append_array(units);battles.join(defending_operation.id,units,o.faction)
  elif not defending_operation.is_empty():
   # Already underway on a legacy/manual order: do not auto-enlist this
   # external convoy into the civic response or change its local wave cap.
   for r in units:r["returning"]=true
   territories[o.source].militia.append_array(units);territories[o.source].garrison=territories[o.source].militia.size()
  else:
   # A crew that physically arrived to defend its own district from the
   # player joins the existing local warrant response, not a second spawn.
   if civic_enabled and o.faction==t.owner and t.get("reserve_alert",false) and t.get("defense_losses",0)>0 and civic_law.encounter(t.owner).kind=="combat":
    for r in units:r["policing"]=true
   t.militia.append_array(units);t.garrison=t.militia.size();battles.join("patrol:"+t.id,units,o.faction)
 event(o.faction+" delivered "+str(units.size())+" reserves at the edge of "+place(t.id))
func unload_reserves(o):
 var units=o.soldiers.duplicate();o.soldiers.clear();receive_reinforcements(o,units,o.position);o.status="Completed"
func capture(id,f,dt,allowed)->bool:
 var t=territories[id]
 if not allowed or not t.militia.is_empty() or t.owner==f:t.capture=0.0;return false
 if t.claimant!=f:t.capture=0.0;t.claimant=f
 t.capture+=dt
 if t.capture<capture_duration:return false
 change_owner(id,f);t.garrison=mini(2,floori(factions[f].cash/14));factions[f].cash-=t.garrison*14;ensure_rosters();t.status="Recovering";event(f+" secured "+id);reward(f,"capture-"+id,8);return true
const FixedSave=preload("res://scripts/investigation/fixed_world_save.gd")
func snapshot(fixed:bool=false):
 var payload={"seed":seed_value,"time":time,"tick_interval":tick_interval,"capture_duration":capture_duration,"accumulator":accumulator,"serial":serial,"territories":FixedSave.territory_state(territories) if fixed else territories.duplicate(true),"factions":factions.duplicate(true),"operations":operations.duplicate(true),"treaties":treaties.duplicate(true),"reputation":reputation.duplicate(true),"trust":trust.duplicate(true),"rewards":rewards.duplicate(true),"news":news.duplicate(true),"intel":intel.duplicate(true),"achievements":achievements.duplicate(true),"target":target.duplicate(true),"rng":rng.state,"layout":3,"fear":fear.duplicate(true),"negotiations":negotiations.duplicate(true),"living":living.snapshot(),"deliveries":deliveries.duplicate(true),"contracts":contracts.accepted.duplicate(true),"contributions":contracts.contributions.duplicate(true),"fleet":fleet.vehicles.duplicate(true),"battles":battles.battles.duplicate(true),"leaders":leaders.records.duplicate(true),"faction_memories":security.memories.duplicate(true),"security":security.records.duplicate(true),"security_player":security.player_position,"civic_law":civic_law.snapshot() if civic_enabled else {}}
 if not fixed:
  payload["adjacency"]=adjacency.duplicate(true);payload["logistics"]=logistics.snapshot()
 return payload
func restore(s,fixed:bool=false):
 pending_patrols.clear()
 pending_reserves.clear()
 fleet.pending_reroutes.clear()
 logistics.stop()
 motion.setup(self)
 styles.setup(self)
 seed_value=s.seed;time=s.time;tick_interval=s.get("tick_interval",50.0);capture_duration=s.get("capture_duration",75.0);accumulator=s.accumulator;serial=s.serial
 if not fixed:adjacency=s.get("adjacency",{})
 territories=s.territories;factions=s.factions;operations=s.operations;treaties=s.treaties;reputation=s.reputation;trust=s.trust;rewards=s.rewards;news=s.news;intel=s.intel;achievements=s.achievements;target=s.target;rng.state=s.rng
 _fill_population_defaults()
 var saved_civic:Variant=s.get("civic_law",{})
 _bind_civic_law(saved_civic if saved_civic is Dictionary else {})
 restore_outcast_occupation()
 fleet.setup(self);fleet.vehicles=s.get("fleet",{});battles.setup(self);battles.battles=s.get("battles",{});security.setup(self);security.records=s.get("security",{});security.memories=s.get("faction_memories",{});security.migrate();security.player_position=s.get("security_player",Vector2.ZERO)
 target.physical=false
 fear=s.get("fear",fear);negotiations=s.get("negotiations",{});deliveries=s.get("deliveries",{})
 if not fixed:logistics.restore(s.get("logistics",{}),self)
 streets.setup(self);streets.tours.clear();living.restore(s.get("living",{}))
 contracts.accepted=s.get("contracts",{});contracts.contributions=s.get("contributions",{})
 # Derive current parking geometry from the deterministic model for legacy saves.
 var model=living.model()
 var legacy_outcasts=not factions.has(Outcasts.ID)
 Outcasts.register(self)
 if model!=null and generation>=2:Outcasts.seed_frontier(self,model)
 elif legacy_outcasts:Outcasts.introduce_legacy(self,model)
 Outcasts.migrate_camps(self)
 if model!=null:
  for t in territories.values():
   if t.id!="frontier":t.base=model.bases[t.id].duplicate(true)
 for v in fleet.vehicles.values():
  # Old V2 saves keep vehicle identity, HP and tasks, but cannot restore a
  # physically parked asset to a superseded bay after the geometry correction.
  if v.status!="Parked" or not territories.has(v.home):continue
  var t:Dictionary=territories[v.home]
  if not t.base.has("metropolis_driveways"):continue
  var parking:PackedVector2Array=fleet.city_apron(v,t)
  if parking.is_empty():continue
  v.position=parking[0]
  v.heading=PI if v.get("station","")==v.home else 0.0
 fleet.migrate();fleet.migrate_custody()
 if civic_dispatch_ready:Dispatch.stage(self)
 leaders.setup(self);leaders.records=s.get("leaders",{});Outcasts.adopt_legacy_elite(self);leaders.bootstrap()
 for v in fleet.vehicles.values():
  v.physical=false
  if v.has("far_trip"):v.far_trip.erase("rules")
 for o in operations.values():
  if o.status=="Assaulting":battles.end("patrol:"+o.target);battles.begin(o)
  if o.get("purpose","")=="reinforce" and o.status=="Traveling" and not o.has("expires_at"):o["expires_at"]=time+600.0
 for o in operations.values():
  o.physical=false
  for r in o.soldiers+o.defenders:r.physical=false
 for t in territories.values():
  if not t.has("attack_started"):battles.end("patrol:"+t.id)
  for r in t.militia:r.physical=false
func restore_outcast_occupation():
 # New snapshots retain the explicit flag even after operation history is pruned.
 # A legacy occupation is migrated only if its last recorded capture proves
 # the same frontier operation and it still corresponds to the current owner.
 for t in territories.values():
  if t.id=="frontier" or t.owner!=Outcasts.ID:
   if t.has("outcast_occupation"):t.outcast_occupation=false
   continue
  if t.has("outcast_occupation"):continue
  t["outcast_occupation"]=false
  var history=t.get("history",[])
  if not history is Array:continue
  for i in range(history.size()-1,-1,-1):
   var entry=history[i]
   if not entry is Dictionary or entry.get("outcome","")!="Territory captured":continue
   var o=operations.get(entry.get("operation",""),{})
   if o.get("target","")==t.id and o.get("faction","")==Outcasts.ID and o.get("source","")=="frontier" and o.get("purpose","")=="assault" and (o.get("status","")=="Completed" or o.get("camp_result","")=="Territory captured"):
    t.outcast_occupation=true
   break
func validate()->Array:
 var errors=[];var ids={}
 if territories.size()!=province_count*province_count+1:errors.append("world size")
 for t in territories.values():
  if t.id!="frontier" and t.get("militia",[]).size()>t.garrison:errors.append("garrison accounting")
  for soldier in t.get("militia",[]):
   if ids.has(soldier.id):errors.append("duplicate garrison soldier")
   ids[soldier.id]=true
   if soldier.hp<=0:errors.append("dead garrison soldier")
  if t.owner not in FACTIONS+["neutral"] or t.garrison<0:errors.append("territory invariant")
 for o in operations.values():
  if not territories.has(o.source) or not territories.has(o.target):errors.append("operation geography")
  if o.target=="frontier":errors.append("frontier attack target")
  if o.source=="frontier":
   if o.faction!=Outcasts.ID or o.get("purpose","")!="assault":errors.append("frontier raid")
  elif o.get("purpose","") not in ["reinforce","intercept"] and o.source!=o.target and o.target not in neighbors(o.source):errors.append("operation route")
  for soldier in o.soldiers+o.defenders:
   if ids.has(soldier.id):errors.append("duplicate soldier")
   ids[soldier.id]=true
   if soldier.hp<=0:errors.append("dead operation soldier")
 for r in target.get("guards",[]):
  if ids.has(r.id):errors.append("duplicate custody soldier")
  ids[r.id]=true
 var passenger_ids={};var parked_slots={}
 for v in fleet.vehicles.values():
  if v.status=="Destroyed":
   if not v.passengers.is_empty() or v.cargo>0:errors.append("destroyed vehicle retains shipment")
   continue
  if v.hp<=0 or not territories.has(v.home) or not preload("res://scripts/strategy/war_balance.gd").MODELS.has(v.model):errors.append("invalid vehicle");continue
  if v.passengers.size()>fleet.model(v).capacity:errors.append("passenger capacity")
  for id in v.passengers:
   if passenger_ids.has(id):errors.append("duplicate passenger")
   if id!="trump-unique" and not ids.has(id) and not v.task.begins_with("pursuit:"):errors.append("missing passenger record")
   passenger_ids[id]=true
  if v.status=="Parked":
   var slot=v.home+":"+str(v.slot)
   if parked_slots.has(slot):errors.append("duplicate parking slot")
   parked_slots[slot]=true
 for b in battles.battles.values():
  for side in b.sides.values():
   if side.tickets!=side.enrolled.size()-side.dead.size():errors.append("ticket accounting")
 for r in leaders.records.values():
  if ids.has(r.id):errors.append("duplicate leader")
  ids[r.id]=true
 for b in factions.values():
  if b.cash<0 or b.wood<0:errors.append("negative resources")
 if target.get("id","")!="trump-unique" or not territories.has(key(target.cell)):errors.append("unique target")
 return errors

static func valid_soldier(r)->bool:
 return r is Dictionary and r.get("id") is String and r.get("hp") is int and r.hp>0 and r.hp<=1000000 and r.get("kind") in ["beaver","lumberjack","engineer","musk","outcast","outcast_leader"]

func unit_kind(f)->String:return "beaver" if f=="beaver" else "lumberjack" if f=="redneck" else "outcast" if f==Outcasts.ID else "engineer"
func soldier(f,prefix,pos=Vector2.INF)->Dictionary:
 serial+=1
 var kind=unit_kind(f)
 var health=preload("res://scripts/balance.gd").ENEMIES[kind].hp if kind!="beaver" else 75
 return {"id":prefix+"-"+str(serial),"kind":kind,"faction":f,"hp":health,"position":pos,"patrol":serial%9,"cooldowns":{},"waves":0,"physical":false}
func ensure_rosters():
 var commander_exists=false
 for r in target.get("guards",[]):
  if r.kind=="musk":commander_exists=true
 for t in territories.values():
  for r in t.militia:
   if r.kind=="musk":commander_exists=true
 for o in operations.values():
  for r in o.soldiers+o.defenders:
   if r.kind=="musk":commander_exists=true
 for t in territories.values():
  if t.owner=="neutral":continue
  while t.militia.size()<t.garrison:
   var cell=t.cells[t.militia.size()%t.cells.size()]
   var at=Vector2(cell)*800+Vector2(400,440)
   if t.owner==Outcasts.ID and t.militia.size()>=12:
    var column=t.militia.size()%3-1
    var row=(t.militia.size()-12)/3
    at=t.control+Vector2(column*43,60+row*41)
   var r=soldier(t.owner,t.id,at)
   if t.owner=="spacex" and not commander_exists and not achievements.has("musk-killed") and not leaders.records.has("musk"):
    r.kind="musk";r.hp=190;commander_exists=true
   t.militia.append(r)
func intervention_window(o)->float:
 # Enough time to cross a neighboring province, shown live on the map.
 return maxf(150.0,territories[o.source].control.distance_to(territories[o.target].control)/160.0+120.0)
func custody_position()->Vector2:
 var v=fleet.vehicles.get(target.get("vehicle_id",""),{})
 if not v.is_empty():return fleet.peek_pose(v)
 if target.state=="In Transit" and target.has("far_trip"):return Trip.pose(target.far_trip,target.route,time).position
 return target.position

func interception_waypoint()->Vector2:
 var v=fleet.vehicles.get(target.get("vehicle_id",""),{})
 if not v.is_empty() and not v.route.is_empty():
  return Vector2(v.route[mini(fleet.peek_travel(v).index+3,v.route.size()-1)])
 if target.route.is_empty():return target.position
 var index=Trip.pose(target.far_trip,target.route,time).index if target.has("far_trip") else target.route_index
 return Vector2(target.route[mini(index+3,target.route.size()-1)])

func operation_position(o)->Vector2:
 if o.has("far_march"):return Trip.pose(o.far_march,o.route,time).position
 if o.status=="Traveling":
  for id in o.get("vehicle_ids",[]):
   var v=fleet.vehicles.get(id,{})
   if v.get("status","") in ["Traveling","Loading","Unloading"] and v.task==o.id:return fleet.peek_pose(v)
 if o.get("far_battle",false):return territories[o.target].control
 return o.position

func place_remote_formation(roster:Array,center:Vector2,side:Vector2):
 var occupied={}
 var basis=(Vector2.DOWN if side.is_zero_approx() else side.normalized())
 for i in range(roster.size()):
  var r=roster[i]
  if r.get("physical",false) or r.get("aboard",false):continue
  # Wake records once, off the center line so both sides do not overlap.
  var point=center+basis*(100.0+42.0*floori(i/5.0))+basis.orthogonal()*(float(i%5)-2.0)*44.0
  if exit_locator.is_valid():
   for offset in [Vector2.ZERO,basis*40.0,basis.orthogonal()*40.0,-basis.orthogonal()*40.0,basis*80.0,basis*120.0]:
    var checked=exit_locator.call(point+offset)
    if checked is Vector2 and checked.is_finite() and not occupied.has(checked):
     point=checked;break
  while occupied.has(point):point+=basis*32.0
  occupied[point]=true
  r.position=point
  for key in ["walk_path","walk_goal","walk_index","motor_budget"]:r.erase(key)
  # Old charge/impulse/navigation must not replay after a long inactive trip.
  r.erase("motion")

func prepare_operation_area(o):
 if not local_simulation_center.is_finite():return
 if o.get("far_battle",false):
  var center:Vector2=territories[o.target].control
  if not simulates_position(center):return
  var approach:Vector2=territories[o.source].control-center
  place_remote_formation(o.soldiers,center,approach)
  if not o.has("civic_wave_size"):place_remote_formation(o.defenders,center,-approach)
  o.position=center
  o.erase("far_battle")
 if o.has("far_march") and Trip.near(o.far_march,local_simulation_center,local_simulation_radius):
  var pose=Trip.pose(o.far_march,o.route,time)
  if simulates_position(pose.position):
   o.position=pose.position;o.route_index=pose.index;o.erase("far_march")
   place_remote_formation(o.soldiers,o.position,-Vector2(pose.direction))
   # The lead waypoint just woke up, not necessarily the trailing ranks.
   # Keep their actual route suffix until they can use the local scheduler.
   if o.source=="frontier" and o.faction==Outcasts.ID and siege_step.is_valid():
    for unit in o.soldiers:
     if unit.get("physical",false) or unit.get("aboard",false) or simulates_position(unit.position):continue
     motion.install_route(unit,territories[o.target].control,o.route.slice(o.route_index))
 if o.has("far_stranded"):
  var dt=maxf(0,time-o.far_stranded.at)
  var remaining:Vector2=territories[o.target].control-o.far_stranded.from
  var point:Vector2=o.far_stranded.from+remaining.limit_length(dt*70.0)
  if simulates_position(point):
   place_remote_formation(o.soldiers.filter(func(r):return r.get("stranded",false)),point,-remaining.normalized())
   o.erase("far_stranded")

func advance_army(o,dt):
 if not o.has("route"):o.route=Array(logistics.route(o.position,territories[o.target].control,o.faction,o.target));o.route_index=0
 var speed=(170.0 if o.get("purpose","")=="reinforce" else 85.0)*(.6+.4*o.supply)
 if not o.physical and (o.has("far_march") or not simulates_position(o.position)) and not o.route.is_empty():
  if not o.has("far_march"):o["far_march"]=Trip.start(self,o.route,o.route_index,o.position,speed)
  prepare_operation_area(o)
  if o.has("far_march"):
   if time>=o.far_march.due:
    o.position=o.route[-1];o.route_index=o.route.size();o.erase("far_march");o["far_arrived"]=true
   return
 for r in o.soldiers:
  if r.get("physical",false) or r.get("aboard",false):continue
  if simulates_position(r.get("position",o.position)):
   motion.go(r,territories[o.target].control,dt,W.UNIT_MOTION[r.kind].sprint,o.faction,o.target)
  elif o.source=="frontier" and o.faction==Outcasts.ID and siege_step.is_valid() and simulates_position(o.position) and not r.get("walk_path",[]).is_empty():
   motion.walk(r,dt,W.UNIT_MOTION[r.kind].sprint,r.position)
 var budget=dt*speed
 while budget>0 and o.route_index<o.route.size():
  var point=Vector2(o.route[o.route_index]);var d=o.position.distance_to(point)
  if d<=budget:o.position=point;budget-=d;o.route_index+=1
  else:o.position=o.position.move_toward(point,budget);budget=0

func force_strength(units:Array)->float:
 var result=0.0
 for r in units:
  if r.get("leader",false):result+=maxf(1.0,r.hp/80.0)
  elif r.kind==Outcasts.ELITE:result+=1.0+clampf(r.hp/180.0,0.0,1.7)
  else:result+=clampf(float(r.hp)/70.0,.4,1.0)
 return result

func winning_losses(headcount:int, strength:float, opposing:float)->int:
 var fraction=clampf(opposing/maxf(1.0,strength+opposing)*rng.randf_range(.55,1.12),0.0,.8)
 return mini(maxi(0,headcount-1),roundi(headcount*fraction))

func apply_losses(operation:String, units:Array, count:int, faction:String):
 # Resolve numbers first; touch IDs only once when committing the roster.
 for i in range(mini(count,units.size())):
  var victim=units.pop_back()
  battles.loss(operation,victim.id,victim.get("faction",faction))

func resolve_offscreen(o):
 if o.physical:return
 var attackers=leaders.support(o)
 var defenders=leaders.defending(o)
 for roster in [o.soldiers,o.defenders,attackers,defenders]:
  for r in roster:
   if r.get("physical",false):return
 var t=territories[o.target]
 var attack=(force_strength(o.soldiers)+force_strength(attackers))*(1+.15*factions[o.faction].tech)*o.supply*o.morale
 var defense=(force_strength(o.defenders)+force_strength(defenders))*(1+fort_strength(t)*.45)*(1+.15*factions.get(t.owner,{"tech":0}).tech)*(1 if t.supplied else .7)
 if o.soldiers.is_empty():finish(o);return
 if defense<=0.0:finish(o);return
 var attack_wins=rng.randf()*maxf(.001,attack+defense)<attack
 if attack_wins:
  apply_losses(o.id,o.defenders,o.defenders.size(),t.owner)
  for r in defenders:leaders.kill(r)
  apply_losses(o.id,o.soldiers,winning_losses(o.soldiers.size(),attack,defense),o.faction)
 else:
  if o.has("camp_origin") and o.soldiers.size()>1:
   apply_losses(o.id,o.soldiers,ceili(o.soldiers.size()*.7),o.faction)
   apply_losses(o.id,o.defenders,winning_losses(o.defenders.size(),defense,attack),t.owner)
   if not o.soldiers.is_empty():
    battles.end(o.id);t.militia.append_array(o.defenders);t.garrison=t.militia.size();o.defenders.clear();clear_defense(t)
    t.status="Recovering";t.history.append({"time":time,"operation":o.id,"outcome":"Defenders held"})
    Outcasts.start_return(self,o,"Defenders held");return
  else:
   apply_losses(o.id,o.soldiers,o.soldiers.size(),o.faction)
   apply_losses(o.id,o.defenders,winning_losses(o.defenders.size(),defense,attack),t.owner)
 # One infrastructure update per siege; winners retain their preexisting wounds.
 var pressure=clampf(attack*.9+defense*.4,1.0,75.0)
 if t.buildings.has("fort"):t.buildings.fort.hp=maxf(0,t.buildings.fort.hp-pressure)
 t.base_hp=maxf(0,t.base_hp-pressure*1.5)
 finish(o)
func dispatch_supply(source,destination,f)->String:
 if not territories.has(source) or not territories.has(destination) or source==destination:return ""
 if territories[source].owner!=f or territories[destination].owner!=f or territories[source].stock<40 or factions[f].cash<35 or factions[f].wood<10:return ""
 var route=logistics.route(territories[source].control,territories[destination].control,f)
 if route.size()<2:return ""
 var cars=fleet.available(source,"supply")
 if cars.is_empty():fleet.last_error="No free Supply Truck";return ""
 for delivery in deliveries.values():
  if delivery.destination==destination and delivery.status=="Traveling":return ""
 serial+=1;var id="supply-"+str(serial);factions[f].cash-=35;factions[f].wood-=10;territories[source].stock-=40
 deliveries[id]={"id":id,"faction":f,"source":source,"destination":destination,"position":route[0],"route":Array(route),"index":0,"status":"Traveling","hp":120.0,"cargo":40.0,"physical":false,"assisted":0.0,"distance":0.0}
 var v=cars[0];deliveries[id]["vehicle_id"]=v.id;fleet.assign(v,id,route,[],40.0)
 event(f+" dispatched supplies to "+place(destination));return id
func advance_deliveries(dt):
 for d in deliveries.values():
  if d.status!="Traveling" or d.get("physical",false) or d.has("vehicle_id"):continue
  var remote=Trip.advance_record(self,d,"index",85.0,d.faction)
  if remote<0:d.status="Failed";event("Legacy supply convoy has no permitted route");continue
  if d.has("far_trip"):continue
  var budget=dt*85 if remote==0 else 0.0
  while budget>0 and d.index<d.route.size():
   var point=Vector2(d.route[d.index]);var length=d.position.distance_to(point)
   if length<=budget:d.position=point;budget-=length;d.distance+=length;d.index+=1
   else:d.position=d.position.move_toward(point,budget);d.distance+=budget;budget=0
  var province=territories[key(Vector2i(d.position/800))]
  if hostile(d.faction,province.owner) and province.garrison>0:d.status="Failed";event("A supply convoy was seized by "+province.owner+" in "+place(province.id))
  elif d.index>=d.route.size():complete_delivery(d)
func complete_delivery(d):
 if d.status!="Traveling":return
 var t=territories[d.destination]
 if t.owner!=d.faction:d.status="Failed";event("Supplies lost after occupation of "+place(t.id));return
 d.status="Completed";t.stock=minf(100,t.stock+d.cargo)
 event(d.faction+" delivered supplies to "+place(t.id))
func maintain_diplomacy():
 for f in FACTIONS:fear[f]=maxi(0,fear[f]-1)
 for f in FACTIONS:
  var q=negotiations.get(f,{})
  if not q.is_empty() and q.expires<time:negotiations.erase(f)
func propose(f,kind)->Dictionary:
 var fee=maxi(20,100-trust[f]+maxi(0,-reputation[f]))
 var minimum=AGREEMENT_MIN.get(kind,100)
 var coercion=fear[f]>=65 and kind=="Non-Aggression"
 var q={"faction":f,"kind":kind,"fee":fee,"expires":time+300,"coercion":coercion,"available":trust[f]>=5 and reputation[f]>=minimum or coercion}
 negotiations[f]=q;return q
func accept_terms(f)->bool:
 if not negotiations.has(f):return false
 var q=negotiations[f]
 if q.expires<time or not q.available:return false
 if q.coercion:
  treaties[pair("player",f)]={"kind":"Non-Aggression","kinds":["Non-Aggression"],"until":time+450};trust[f]=maxi(0,trust[f]-4)
  event(f+" accepted a temporary ceasefire under pressure")
 else:
  if not agreement(f,q.kind):return false
 factions[f].cash+=q.fee;negotiations.erase(f);return true
func sabotage(id)->bool:
 if not territories.has(id) or id=="frontier":return false
 var t=territories[id]
 t.sabotaged_until=time+600;t.base_hp=maxf(0,t.base_hp-100);t.stock=maxf(0,t.stock-40)
 event("Infrastructure sabotaged at "+place(id));contracts.contribute("sabotage-"+id);return true
static func valid_payload(s,generation:int=0)->bool:
 if not s is Dictionary or s.get("layout",0)!=3:return false
 for name in ["territories","adjacency","factions","operations","treaties","reputation","trust","fear","negotiations","target","intel","rewards","achievements","logistics","living","deliveries"]:
  if not s.get(name) is Dictionary:return false
 for name in ["seed","serial","rng"]:
  if not s.get(name) is int:return false
 for name in ["time","accumulator","tick_interval","capture_duration"]:
  if not (s.get(name) is float or s.get(name) is int) or not is_finite(float(s[name])):return false
 if s.tick_interval<=0 or s.capture_duration<=0 or s.territories.size() not in [26,50] or not s.get("news") is Array:return false
 if generation>=Topology.LARGE:
  if not Topology.new(generation).valid_territories(s.territories):return false
 for id in s.territories:
  var t=s.territories[id]
  if not t is Dictionary or t.get("id")!=id or t.get("owner") not in FACTIONS+["neutral"]:return false
  if not t.get("cell") is Vector2i or not t.get("cells") is Array or not t.get("control") is Vector2 or not t.get("militia") is Array or not t.get("buildings") is Dictionary or not t.get("queue") is Array:return false
  if id=="frontier" and t.owner!="neutral":return false
  if t.has("outcast_occupation") and not t.outcast_occupation is bool:return false
  if generation<Topology.LARGE and id!="frontier" and t.cells.size()!=9:return false
  if not t.get("garrison") is int or t.garrison<0:return false
  for r in t.militia:
   if not valid_soldier(r):return false
 for o in s.operations.values():
  if not o is Dictionary or not s.territories.has(o.get("source","")) or not s.territories.has(o.get("target","")):return false
  if o.target=="frontier":return false
  if not o.get("soldiers") is Array or not o.get("defenders") is Array:return false
  for r in o.soldiers+o.defenders:
   if not valid_soldier(r):return false
 if s.has("leaders"):
  if not s.leaders is Dictionary:return false
  for name in s.leaders:
   if name!="outcast_leader" and not preload("res://scripts/strategy/leaders.gd").SPECS.has(name):return false
   var r=s.leaders[name]
   if not r is Dictionary or not r.get("id") is String or not r.get("alive") is bool or not r.get("position") is Vector2 or not r.position.is_finite():return false
   if not r.get("hp") is int or r.hp<0 or (r.alive and r.hp==0):return false
   if r.get("kind")!=name or not r.get("route") is Array or not r.get("route_index") is int or r.route_index<0 or r.route_index>r.route.size():return false
 if s.has("fleet"):
  if not s.fleet is Dictionary:return false
  var passenger_ids={};var models=preload("res://scripts/strategy/war_balance.gd").MODELS
  for vid in s.fleet:
   var v=s.fleet[vid]
   if not v is Dictionary or v.get("id")!=vid or not models.has(v.get("model","")) or not s.territories.has(v.get("home","")):return false
   if v.get("faction") not in FACTIONS or v.get("role") not in ["infantry","supply"] or v.model!=v.faction+"_"+v.role:return false
   if not v.get("position") is Vector2 or not v.position.is_finite() or not v.get("route") is Array or not v.get("passengers") is Array:return false
   if not v.get("index") is int or v.index<0 or v.index>v.route.size() or not v.get("slot") is int or v.slot<0 or v.slot>=3:return false
   if not (v.get("hp") is float or v.get("hp") is int) or not is_finite(v.hp) or v.hp<0 or v.hp>models[v.model].hp:return false
   if not (v.get("cargo") is float or v.get("cargo") is int) or not is_finite(v.cargo) or v.cargo<0 or v.cargo>models[v.model].cargo:return false
   if v.get("status") not in ["Parked","Loading","Traveling","Unloading","Returning","Disabled","Destroyed","AwaitingBoarding","Leased"] or not v.get("task") is String:return false
   if v.passengers.size()>models[v.model].capacity or (v.status=="Destroyed" and (v.hp!=0 or not v.passengers.is_empty() or v.cargo>0)):return false
   for point in v.route:
    if not point is Vector2 or not point.is_finite():return false
   for passenger in v.passengers:
    if not passenger is String or passenger_ids.has(passenger):return false
    passenger_ids[passenger]=true
 if s.target.get("id","")!="trump-unique" or not s.target.get("position") is Vector2 or not s.target.get("cell") is Vector2i:return false
 return true

func migrate_legacy(old):
 time=float(old.get("time",0));accumulator=float(old.get("accumulator",0));serial=maxi(serial,old.get("serial",0));rng.state=old.get("rng",rng.state)
 for f in FACTIONS:
  if old.get("factions",{}).has(f):factions[f].merge(old.factions[f],true)
 reputation=old.get("reputation",reputation);trust=old.get("trust",trust);treaties=old.get("treaties",{});rewards=old.get("rewards",{});achievements=old.get("achievements",{})
 news=old.get("news",[])
 Outcasts.register(self)
 _bind_civic_law({})
 var commander=false
 for t in territories.values():
  if t.id=="frontier":continue
  var votes={};var survivors=[]
  for cell in t.cells:
   var previous=old.get("territories",{}).get("%d,%d"%[cell.x,cell.y],{})
   if previous.is_empty():continue
   var f=previous.get("owner",t.owner);votes[f]=votes.get(f,0)+1
   for kind in previous.get("buildings",{}):
    var b=previous.buildings[kind]
    if level(t,kind)<b.level:t.buildings[kind]=b.duplicate(true)
   for r in previous.get("militia",[]):
    if not valid_soldier(r):continue
    var copy=r.duplicate(true)
    if f=="beaver" and copy.kind=="lumberjack":copy.kind="beaver"
    if copy.kind=="musk":
     if commander:copy.kind="engineer"
     else:commander=true
    survivors.append(copy)
  var count=-1
  for f in votes:
   if f in FACTIONS and votes[f]>count:t.owner=f;count=votes[f]
  t.militia=survivors
  for r in t.militia:
   if r.kind!="musk":r.kind=unit_kind(t.owner)
  t.garrison=t.militia.size()
 if old.get("target") is Dictionary:
  target.merge(old.target,true);target.destination="";target.route=[];target.route_index=0;target.physical=false;target.guards=[]
  if target.state in ["Escorted","In Transit"]:target.state="Captured"
  target.owner=territories[key(target.cell)].owner
 # Preserve every surviving active army identity by retiring it into the corresponding province.
 var ids={}
 for t in territories.values():
  for r in t.militia:ids[r.id]=true
 var old_forces=old.get("operations",{}).values().duplicate()
 old_forces.append({"position":target.position,"soldiers":old.get("target",{}).get("guards",[])})
 for o in old_forces:
  if o.get("status","") in ["Completed","Failed","Cancelled"]:continue
  for r in o.get("soldiers",[])+o.get("defenders",[]):
   if not valid_soldier(r) or ids.has(r.id):continue
   var position=r.get("position",o.get("position",Vector2(400,440)));var id=key(Vector2i(position/800))
   if id=="frontier":continue
   var copy=r.duplicate(true)
   if territories[id].owner=="beaver" and copy.kind=="lumberjack":copy.kind="beaver"
   if copy.kind=="musk":
    if commander:copy.kind="engineer"
    else:commander=true
   territories[id].militia.append(copy);territories[id].garrison=territories[id].militia.size();ids[r.id]=true
 if commander:leaders.records.erase("musk")
 leaders.bootstrap()
 if achievements.has("musk-killed") and leaders.records.has("musk"):leaders.kill(leaders.records.musk)
 ensure_rosters();event("Save migrated to 3x3 provinces; surviving forces and permanent progress retained.")

func intercept_convoy(f,source)->String:
 var origin=territories[source]
 if origin.militia.size()<6 or factions[f].cash<80 or fleet.capacity(source)<4:return ""
 var point=interception_waypoint()
 var ordered=origin.militia.duplicate();ordered.sort_custom(func(a,b):return a.get("position",origin.control).distance_squared_to(point)<b.get("position",origin.control).distance_squared_to(point))
 var staging=ordered[0].get("position",origin.control)
 var route=logistics.route(staging,point)
 if route.is_empty():return ""
 serial+=1;var id="intercept-"+str(serial);var units=[]
 for i in range(4):units.append(ordered[i]);origin.militia.erase(ordered[i])
 origin.garrison=origin.militia.size();factions[f].cash-=80
 operations[id]={"id":id,"faction":f,"source":source,"target":key(Vector2i(point/800)),"status":"Traveling","remaining":90.0,"soldiers":units,"defenders":[],"paid":false,"cost":80,"position":staging,"physical":false,"outcome":"","morale":1.0,"supply":1.0,"route":Array(route),"route_index":0,"purpose":"intercept"}
 bind_troop_vehicles(operations[id],route)
 event(f+" sends a road interception force against Trump's convoy");return id
func finish_interception(o):
 if o.soldiers.is_empty():o.status="Failed";o.outcome="Convoy defended";event(o.faction+" failed to intercept the convoy");return
 if not target.guards.is_empty():return
 var convoy=fleet.vehicles.get(target.get("vehicle_id",""),{})
 if not convoy.is_empty():
  if convoy.has("far_trip"):fleet.apply_trip_pose(convoy,fleet.peek_travel(convoy))
  target.erase("vehicle_id");convoy.passengers.clear();convoy.task="";fleet.return_home(convoy)
 target.erase("far_trip")
 target.owner=o.faction;target.guard_faction=o.faction;target.state="Captured";target.position=o.position;target.cell=Vector2i(o.position/800);target.guards=o.soldiers;target.last_move=time
 o.soldiers=[];o.status="Completed";o.outcome="Custody seized";event(o.faction+" intercepted the convoy and took custody of Trump")

func troop_count(id)->int:
 var count=territories[id].garrison
 for o in operations.values():
  if o.target==id and o.status=="Assaulting":count+=o.defenders.size()
 return count
func refresh_economy_display():
 for f in FACTIONS:
  var income=0.0;var expense=0.0
  for t in territories.values():
   if t.owner!=f:continue
   income+=(18+level(t,"workshop")*5+level(t,"resource")*5)*(1.0 if t.supplied else .35)
   expense+=t.garrison*(.3 if f=="redneck" else .42 if f=="spacex" else .35)+fort_strength(t)*1.5
  factions[f].income=income;factions[f].expenses=expense

func import_patrols(members):
 var existing={};var old_commander=null;var commander_dead=false
 for t in territories.values():
  for r in t.militia:existing[r.id]=true
 for id in members:
  var member=members[id]
  if member.get("kind","")=="musk":
   if member.get("dead",false):commander_dead=true
   else:old_commander=member
 if commander_dead or old_commander!=null:
  for t in territories.values():
   for r in t.militia:
    if r.kind=="musk":r.kind="engineer"
 if commander_dead:achievements["musk-killed"]=true
 for id in members:
  var member=members[id]
  if not str(member.get("group","")).begins_with("chunk-") or member.get("dead",false) or existing.has(id):continue
  var zid=key(Vector2i(member.position/800));var t=territories[zid]
  if t.owner=="neutral":continue
  var kind=unit_kind(t.owner);var position=member.position
  if member.kind=="musk" and not commander_dead:kind="musk"
  var record={"id":id,"kind":kind,"hp":maxi(1,member.hp),"position":position,"patrol":t.militia.size()%9,"waves":member.get("waves",0),"cooldowns":member.get("cooldowns",{}).duplicate(true)}
  t.militia.append(record);t.garrison=t.militia.size();existing[id]=true

 # Adopt the unique old commander after importing legacy chunk patrol identities.
 if old_commander!=null:
  leaders.records.erase("musk");leaders.bootstrap()
 elif commander_dead and leaders.records.has("musk"):
  leaders.records.musk.alive=false;leaders.records.musk.hp=0

# Records stay in their owning roster during loading; the fleet references their IDs.
func boarding_point(v)->Vector2:
 return v.position+Vector2(0,-fleet.model(v).size.y*.5-33).rotated(v.heading)
func advance_motors(dt):
 var records=[]
 for t in territories.values():
  if simulates_province(t.id):records.append_array(t.militia)
 for o in operations.values():
  if o.status not in ["Preparing","Traveling","Assaulting","Intercepting"]:continue
  if o.has("far_march") or o.get("far_battle",false):continue
  if o.physical or simulates_province(o.source) or simulates_province(o.target):records.append_array(o.soldiers);records.append_array(o.defenders)
 records.append_array(target.get("guards",[]));records.append_array(leaders.records.values())
 var seen={}
 for r in records:
  if seen.has(r.id) or r.get("aboard",false) or not simulates_position(r.get("position",Vector2.INF)):continue
  seen[r.id]=true
  if not r.get("physical",false):motion.age(r,dt)
  var vid=r.get("boarding_vehicle","")
  if vid=="":continue
  var car=fleet.vehicles.get(vid,{})
  if car.is_empty() or car.status!="Loading":r.erase("boarding_vehicle");continue
  var point=boarding_point(car)
  if not r.get("physical",false):motion.go(r,point,dt,preload("res://scripts/strategy/war_balance.gd").UNIT_MOTION[r.kind].sprint,car.faction)
  if r.position.distance_to(point)<38:
   r["aboard"]=true;r["physical"]=false;r.erase("boarding_vehicle")
func passengers_ready(v)->bool:
 var o=operations.get(v.task,{})
 if o.is_empty():return true
 var not_ready=false
 for r in o.soldiers:
  if r.id not in v.passengers or r.get("aboard",false):continue
  if r.get("physical",false) or simulates_position(r.position):
   not_ready=true;continue
  if not r.has("far_boarding_at"):r["far_boarding_at"]=time+clampf(r.position.distance_to(v.position)/185.0,0.5,35.0)
  if time<float(r.far_boarding_at):not_ready=true;continue
  r["aboard"]=true;r["physical"]=false;r.erase("boarding_vehicle");r.erase("far_boarding_at")
 return not not_ready

func exit_position(v,index,occupied=[])->Vector2:
 var local=Vector2((fleet.model(v).size.x*.5+28)*(1 if index%2==0 else -1),(index/2)*42-fleet.model(v).size.y*.35)
 var point=v.position+local.rotated(v.heading)
 if vehicle_exit_locator.is_valid():return vehicle_exit_locator.call(v,point,occupied)
 return exit_locator.call(point) if exit_locator.is_valid() else point
