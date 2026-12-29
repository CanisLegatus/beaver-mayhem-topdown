extends Node2D
const W=preload("res://scripts/strategy/war_balance.gd")
const CivilianLife=preload("res://scripts/strategy/civilian_life.gd")
const State=preload("res://scripts/strategy/world_state.gd")
var game
var civilian_routes
var local_crowd:Node2D
var physical_civilians={}
var resident_home_buckets={}
var resident_record_source={}
var indexed_resident_count=-1
var resident_seen_at={}
var resident_guests={}
var _candidate_inputs:Array=[]
var _candidate_ids:Array=[]
var civilian_primed=false
var presence_primed=false
var resident_cursor=0
var frame_costs={}
const BACKGROUND_LIMITS=[W.SOLDIER_ROUTE_FRAME_US,W.CIVIL_ROUTE_FRAME_US,W.FLEET_ROUTE_FRAME_US,
 W.RESERVE_ROUTE_FRAME_US,W.SUPPLY_FRAME_US,W.PATROL_FRAME_US,W.RESIDENT_FRAME_US]
var background=preload("res://scripts/strategy/runtime_background.gd").new()
var background_lanes:Array[Callable]=[]
var supply_prepare_pending=false
var overlays_drawn=false
var exit_probe=PhysicsShapeQueryParameters2D.new()
var traffic=preload("res://scripts/strategy/traffic.gd").new()
var state=State.new()
var panic=preload("res://scripts/strategy/panic_routes.gd").new()
var motion=preload("res://scripts/strategy/soldier_motion.gd").new()
var soldiers={}
var soldier_records={}
var structures={}
var bases={}
var delivery_nodes={}
var troop_vehicles={}
var vehicle_nodes={}
var parked_navigation=[]
var parked_signature=""
var strategic_clock=0.0
var ai_grid={}
var grid_clock=0.0
var guard_prompt=""
var clock=0.0
var presentation_phase=0
var last_presentation_tasks=[]
var held=""
var selected_faction="beaver"
var escort_destination=""
var respawns=0
var convoy
var work={}
var siege=preload("res://scripts/strategy/siege_handoff.gd").new()
var battle=preload("res://scripts/strategy/battle_ai.gd").new()
func setup(g):
 civilian_routes=g.level.model.civilians
 game=g;state.setup(game.level.model);motion.setup(state);state.motion.scheduler=weakref(self);state.exit_locator=Callable(self,"unload_position");state.vehicle_exit_locator=Callable(self,"vehicle_exit");battle.setup(self);traffic.setup(self)
 if game.level.model.generation>=8:
  siege.setup(self)
  state.siege_step=siege.advance
  state.civic_dispatch_ready=state.civic_enabled
  State.Dispatch.stage(state)
  civilian_routes.ambient_crowd_enabled=true
  local_crowd=preload("res://scripts/strategy/local_crowd.gd").new()
  local_crowd.setup(game,state)
  add_child(local_crowd)
 state.troops_disembarked.connect(func(pos):game.sound.play_sfx("unload",pos))
 var exit_shape=CircleShape2D.new()
 exit_shape.radius=17.0
 exit_probe.shape=exit_shape
 exit_probe.collision_mask=1
 background_lanes=[pump_soldier_routes,pump_civilian_routes,state.fleet.pump_reroutes,
  state.pump_reserve_routes,pump_supply,pump_patrols,pump_residents]
 update_simulation_locality()
func _process(dt):
 if game.strategy!=self or game.mode not in ["playing","map","strategy"] or game.administration_open:return
 grid_clock-=dt
 if grid_clock<=0:grid_clock=.15;rebuild_grid();traffic.rebuild()
 state.security.player_position=game.player.position
 strategic_clock+=dt
 var strategic_due=strategic_clock>=W.STRATEGIC_STEP
 if strategic_due:
  var began=Time.get_ticks_usec()
  sync(false)
  prepare_strategic_step()
  # Harvest a completed supply result before the first consumer can fall
  # back to a synchronous calculation. Do not start a search on this path.
  if state.accumulator+strategic_clock>=state.tick_interval:
   state.logistics.pump_supply(state,false)
  state.advance(strategic_clock,true);strategic_clock=0.0
  supply_prepare_pending=true
  record_cost("strategy",began)
 # Keep completed route/convoy results available to the following
 # presentation phase, without spending a separate budget for each queue.
 var background_started=Time.get_ticks_usec()
 background.pump(background_lanes,BACKGROUND_LIMITS,background_started+W.STRATEGY_BACKGROUND_FRAME_US)
 if game.perf_timings:game.perf_timings.record("strategy_background",background_started)
 update_guard_prompt()
 update_capture(dt);update_work(dt);update_escort(dt)
 clock-=dt
 if clock<=0:
  var began=Time.get_ticks_usec()
  clock+=.1;last_presentation_tasks=[presentation_phase]
  match presentation_phase:
   0:update_presence(not strategic_due)
   1:update_structures()
   2:update_transport()
   3:update_civilians()
  record_cost(["soldiers","structures","vehicles","civilians"][presentation_phase],began)
  presentation_phase=(presentation_phase+1)%4
  for chunk in game.level.loaded.values():
   var zone=state.key(chunk.data.cell);var revision=state.territories[zone].get("visual_revision",0)
   var pilot:Dictionary=game.level.model.district_preview
   var adjacent:bool=pilot.get("theme","")=="outcast" and maxi(absi(chunk.data.cell.x-pilot.cell.x),absi(chunk.data.cell.y-pilot.cell.y))<=1
   var pilot_look:bool=adjacent and state.has_outcast_occupation(pilot.zone)
   if chunk.get_meta("style_revision",-1)!=revision or chunk.get_meta("outcast_border_art",false)!=pilot_look:
    chunk.set_meta("style_revision",revision);chunk.set_meta("outcast_border_art",pilot_look);chunk.queue_redraw()
    for building in chunk.buildings:
     building.roof.queue_redraw()
     if building.data.has("frontier_art_role") or building.data.has("outcast_role") or building.data.has("regional_style"):building.refresh_district_art()
    if chunk.data.get("district_theme","")=="outcast" or chunk.data.has("regional_style"):
     var now_occupied=state.has_outcast_occupation(zone)
     if chunk.get_meta("last_occupation_art",false)!=now_occupied:
      chunk.set_meta("last_occupation_art",now_occupied)
      for npc in chunk.npcs:
       var p=game.level.model.investigation.people.get(npc.case_id,{})
       if not p.is_empty():npc.configure_person(p)
 for d in state.deliveries.values():
  if d.status=="Traveling" and game.player.position.distance_to(d.position)<350:d.assisted+=dt*85
 for id in state.contracts.accepted:
  var m=state.contracts.accepted[id]
  if m.kind=="build" and game.player.position.distance_to(state.territories[m.territory].control)<350 and not state.territories[m.territory].queue.is_empty():
   m["guard_time"]=m.get("guard_time",0.0)+dt
   if m.guard_time>=30:state.contracts.contribute(id)
 redraw_overlays()

func pump_soldier_routes(deadline:int):
 state.motion.pump(deadline,true)

func pump_civilian_routes(deadline:int):
 civilian_routes.pump_routes(state,deadline)

func pump_supply(deadline:int):
 if state.logistics.pump_supply(state,supply_prepare_pending,deadline):supply_prepare_pending=false

func pump_patrols(deadline:int):
 var started=Time.get_ticks_usec() if game.perf_timings else 0
 state.pump_patrols(deadline)
 if game.perf_timings:game.perf_timings.record("patrol_slice",started)

func pump_residents(deadline:int):
 var started=Time.get_ticks_usec() if game.perf_timings else 0
 state.living.pump_residents(state,deadline)
 if game.perf_timings:game.perf_timings.record("resident_slice",started)

func redraw_overlays():
 var active=held!="" or not work.is_empty()
 if active or overlays_drawn:queue_redraw()
 overlays_drawn=active
func _exit_tree():
 state.motion.stop_routes()
 state.logistics.stop()
 if civilian_routes:civilian_routes.stop_routes()

func update_simulation_locality():
 if not is_instance_valid(game.player):return
 state.local_simulation_center=game.player.position
 state.local_simulation_radius=maxf(1950.0,game.view_world_half().length()+400.0)
 state.local_simulation_zones={}
 for cell in game.level.loaded:
  state.local_simulation_zones[state.key(cell)]=true
 state.local_simulation_zones[state.key(Vector2i(game.player.position/800))]=true

func prepare_strategic_step():
 update_simulation_locality()
 for v in state.fleet.vehicles.values():
  if v.task.begins_with("pursuit-pickup:") and not game.pursuit.groups.has(v.task.trim_prefix("pursuit-pickup:")) and v.status in ["Loading","Traveling","AwaitingBoarding"]:state.fleet.return_home(v)
 for o in state.operations.values():
  if o.status not in ["Assaulting","Traveling","Intercepting"]:continue
  var was_physical=o.physical
  o.physical=false
  state.prepare_operation_area(o)
  if o.has("far_march") or o.get("far_battle",false):continue
  if not was_physical and not state.simulates_province(o.source) and not state.simulates_province(o.target) and not state.simulates_position(o.position):continue
  for records in [o.soldiers,o.defenders,state.leaders.support(o)]:
   for r in records:
    if r.get("aboard",false):continue
    if r.get("physical",false) or (r.get("position",Vector2.INF).distance_to(game.player.position)<1700 and game.level.loaded.has(Vector2i(r.position/800))):o.physical=true;break
   if o.physical:break

func all_rosters(local_only=false)->Array:
 var result=[]
 var patrol_zones=state.local_simulation_zones.duplicate() if local_only else state.territories
 if local_only:
  # Keep a visible pursuer even when it crossed the home province border.
  for actor in soldiers.values():
   if is_instance_valid(actor) and actor.operation_id.begins_with("patrol:"):
    patrol_zones[actor.operation_id.trim_prefix("patrol:")]=true
 for id in patrol_zones:
  var t=state.territories[id]
  var militia:Array=t.militia
  if not militia.is_empty() and state.civic_enabled and state.assault_at(t.id).has("civic_wave_size"):
   # A retained reserve remains inside the station, not an extra ambient wave.
   militia=militia.filter(func(r):return r.get("physical",false))
  if t.owner!="neutral" or not militia.is_empty():
   var patrol="frontier-pack" if t.id=="frontier" else "patrol:"+t.id
   result.append({"records":militia,"faction":t.owner,"operation":patrol,"zone":t.id,"center":t.control})
 for o in state.operations.values():
  if o.status not in ["Traveling","Assaulting","Intercepting"] and o.get("camp_phase","")!="assemble":continue
  if local_only and (o.has("far_march") or o.get("far_battle",false)):continue
  if o.status=="Traveling" and o.has("vehicle_ids"):
   var walkers=o.soldiers.filter(func(r):return not r.get("aboard",false))
   if not walkers.is_empty():result.append({"records":walkers,"faction":o.faction,"operation":o.id,"zone":o.target,"center":o.position})
   continue
  result.append({"records":o.soldiers,"faction":o.faction,"operation":o.id,"zone":o.target,"center":o.position})
  if o.status=="Assaulting":result.append({"records":o.defenders,"faction":state.territories[o.target].owner,"operation":o.id,"zone":o.target,"center":state.territories[o.target].control})
 if state.target.state!="In Transit" and not state.target.get("guards",[]).is_empty():result.append({"records":state.target.guards,"faction":state.target.get("guard_faction",state.target.owner),"operation":"custody-guards","zone":state.key(state.target.cell),"center":state.target.position})
 for r in state.leaders.records.values():
  if not r.alive or (local_only and r.has("far_trip")):continue
  var zone=state.key(Vector2i(r.position/800))
  var operation="leader:"+r.id
  var raid=state.operations.get(r.get("raid",""),{})
  var supporting=raid.get("status","")=="Assaulting" and r.get("raid_arrived",false)
  if supporting:operation=raid.id
  elif r.has("raid"):operation="march:"+r.raid
  elif r.has("raid_retreat"):operation="retreat:"+r.raid_retreat
  else:
   for o in state.operations.values():
    if o.status=="Assaulting" and r in state.leaders.defending(o):operation=o.id;break
  var patrol="patrol:"+zone
  if operation.begins_with("leader:") and state.battles.battles.get(patrol,{}).get("status","")=="Active" and Vector2i(state.territories[zone].get("attack_position",state.territories[zone].control)/800)==Vector2i(r.position/800):
   operation=patrol
  var previous=r.get("registered_battle","")
  if previous!=operation:
   state.battles.withdraw(previous,r.id,r.faction)
   r["registered_battle"]=operation
  if not supporting:state.battles.join(operation,[r],r.faction)
  result.append({"records":[r],"faction":r.faction,"operation":operation,"zone":zone,"center":r.position})
 var grouped=[]
 for roster in result:
  var factions={}
  for record in roster.records:
   var f=record.get("faction",roster.faction)
   if not factions.has(f):factions[f]=[]
   factions[f].append(record)
  for f in factions:
   var part=roster.duplicate();part.records=factions[f];part.faction=f;grouped.append(part)
 return grouped
func record_cost(part:String,began:int):
 frame_costs[part]=maxi(frame_costs.get(part,0),Time.get_ticks_usec()-began)

func sync(full=true):
 for id in soldiers:
  if not soldier_records.has(id):continue
  var r=soldier_records[id]
  var a=soldiers[id]
  r["physical"]=is_instance_valid(a) and not a.is_queued_for_deletion()
  if r.physical:sync_actor(r,a,full)

func sync_damage(a):
 var r=soldier_records.get(a.strategic_id)
 if r!=null:
  r.hp=a.hp
  if a.last_attacker=="player":state.Outcasts.mark_attack(state,r)

func sync_contact(a):
 var r=soldier_records.get(a.strategic_id)
 if r!=null:r["last_contact"]=state.time

func live_position(r)->Vector2:
 var a=soldiers.get(r.id)
 return a.position if is_instance_valid(a) and not a.is_queued_for_deletion() else r.position

func sync_actor(r,a,full:bool):
 r.hp=a.hp
 r["materialized_at"]=state.time
 r.position=a.position
 r["last_seen"]=a.last_seen
 r["ai_state"]=a.state
 if a.visible_target:r["last_contact"]=state.time
 if not full:return
 r["motion"]=motion.capture(a)
 if a.rage:r["rage"]=a.rage.snapshot()
 if a.mist:r["mist"]=a.mist.snapshot()
 r["blind"]=a.status.blind
 r["slow_time"]=a.slow_time
 r["confused_time"]=a.confused_time
 r.waves=a.abilities.waves
 r["pattern"]=a.abilities.pattern
 r["drone_type"]=a.abilities.drone_type
 r["boss_abilities"]=a.boss.snapshot()
 if not r.get("cooldowns") is Dictionary:r["cooldowns"]={}
 for key in ["turret_clock","drone_clock","radio_clock","orbital_clock","shield_clock"]:
  r.cooldowns[key]=a.abilities.get(key)
func virtualize_all():
 sync()
 if not parked_navigation.is_empty():parked_navigation.clear();parked_signature="";game.level.nav_revision+=1
 var civilians=[]
 if is_instance_valid(game.keeper):civilians.append(game.keeper)
 for chunk in game.level.loaded.values():civilians.append_array(chunk.npcs)
 for npc in civilians:
  if is_instance_valid(npc):npc.lod_virtual=true
 for v in state.fleet.vehicles.values():v.physical=false
 for node in vehicle_nodes.values():
  if is_instance_valid(node):node.queue_free()
 vehicle_nodes.clear()
 for r in soldier_records.values():r.physical=false
 soldier_records.clear()
 for node in troop_vehicles.values():
  if is_instance_valid(node):node.queue_free()
 troop_vehicles.clear()
 for a in soldiers.values():
  if is_instance_valid(a):a.queue_free()
 soldiers.clear()
 for o in state.operations.values():o.physical=false
 for d in state.deliveries.values():d.physical=false
 for node in delivery_nodes.values():
  if is_instance_valid(node):node.queue_free()
 delivery_nodes.clear()
 state.target.physical=false
 if is_instance_valid(convoy):convoy.queue_free();convoy=null
func _restore_soldier(r,p):
 var a=game.create_enemy(r.kind,p);a.strategic_id=r.id;a.hp=r.hp;a.max_hp=maxi(preload("res://scripts/balance.gd").ENEMIES[r.kind].hp,r.hp)
 motion.restore(a,r.get("motion",{}))
 if a.rage:a.rage.restore(r.get("rage",{}))
 a.status.blind=r.get("blind",0.0)
 if a.mist:
  a.mist.restore(r.get("mist",{}))
  if a.mist.hidden():a.collision_layer=0
  if a.mist.phasing():a.collision_mask=2;a.collision_layer=0
 a.strategic_ai_clock=float(posmod(r.id.hash(),100))*.001
 a.navigation.clock=float(posmod(r.id.hash(),350))*.001
 a.last_seen=r.get("last_seen",p)
 a.slow_time=r.get("slow_time",0.0);a.confused_time=r.get("confused_time",0.0)
 a.boss.restore(r.get("boss_abilities",{}))
 if a.boss.burrow_time>0:a.collision_layer=0
 a.abilities.waves=r.get("waves",0);a.abilities.pattern=r.get("pattern",0);a.abilities.drone_type=r.get("drone_type",0)
 for key in r.get("cooldowns",{}):a.abilities.set(key,r.cooldowns[key])
 soldiers[r.id]=a;game.level.active_enemies.append(a)
 game.fields.restore_engineer(a,r.id)
 return a

func call_to_door(g,door:Vector2)->void:
 # No update_presence() here: only the response to this address runs.
 var key=state.key(Vector2i(door/800))
 var t=state.territories.get(key,{})
 if t.is_empty() or state.civic_law.encounter(t.owner).kind!="combat":return
 for r in t.militia:
  if g.mode=="station" and (g.station_pursuit==null or g.station_pursuit.visited_other or g.station_pursuit.rows.size()+g.doorway_pursuit.pending_count()>=6):break
  if not r.get("policing",false) or r.hp<=0:continue
  var a=soldiers.get(r.id)
  if not is_instance_valid(a):
   a=_restore_soldier(r,r.position)
   soldier_records[r.id]=r;r.physical=true
   a.operation_id="patrol:"+key;a.faction=t.owner;a.home_cell=t.cell;a.patrol_origin=t.control
  a.set_meta("policing",true)
  g.doorway_pursuit.reinforce(a,g._door_pursuit_route)

func update_presence(refresh_records=true):
 # Handoffs and leader routing consume a fresh actor snapshot, but idle
 # frames need not copy unchanged records for the whole loaded population.
 if refresh_records:sync(false)
 var wanted={};var playing=game.simulating()
 var spawned=0;var deadline=Time.get_ticks_usec()+preload("res://scripts/strategy/war_balance.gd").PRESENTATION_BUDGET_US
 update_simulation_locality()
 var first_pass=not presence_primed;presence_primed=true
 var rosters=all_rosters(true);var zones=[]
 for t in state.territories.values():
  if t.id!="frontier" and t.bounds.grow(300).has_point(game.player.position):zones.append(t.id)
 if zones.is_empty():zones=["frontier"]
 var outcast_patrols=0
 for a in soldiers.values():
  if is_instance_valid(a) and not a.dead and a.kind in ["outcast","outcast_leader"] and state.operations.get(a.operation_id,{}).get("status","")!="Assaulting" and game.level.loaded.has(Vector2i(a.position/800)):outcast_patrols+=1
 var idle_patrols:=0
 if is_instance_valid(local_crowd):
  for current in soldiers.values():
   if is_instance_valid(current) and not current.dead and current.operation_id.begins_with("patrol:") and not current.get_meta("leader",false):idle_patrols+=1
 for roster in rosters:
  var o=state.operations.get(roster.operation,{})

  for i in range(roster.records.size()):
   var r=roster.records[i]
   if r.get("aboard",false) or r.get("hp",0)<=0:continue
   var in_battle=o.get("status","")=="Assaulting" or state.battles.battles.get(roster.operation,{}).get("status","")=="Active"
   if r.get("precinct_exit",false):
    if o.get("status","")=="Assaulting":siege.depart(o,r)
    else:r.erase("precinct_exit")
   var p=r.get("position",Vector2.INF)
   if not p.is_finite():p=roster.center+Vector2(i%3*44,i/3*44);r.position=p
   var visible=playing and game.level.loaded.has(Vector2i(p/800)) and game.player.position.distance_to(p)<(1950 if is_instance_valid(soldiers.get(r.id)) else 1700)
   if not o.is_empty() and o.physical:visible=playing and game.level.loaded.has(Vector2i(p/800))
   if not visible:continue
   var idle_patrol:bool=not r.get("policing",false) and is_instance_valid(local_crowd) and not in_battle and roster.operation.begins_with("patrol:") and not r.get("leader",false) and not r.get("returning",false) and not r.get("frontier_pack",false) and r.get("rally_until",0.0)<=state.time and state.time-r.get("last_contact",-INF)>=30.0
   if idle_patrol and not is_instance_valid(soldiers.get(r.id)):
    # Infrequent deterministic opportunities, near the player but never
    # appearing within sight. Real sorties, leaders and battles are untouched.
    if idle_patrols>=2 or not local_crowd.patrol_window(str(r.id),state.time):continue
    if p.distance_squared_to(game.player.position)>1550.0*1550.0:continue
    p=concealed_patrol_point(r,roster.zone,p)
    if not p.is_finite() or game.level.spawn_in_view(p,game.player.position):continue
    r.position=p
    idle_patrols+=1
   if not r.get("policing",false) and not idle_patrol and not first_pass and not is_instance_valid(soldiers.get(r.id)) and not in_battle and roster.operation.begins_with("patrol:") and state.time-r.get("materialized_at",-INF)>=24.0:
    p=concealed_patrol_point(r,roster.zone,p)
    if not p.is_finite():continue
    r.position=p
   if (r.get("frontier_pack",false) or o.has("camp_origin")) and not first_pass and not is_instance_valid(soldiers.get(r.id)) and game.level.spawn_in_view(p,game.player.position):continue
   if r.kind in ["outcast","outcast_leader"] and not in_battle:
    if not is_instance_valid(soldiers.get(r.id)):
     if outcast_patrols>=W.OUTCAST_NON_BATTLE_CAP:continue
     outcast_patrols+=1
   wanted[r.id]=true
   var a=soldiers.get(r.id)
   if not is_instance_valid(a):
    if is_processing() and (spawned>=preload("res://scripts/strategy/war_balance.gd").PRESENTATION_SPAWN_CAP or (spawned>0 and Time.get_ticks_usec()>deadline)):continue
    if o.get("status","")=="Assaulting" and o.has("civic_wave_size"):
     p=siege.entry(o,r,p)
     if not p.is_finite():continue
     r.position=p
    spawned+=1
    a=_restore_soldier(r,p)
   soldier_records[r.id]=r;r.physical=true
   a.set_meta("policing",r.get("policing",false))
   a.set_meta("leader",r.get("leader",false))
   a.operation_id=roster.operation;a.faction=r.get("faction",roster.faction);a.home_cell=state.territories[roster.zone].cell
   var region=state.territories[roster.zone]
   a.patrol_origin=Vector2(region.cells[i%9])*800+Vector2(400,440) if not region.cells.is_empty() else roster.center
   if roster.operation=="custody-guards":a.patrol_origin=roster.center
   if r.get("frontier_pack",false):a.patrol_origin=r.get("pack_home",r.position)
   if r.get("returning",false):a.patrol_origin=region.control
   r.erase("reserve_point")
 for r in state.leaders.records.values():
  if r.get("physical",false):state.leaders.sync_goal(r,r.position)
 for id in soldiers.keys():
  var a=soldiers[id]
  if not wanted.has(id) or not is_instance_valid(a):
   if is_instance_valid(a):
    if soldier_records.has(id):sync_actor(soldier_records[id],a,true)
    a.queue_free()
   if soldier_records.has(id):soldier_records[id].physical=false;soldier_records.erase(id)
   soldiers.erase(id)
 state.battles.slots(rosters,zones,true)
 for o in state.operations.values():
  if o.status=="Assaulting" and (o.soldiers.is_empty() or o.defenders.is_empty()):state.finish(o)
  if o.status=="Intercepting":state.finish_interception(o)
func free_position(origin,padding=20):
 if not game.level.blocked(origin,padding):return origin
 for radius in range(1,9):
  for angle in range(12):
   var p=origin+Vector2.from_angle(angle*TAU/12)*radius*30
   if game.level.loaded.has(Vector2i(p/800)) and not game.level.blocked(p,padding):return p
 return Vector2.INF
func died(a):
 for r in state.leaders.records.values():
  if r.id==a.strategic_id:r.alive=false;r.hp=0;r.physical=false
 var operation_id=a.operation_id
 for t in state.territories.values():
  for r in t.militia.duplicate():
   if r.id==a.strategic_id:
    # Indoor pursuits use a proxy. Use its actual doorway or roster
    # position, never room-local coordinates for a strategic report.
    var at:Vector2=a.position
    if game.mode in ["home","building","station","transit"]:
     at=state.response_door if state.response_door.is_finite() and t.bounds.has_point(state.response_door) else r.get("position",t.control)
    state.patrol_loss(t.id,a.last_attacker,at if t.owner==a.faction else Vector2.INF)
    t.militia.erase(r)
  if t.id!="frontier":t.garrison=t.militia.size()
 state.battles.loss(operation_id,a.strategic_id,a.faction)
 for o in state.operations.values():
  for records in [o.soldiers,o.defenders]:
   for r in records.duplicate():
    if r.id==a.strategic_id:records.erase(r)
 for r in state.target.guards.duplicate():
  if r.id==a.strategic_id:state.target.guards.erase(r)
 if a.last_attacker=="player":state.contracts.contribute(operation_id);state.contracts.contribute("defend-"+operation_id)
 soldier_records.erase(a.strategic_id)
 soldiers.erase(a.strategic_id)
 if a.kind=="musk":state.achievements["musk-killed"]=true
 if a.last_attacker=="player":state.fear[a.faction]=mini(100,state.fear[a.faction]+8)
func combat(a,dt):battle.update(a,dt)

# Roles, not just faction, decide who's legitimately fighting this battle.
# Police out on a warrant, unrelated patrols and intermittent prop damage
# stay on the ordinary civic path. Affiliation ends with this operation.
func territorial_opponent(a,join_now:=false)->bool:
 if not state.civic_enabled or not game.simulating() or not is_instance_valid(game.player) or game.player.dead:return false
 if a.strategic_id=="" or a.get_meta("policing",false) or a.get_meta("civic_officer",false):return false
 var op:Dictionary=state.operations.get(a.operation_id,{})
 if op.get("status","")!="Assaulting" or op.get("purpose","assault")!="assault":return false
 var side:=str(op.get("player_battle_side",""))
 if side.is_empty() and not join_now:return false
 var zone:=str(op.target)
 if zone=="frontier" or state.key(Vector2i(game.player.position/800.0))!=zone or state.key(Vector2i(a.position/800.0))!=zone:return false
 var record:Dictionary=soldier_records.get(a.strategic_id,{})
 if record.is_empty() or record.get("policing",false):return false
 var defender:=str(state.territories[zone].owner)
 var attacker:=str(op.faction)
 if defender==attacker or defender=="neutral" or attacker=="neutral" or not state.hostile(attacker,defender):return false
 var role:=""
 if record in op.soldiers or record in state.leaders.support(op):role="attacker"
 elif record in op.defenders or record in state.leaders.defending(op):role="defender"
 if role.is_empty():return false
 if side.is_empty() and join_now:
  var protect:bool=state.contracts.accepted.has("defend-"+str(op.id))
  var support:bool=state.contracts.accepted.has("recover-"+str(op.id))
  if protect!=support:side="defender" if protect else "attacker"
  elif held==zone and selected_faction in [attacker,defender]:side="attacker" if selected_faction==attacker else "defender"
  else:
   var knows_attacker:bool=state.has_agreement(attacker,"Joint Operation") or state.allied("player",attacker)
   var knows_defender:bool=state.has_agreement(defender,"Joint Operation") or state.allied("player",defender)
   if knows_attacker!=knows_defender:side="attacker" if knows_attacker else "defender"
   else:side="defender" if role=="attacker" else "attacker"
  # Don't join, or change allegiance, by hurting the ally chosen above.
  if side==role:return false
  op["player_battle_side"]=side
  var allied_faction:String=defender if side=="defender" else attacker
  var names=preload("res://scripts/strategy/news_locale.gd").FACTIONS
  game.view.toast("Сторона боя: "+str(names.get(allied_faction,allied_faction)))
 return side in ["attacker","defender"] and side!=role
func capture_refusal(id,f)->String:
 if id=="frontier" or not state.territories.has(id):return "Эту территорию нельзя захватить."
 var t=state.territories[id]
 if t.owner==f:return "Провинция уже принадлежит выбранной фракции."
 if state.hostile("player",f):return "Выбранная фракция враждебна игроку."
 if not state.hostile(f,t.owner):return "Между выбранной фракцией и владельцем нет вражды."
 if state.civic_enabled:
  if not game.administration_open or str(game.active_portal.get("province",""))!=str(id):
   return "Начните захват у терминала администрации этой провинции." if admin_capture_site(id) else "Начните захват в администрации этой провинции, затем отправляйтесь к её штабу."
 elif game.player.position.distance_to(t.control)>=220:return "Подойдите к штабу, чтобы начать захват."
 return ""

func begin_capture(id,f):
 if capture_refusal(id,f)!="":return false
 if held!="" and held!=id:cancel_capture()
 held=id;selected_faction=f
 var t=state.territories[id]
 t.claimant=f
 state.reputation[t.owner]=mini(-20,state.reputation[t.owner]-15)
 state.treaties.erase(state.pair("player",t.owner));t.status="Contested"
 state.event("Player attacks the headquarters of "+state.place(id));return true

func admin_capture_site(id:String)->bool:
 return bool(state.civic_sites.get(id,{}).get("civil_admin",{}).get("consolidated_hq",false))

func inside_capture_admin(id:String)->bool:
 return admin_capture_site(id) and (game.mode=="building" or game.administration_open) and game.active_portal.get("kind")=="civil_admin" and game.active_portal.get("id")=="hq-"+id

func capture_admin_apron(id:String,at:Vector2)->bool:
 var site:Dictionary=state.civic_sites.get(id,{}).get("civil_admin",{})
 if site.is_empty():return false
 var delta:=at-Vector2(site.door)
 var normal:=Vector2(site.normal)
 var forward:=delta.dot(normal)
 return forward>=5. and forward<=120. and absf(delta.dot(normal.orthogonal()))<=68.

func capture_conditions(id)->Dictionary:
 var t=state.territories[id]
 var leaders=0
 for r in state.leaders.records.values():
  if r.alive and state.hostile(selected_faction,r.faction) and Vector2i(live_position(r)/800)==t.cell:leaders+=1
 var requires_admin:=admin_capture_site(id)
 var inside:=inside_capture_admin(id)
 var anchor:Vector2=state.civic_sites[id].civil_admin.approach if requires_admin else t.control
 var distance:float=game.player.position.distance_to(anchor)
 var in_position:bool=(not inside and game.mode in ["playing","map","strategy"] and not game.administration_open and capture_admin_apron(id,game.player.position)) if requires_admin else distance<100.
 return {"distance":distance,"in_position":in_position,"requires_admin":requires_admin,"inside_admin":inside,"defenders":t.militia.size(),"leaders":leaders,"assault":state.assault_at(id)}

func cancel_capture():
 var t=state.territories[held]
 t.capture=0.0;t.claimant=""
 if t.status=="Contested" and not t.has("attack_started") and state.assault_at(held).is_empty():t.status="Secure"
 held=""

func update_capture(dt):
 if held=="":return
 var t=state.territories[held]
 var conditions=capture_conditions(held)
 if not state.hostile(selected_faction,t.owner) or conditions.distance>2700:cancel_capture();return
 t.claimant=selected_faction;t.status="Contested"
 var clear=conditions.defenders==0 and conditions.leaders==0 and conditions.assault.is_empty()
 if state.capture(held,selected_faction,dt,clear and conditions.in_position):held=""

func begin_sabotage(id)->bool:
 if not state.hostile("player",state.territories[id].owner) or game.player.position.distance_to(state.territories[id].control)>160:return false
 work={"kind":"sabotage","zone":id,"remaining":15.0};game.resume();return true
func update_work(dt):
 if work.is_empty():return
 var t=state.territories[work.zone]
 if game.player.position.distance_to(t.control)>160:work.clear();return
 work.remaining-=dt
 if work.remaining<=0:state.sabotage(t.id);work.clear()
func civic_hospital_for(origin:Vector2,excluded:Array[String]=[])->Dictionary:
 if not bool(state.get("civic_enabled")):return {}
 var law=state.get("civic_law")
 if law==null:return {}
 var candidates:Array=[]
 var civic=game.level.model.get("civic_sites")
 if civic is Dictionary:
  for district:Dictionary in civic.values():
   if not district.has("hospital"):continue
   var site:Dictionary=district.hospital.duplicate()
   if str(site.id) in excluded or not state.territories.has(site.province):continue
   site["faction"]=str(state.territories[site.province].owner)
   site["position"]=site.approach
   candidates.append(site)
 return law.hospital(origin,candidates,func(site:Dictionary):return state.security.allowed(site.province),func(site:Dictionary):
  var t:Dictionary=state.territories[site.province]
  return t.status=="Contested" or not state.assault_at(t.id).is_empty())

func respawn():
 if game.death_presentation_active():return
 var destination:Vector2=game.level.model.spawn
 var hospital_portal:Dictionary={}
 var emergency_home:=false
 var civic:=bool(state.get("civic_enabled"))
 if civic:
  # Recover after the simulated pause, not before a hospital's suitability
  # can change. If a valid site is blocked on the loaded map, try the next.
  state.advance(60,true)
  var excluded:Array[String]=[]
  var origin:Vector2=game.player.position
  while true:
   var site:=civic_hospital_for(origin,excluded)
   if site.is_empty():break
   game.level.stream_at(site.approach,true)
   var candidate:Dictionary=game.building_portals.resolve(game.level,site.id)
   if not candidate.is_empty():
    hospital_portal=candidate;destination=candidate.approach;break
   excluded.append(str(site.id))
  if hospital_portal.is_empty():
   var home:Dictionary=game.level.home_site
   if not home.is_empty() and home.get("door") is Vector2 and home.door.is_finite():
    destination=home.door
    emergency_home=true
 else:
  var best:=INF
  for t in state.territories.values():
   if t.id=="frontier" or state.hostile("player",t.owner) or t.status=="Contested" or t.base_hp<=0:continue
   var d:float=game.player.position.distance_to(t.control)
   if d<best:destination=t.control;best=d
 respawns+=1;game.money=int(game.money*.5)
 game.player.position=destination;game.player.hp=game.player.max_hp;game.player.dead=false;game.player.collision_layer=2;game.player.collision_mask=7;game.player.hit_grace=4;game.player.impacts.velocity=Vector2.ZERO
 game.camera.reset_smoothing();game.level.stream_at(destination,true);sync(false)
 if not civic:state.advance(60)
 game.recovery_notice="";game.resume()
 if not hospital_portal.is_empty():game._enter_resolved_building(hospital_portal)
 elif emergency_home:game.enter_home(true)
func update_structures():
 for collection in [structures,bases]:
  for id in collection.keys():
   if not game.level.loaded.has(collection[id].cell):collection[id].queue_free();collection.erase(id)
 for t in state.territories.values():
  if t.id=="frontier" or not game.level.loaded.has(t.cell):continue
  if not bases.has(t.id):
   var base=preload("res://scripts/strategy/base.gd").new();base.setup(self,t.id);add_child(base);bases[t.id]=base;game.level.nav_revision+=1
  if not t.buildings.is_empty() and not structures.has(t.id):
   var node=preload("res://scripts/strategy/structure.gd").new();node.setup(self,t.id);add_child(node);structures[t.id]=node
func concealed_patrol_point(record,zone:String,prior:Vector2)->Vector2:
 # Keep an ongoing reinforcement or pursuit at its own position; only parked
 # ordinary patrols may pick a new street waypoint when materializing cold.
 if record.get("returning",false) or record.get("rally_until",0.0)>state.time or record.get("last_contact",-INF)+30>state.time:
  return prior if spawn_concealed(prior) else Vector2.INF
 var tour=state.streets.tour(zone)
 var home_cell=Vector2i(prior/800)
 var offset=posmod(record.id.hash(),tour.size())
 for i in range(tour.size()):
  var point:Vector2=tour[(offset+i)%tour.size()]
  if Vector2i(point/800)!=home_cell or point.distance_squared_to(game.player.position)>W.MID_RADIUS*W.MID_RADIUS:continue
  if game.level.blocked(point,22) or not spawn_concealed(point):continue
  var free=true
  for actor in soldiers.values():
   if is_instance_valid(actor) and actor.position.distance_squared_to(point)<42.0*42.0:free=false;break
  if free:return point
 return prior if not game.level.blocked(prior,22) and spawn_concealed(prior) else Vector2.INF

func spawn_concealed(point:Vector2)->bool:
 if not game.level.spawn_in_view(point,game.player.position):return true
 var chunk=game.level.loaded.get(Vector2i(point/800))
 if not is_instance_valid(chunk):return false
 for building in chunk.buildings:
  if not building.reveal and building.roof_alpha>=.99 and building.contains_floor(point):return true
 return false

func resident_candidates(data)->Array:
 if indexed_resident_count!=data.people.size() or not is_same(resident_record_source,data.people):
  resident_record_source=data.people;indexed_resident_count=data.people.size()
  resident_guests.clear()
  resident_home_buckets=data.resident_home_buckets()
  _candidate_inputs.clear()
 # Most ticks retain the same roster. Compare exact ordered inputs, not a hash:
 # body selection uses a cursor, so a change of zone/guest order also matters.
 var zones:Array=state.local_simulation_zones.keys()
 var guest_ids:Array=[]
 for zone in zones:guest_ids.append(resident_guests[zone].keys() if resident_guests.has(zone) else [])
 var displaced_ids:Array=[]
 for id in state.living.displaced:
  if state.local_simulation_zones.has(state.living.displaced[id].destination):displaced_ids.append(id)
 var inputs=[zones,guest_ids,displaced_ids]
 if inputs!=_candidate_inputs:
  var ids={}
  for i in zones.size():
   for id in resident_home_buckets.get(zones[i],[]):ids[id]=true
   for id in guest_ids[i]:ids[id]=true
  for id in displaced_ids:ids[id]=true
  _candidate_inputs=inputs
  _candidate_ids=ids.keys()
 # Public caller previously owned its result. Don't expose the private cache.
 return _candidate_ids.duplicate()

func resident_spawn(p,first_pass:bool,occupied:Array)->Vector2:
 var city=game.level.model.civilians
 var service=p.get("service","")!=""
 var ordinary=p.id.begins_with("citizen-")
 var phase=fposmod(state.time+CivilianLife.OPEN+(0 if service else p.get("schedule_offset",0)),CivilianLife.DAY)
 var working=phase>=CivilianLife.OPEN and phase<CivilianLife.CLOSE and city.usable(p.get("workplace",""))
 var seen:float=resident_seen_at.get(p.id,-INF)
 var legacy:bool=is_instance_valid(game.keeper) and p.id==game.keeper.case_id
 if service and not legacy and not city.service_spawn_allowed(p,state,seen):return Vector2.INF
 var indoors:String=city.current_home(p,state)
 if not indoors.is_empty():
  if not city.leave_due(p,indoors,state):return Vector2.INF
  # The discharge is a doorway crossing; it can be seen happening. No random
  # reappearance elsewhere, and an occupied/blocked threshold simply waits.
  var threshold:Vector2=city.door(city.buildings[indoors])
  if not game.level.loaded.has(Vector2i(threshold/800)):return Vector2.INF
  if threshold.distance_squared_to(game.player.position)>W.MID_RADIUS*W.MID_RADIUS:return Vector2.INF
  if game.level.blocked(threshold,18):return Vector2.INF
  for other in occupied:
   if threshold.distance_squared_to(other)<34.0*34.0:return Vector2.INF
  return threshold
 var candidates=[]
 if first_pass or state.time-seen<24.0:candidates.append(p.position)
 if p.get("missing",false) or (not ordinary and not service):
  # Named witnesses keep their authored placement and investigation address.
  candidates.append(p.position)
 elif working and service:
  candidates.append(city.work_point(p))
 elif service or phase<CivilianLife.OPEN or phase>=CivilianLife.DAY-15:
  if city.usable(p.get("home_building","")):candidates.append(city.home_point(p))
 else:
  if working:
   candidates.append(city.door(city.buildings[p.workplace]) if city.citizen_record(p) and city.is_residence(p.workplace) else city.work_point(p))
  var zone=state.key(p.get("home_cell",p.cell))
  if zone!="frontier":
   var tour=state.streets.tour(zone)
   var route_size:int=tour.size()
   var id_hash:int=p.id.hash()
   var offset:=posmod(id_hash,route_size)
   for i in range(12):
    var point=tour[(offset+i*7)%route_size]
    candidates.append(point+Vector2(posmod(id_hash+31*i,65)-32,posmod(id_hash+17*i,63)-31))
 if not service or not working or first_pass or state.time-seen<24.0:candidates.append(p.position)
 var needs_footprint:bool=city.citizen_record(p)
 for point in candidates:
  var cell=Vector2i(point/800)
  if not game.level.loaded.has(cell) or point.distance_squared_to(game.player.position)>W.MID_RADIUS*W.MID_RADIUS:continue
  # Cheap reachability and concealment first. Footprint membership is a
  # read-only rejection filter; the candidate order and last probes are unchanged.
  if not first_pass and not spawn_concealed(point):continue
  if needs_footprint and city.is_residence(city.building_at(point).get("id","")):continue
  var usable=game.level.civilian_position(point)
  if not game.level.loaded.has(Vector2i(usable/800)) or game.level.blocked(usable,17):continue
  if service and working and not first_pass and state.time-seen>=24.0 and usable.distance_squared_to(point)>40.0*40.0:continue
  if not first_pass and usable!=point and not spawn_concealed(usable):continue
  var clear=true
  for other in occupied:
   if usable.distance_squared_to(other)<34.0*34.0:clear=false;break
  if clear:return usable
 return Vector2.INF

func update_civilians():
 if not game.simulating():return
 update_simulation_locality()
 var first_pass=not civilian_primed;civilian_primed=true
 var spawned=0;var deadline=Time.get_ticks_usec()+W.PRESENTATION_BUDGET_US
 var data=game.level.model.investigation
 var ids=resident_candidates(data)
 for id in physical_civilians:
  if data.people.has(id):data.people[id].physical=false
 physical_civilians.clear()
 var present={};var occupied=[game.player.position]
 if is_instance_valid(game.keeper) and data.people.has(game.keeper.case_id):
  var p=data.people[game.keeper.case_id]
  if game.keeper.lod_virtual and p.alive:
   var point=resident_spawn(p,first_pass,occupied)
   if point.is_finite():
    data.move_person(p,point);p.cell=Vector2i(point/800);p.district=data.district(p.cell)
    game.keeper.position=point
  p.physical=p.alive and game.keeper.position.distance_squared_to(game.player.position)<W.MID_RADIUS*W.MID_RADIUS
  if p.physical:physical_civilians[p.id]=true;resident_seen_at[p.id]=state.time;occupied.append(game.keeper.position)
  present[p.id]=true
 var nodes=[]
 for chunk in game.level.loaded.values():
  for npc in chunk.npcs:nodes.append([chunk,npc])
 for item in nodes:
  var chunk=item[0];var npc=item[1]
  if not is_instance_valid(npc) or npc.is_queued_for_deletion() or not data.people.has(npc.case_id):continue
  var p=data.people[npc.case_id]
  if civilian_routes.nominal_household(p):
   p.physical=false
   npc.queue_free();chunk.npcs.erase(npc);continue
  var cell=Vector2i(npc.position/800)
  var indoors:bool=civilian_routes.is_residence(p.get("indoors_at",""))
  if indoors or not p.alive or not game.level.loaded.has(cell) or npc.position.distance_squared_to(game.player.position)>1950.0*1950.0:
   if not indoors and p.alive:civilian_routes.mark_outdoor(p,state.time)
   npc.queue_free();chunk.npcs.erase(npc);continue
  if cell!=chunk.data.cell:
   var target_chunk=game.level.loaded[cell]
   chunk.npcs.erase(npc);npc.reparent(target_chunk);target_chunk.npcs.append(npc)
  p.physical=true;physical_civilians[p.id]=true;present[p.id]=true;resident_seen_at[p.id]=state.time;occupied.append(npc.position)
  var zone=state.key(cell)
  if zone!=state.key(p.get("home_cell",cell)):
   if not resident_guests.has(zone):resident_guests[zone]={}
   resident_guests[zone][p.id]=true
 for _attempt in range(ids.size()):
  if is_processing() and (Time.get_ticks_usec()>deadline or spawned>=W.PRESENTATION_SPAWN_CAP):break
  resident_cursor=posmod(resident_cursor,ids.size())
  var id=ids[resident_cursor];resident_cursor+=1
  var p=data.people.get(id,{})
  if p.is_empty() or not p.alive or present.has(id) or civilian_routes.nominal_household(p):continue
  var point=resident_spawn(p,first_pass,occupied)
  if not point.is_finite():continue
  spawned+=1;occupied.append(point)
  data.move_person(p,point);p.cell=Vector2i(point/800);p.district=data.district(p.cell)
  var node=preload("res://scripts/systems/npc.gd").new();node.setup(game,"keeper",point);node.role="witness";node.case_id=id;node.configure_person(p)
  var chunk=game.level.loaded[p.cell];chunk.add_child(node);chunk.npcs.append(node)
  civilian_routes.mark_outdoor(p,state.time)
  p.physical=true;physical_civilians[id]=true;resident_seen_at[id]=state.time
  var body=StaticBody2D.new();body.collision_layer=4;body.collision_mask=0;body.set_meta("civilian",node)
  var shape=CollisionShape2D.new();var circle=CircleShape2D.new();circle.radius=17;shape.shape=circle;body.add_child(shape);node.add_child(body)
func update_transport():
 update_simulation_locality()
 var playing=game.simulating()
 var active={};var count=0
 for v in state.fleet.vehicles.values():
  if v.status in ["Destroyed","Leased"]:v.physical=false;continue
  var projected:Vector2=state.fleet.nearby_pose(v)
  var nearby=playing and projected.is_finite() and game.level.loaded.has(Vector2i(projected/800)) and game.player.position.distance_to(projected)<W.MID_RADIUS
  v.physical=false
  if nearby and count<W.VEHICLE_CAP:
   state.fleet.materialize_local(v)
   var node=vehicle_nodes.get(v.id)
   if not is_instance_valid(node):
    node=preload("res://scripts/strategy/vehicle.gd").new();node.setup(self,v.id);add_child(node);vehicle_nodes[v.id]=node
   v.physical=true;active[v.id]=true;count+=1
 for id in vehicle_nodes.keys():
  if not active.has(id):
   if is_instance_valid(vehicle_nodes[id]):vehicle_nodes[id].queue_free()
   vehicle_nodes.erase(id)
 delivery_nodes.clear();troop_vehicles.clear()
 for v in state.fleet.vehicles.values():
  if not is_instance_valid(vehicle_nodes.get(v.id)):continue
  if state.deliveries.has(v.task):delivery_nodes[v.task]=vehicle_nodes[v.id]
  elif state.operations.has(v.task):troop_vehicles[v.id]=vehicle_nodes[v.id]
 var rects=[];var signature=""
 for v in state.fleet.vehicles.values():
  if not v.physical or v.status not in ["Parked","Loading","Unloading","AwaitingBoarding"]:continue
  var size=state.fleet.model(v).size
  rects.append(vehicle_footprint(v,size));signature+=v.id+str(v.position)+str(v.heading)
 parked_navigation=rects
 if signature!=parked_signature:parked_signature=signature;game.level.nav_revision+=1
 var t=state.target
 t.physical=t.state=="In Transit" and t.has("vehicle_id") and is_instance_valid(vehicle_nodes.get(t.get("vehicle_id","")))
 game.trump.visible=t.state not in ["Awaiting Transfer","In Transit"]
 game.trump.position=t.position
 game.level.model.trump.position=t.position;game.level.model.trump.cell=t.cell;game.level.model.trump["state"]=t.state
 if t.state not in ["At Residence","Awaiting Transfer"]:game.level.model.trump.inside=false;game.level.model.trump.outside=t.position
func escort(id)->bool:
 var t=state.territories.get(id,{})
 if t.is_empty() or t.id=="frontier" or state.hostile("player",t.owner) or t.base_hp<=0:return false
 if game.player.position.distance_to(game.trump.position)>100 or state.target.state=="In Transit":return false
 for a in soldiers.values():
  if is_instance_valid(a) and not a.dead and state.hostile("player",a.faction) and a.position.distance_to(state.target.position)<300:return false
 var source=state.territories[state.key(state.target.cell)]
 if state.hostile("player",state.target.owner) and source.garrison>0:return false
 state.target.state="Escorted";state.target.escort="player";state.target.destination=id;escort_destination=id;game.trump.show();return true
func update_escort(dt):
 var t=state.target
 if t.state!="Escorted":return
 var delta=game.player.position-t.position
 if delta.length()>60:
  if game.level.loaded.has(t.cell):t.position+=game.trump.navigation.direction(game,t.position,game.player.position,dt)*235*dt
  else:
   if t.get("escort_route",[]).is_empty() or t.get("escort_index",0)>=t.get("escort_route",[]).size():t.escort_route=Array(state.logistics.route(t.position,game.player.position));t.escort_index=0
   if t.escort_index<t.escort_route.size():
    var p=Vector2(t.escort_route[t.escort_index]);t.position=t.position.move_toward(p,235*dt)
    if t.position.distance_to(p)<25:t.escort_index+=1
 t.cell=Vector2i(t.position/800);game.trump.position=t.position
 var destination=state.territories[t.destination]
 if t.position.distance_to(destination.control)<100:
  t.state="Under Protection";t.owner=destination.owner;t.escort="";t.last_move=state.time;t.escort_route=[]
  state.reward(t.owner,"custody-"+str(state.serial),18);state.achievements["strategic-control"]=true;state.event(t.owner+" took custody of Trump at "+state.place(destination.id))
var nav_rect_revision=-1
var nav_rect_cache=[]
var nav_rect_cells={}
func navigation_rects()->Array:
 if nav_rect_revision==game.level.nav_revision:return nav_rect_cache
 nav_rect_revision=game.level.nav_revision
 nav_rect_cache=parked_navigation.duplicate()
 for base in bases.values():nav_rect_cache.append_array(base.navigation_rects())
 for structure in structures.values():nav_rect_cache.append_array(structure.navigation_rects())
 nav_rect_cells.clear()
 for rect in nav_rect_cache:
  var first=Vector2i((rect.position/800.0).floor());var last=Vector2i((rect.end/800.0).floor())
  for y in range(first.y,last.y+1):
   for x in range(first.x,last.x+1):
    var cell=Vector2i(x,y)
    if not nav_rect_cells.has(cell):nav_rect_cells[cell]=[]
    nav_rect_cells[cell].append(rect)
 return nav_rect_cache

func navigation_blocked(pos:Vector2,padding:float,ignored=Rect2())->bool:
 navigation_rects()
 var first=Vector2i(((pos-Vector2.ONE*padding)/800.0).floor())
 var last=Vector2i(((pos+Vector2.ONE*padding)/800.0).floor())
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):
   for rect in nav_rect_cells.get(Vector2i(x,y),[]):
    if rect!=ignored and rect.grow(padding).has_point(pos):return true
 return false
func _draw():
 if held!="":
  var t=state.territories[held];draw_arc(t.control,48,-PI/2,-PI/2+TAU*t.capture/state.capture_duration,40,Color("efd391"),5)
 if not work.is_empty():draw_arc(state.territories[work.zone].control,40,0,TAU*(1-work.remaining/15),32,Color.RED,4)

func rebuild_grid():
 ai_grid.clear()
 var nodes=game.combatants.duplicate()
 for chunk in game.level.loaded.values():nodes.append_array(chunk.npcs)
 for a in nodes:
  if not is_instance_valid(a) or a.is_queued_for_deletion():continue
  var cell=Vector2i((a.position/96).floor())
  if not ai_grid.has(cell):ai_grid[cell]=[]
  ai_grid[cell].append(a.position)
func avoid(pos,direction)->Vector2:
 if direction.length_squared()<.01:return direction
 var cell=Vector2i((pos/96).floor());var steer=Vector2.ZERO
 for y in range(-1,2):
  for x in range(-1,2):
   for point in ai_grid.get(cell+Vector2i(x,y),[]):
    var delta=point-pos;var distance=delta.length()
    if distance<1 or distance>65:continue
    if delta.dot(direction)>0:steer+=direction.orthogonal()*.9-delta.normalized()*(1-distance/65)
 return (direction+steer).normalized()
func update_guard_prompt():
 if game.mode!="playing":return
 var zone=state.key(Vector2i(game.player.position/800))
 if state.security.allowed(zone):return
 var f=state.territories[zone].owner;var r=state.security.memory(f)
 if not r.active or r.guard=="" or r.deadline>0:return
 var a=soldiers.get(r.guard)
 if not is_instance_valid(a) or a.dead:return
 if a.position.distance_to(game.player.position)>95 or not game.line_clear(a.position,game.player.position):return
 if state.security.warned(f):
  game.view.strategy_menu();game.view.strategy_view.guard_dialogue(zone)

func vehicle_clear(a,b)->bool:
 for footprint in parked_navigation:
  var rect=footprint.grow(18)
  if rect.has_point(a) or rect.has_point(b):return false
  var corners=[rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)]
  for i in range(4):
   if Geometry2D.segment_intersects_segment(a,b,corners[i],corners[(i+1)%4])!=null:return false
 return true

func unload_position(point:Vector2)->Vector2:
 if not game.level.loaded.has(Vector2i(point/800)):return point
 if not game.level.blocked(point,18):return point
 # Only a nearby exit is allowed: blocked passengers wait aboard for the next attempt.
 for offset in [Vector2(40,0),Vector2(-40,0),Vector2(0,40),Vector2(0,-40)]:
  if not game.level.blocked(point+offset,18):return point+offset
 return Vector2.INF


func vehicle_footprint(v,size:Vector2)->Rect2:
 var sine=absf(sin(v.heading))
 var cosine=absf(cos(v.heading))
 var extent=Vector2(cosine*size.x+sine*size.y,sine*size.x+cosine*size.y)*.5
 return Rect2(v.position-extent,extent*2)

func vehicle_exit(v,preferred:Vector2,occupied:Array)->Vector2:
 var half:Vector2=state.fleet.model(v).size*.5
 var footprint=vehicle_footprint(v,half*2)
 var local=(preferred-Vector2(v.position)).rotated(-v.heading)
 var side=1.0 if local.x>=0 else -1.0
 var anchors=[local,Vector2(side*(half.x+24),0),Vector2(-side*(half.x+24),0),
  Vector2(0,half.y+24),Vector2(0,-half.y-24),Vector2(side*(half.x+24),half.y),
  Vector2(-side*(half.x+24),half.y)]
 for anchor in anchors:
  var start:Vector2=v.position+anchor.rotated(v.heading)
  if not unload_ground(start,footprint):continue
  for around in [Vector2.ZERO,Vector2(38,0),Vector2(-38,0),Vector2(0,38),Vector2(0,-38),Vector2(65,26),Vector2(-65,26)]:
   var point:Vector2=start+around.rotated(v.heading)
   var at=(point-Vector2(v.position)).rotated(-v.heading)
   if absf(at.x)<half.x+18 and absf(at.y)<half.y+18:continue
   if occupied.any(func(p):return point.distance_squared_to(p)<36.0*36.0):continue
   if not unload_ground(point,footprint):continue
   if not start.is_equal_approx(point) and not game.line_clear(start,point):continue
   var crowded=game.player.position.distance_squared_to(point)<35.0*35.0
   if not crowded:
    for actor in game.nearby_combatants(point,42):
     if is_instance_valid(actor) and not actor.dead and actor.position.distance_squared_to(point)<35.0*35.0:crowded=true;break
   if not crowded:return point
 return Vector2.INF


func unload_ground(point:Vector2,footprint:Rect2)->bool:
 if game.level.blocked(point,18,footprint):return false
 if not game.level.loaded.has(Vector2i((point/800).floor())):return true
 exit_probe.transform=Transform2D(0.0,point)
 return game.physics_space().intersect_shape(exit_probe,1).is_empty()
