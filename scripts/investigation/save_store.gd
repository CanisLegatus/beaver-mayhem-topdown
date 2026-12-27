extends RefCounted
const Residences=preload("res://scripts/home/residence_atlas.gd")
const VERSION=4
const PATH="user://woodland-save.dat"
const DISTRICT_PATH="user://woodland-districts-save.dat"
const DISTRICT_STREETS_PATH="user://woodland-streets-save.dat"
const DISTRICT_PLAN_PATH="user://woodland-district-plan-save.dat"
const DISTRICT_LARGE_TEST_PATH="user://woodland-large-district-test-save.dat"
const WORLD_10X_PATH="user://woodland-world-10x-experiment.dat"
const WORLD_30X_PATH="user://woodland-world-30x-fixed-v1.dat"
const FixedSave=preload("res://scripts/investigation/fixed_world_save.gd")
const WORLD_30X_METROPOLIS_PATH="user://woodland-world-30x-metropolis-v1.dat"
const WORLD_30X_METROPOLIS_V2_PATH="user://woodland-world-30x-metropolis-v2.dat"
const WORLD_30X_NEIGHBORHOODS_PATH="user://woodland-world-30x-neighborhoods-v3.dat"
const WORLD_30X_INNER_DISTRICTS_PATH="user://woodland-world-30x-inner-districts-v4.dat"
const WORLD_30X_INNER_THROUGH_STREETS_PATH="user://woodland-world-30x-inner-districts-v5.dat"
const WORLD_30X_INNER_REPLAN_PATH="user://woodland-world-30x-inner-districts-v6.dat"
const WORLD_30X_NORTH_COAST_PATH="user://woodland-world-30x-north-coast-v1.dat"
const WORLD_30X_DISTRICT_IDENTITY_PATH="user://woodland-world-30x-district-identity-v7.dat"
const CivicBuildings=preload("res://scripts/world/civic_buildings.gd")

static func fixed_path_for(model)->String:
 if model==null or model.generation!=FixedSave.GEN or model.world_pack==null:return ""
 if model.north_coast_enabled:return WORLD_30X_NORTH_COAST_PATH
 match model.world_pack.layout_id:
  FixedSave.LAYOUT:return WORLD_30X_PATH
  FixedSave.METROPOLIS_LAYOUT:return WORLD_30X_METROPOLIS_PATH
  FixedSave.METROPOLIS_V2_LAYOUT:return WORLD_30X_METROPOLIS_V2_PATH
  FixedSave.NEIGHBORHOOD_LAYOUT:return WORLD_30X_NEIGHBORHOODS_PATH
  FixedSave.INNER_DISTRICTS_LAYOUT:return WORLD_30X_INNER_DISTRICTS_PATH
  FixedSave.INNER_THROUGH_STREETS_LAYOUT:return WORLD_30X_INNER_THROUGH_STREETS_PATH
  FixedSave.DISTRICT_IDENTITY_LAYOUT:return WORLD_30X_DISTRICT_IDENTITY_PATH
  FixedSave.INNER_REPLAN_LAYOUT:return WORLD_30X_INNER_REPLAN_PATH
 return ""

static func fixed_layout_for(slot:String)->String:
 match slot:
  WORLD_30X_PATH:return FixedSave.LAYOUT
  WORLD_30X_METROPOLIS_PATH:return FixedSave.METROPOLIS_LAYOUT
  WORLD_30X_METROPOLIS_V2_PATH:return FixedSave.METROPOLIS_V2_LAYOUT
  WORLD_30X_NEIGHBORHOODS_PATH:return FixedSave.NEIGHBORHOOD_LAYOUT
  WORLD_30X_INNER_DISTRICTS_PATH:return FixedSave.INNER_DISTRICTS_LAYOUT
  WORLD_30X_INNER_THROUGH_STREETS_PATH:return FixedSave.INNER_THROUGH_STREETS_LAYOUT
  WORLD_30X_DISTRICT_IDENTITY_PATH,WORLD_30X_NORTH_COAST_PATH:return FixedSave.DISTRICT_IDENTITY_LAYOUT
  WORLD_30X_INNER_REPLAN_PATH:return FixedSave.INNER_REPLAN_LAYOUT
 return ""

func clean(value):
 if typeof(value)==TYPE_OBJECT:return null
 if value is Dictionary:
  var result={}
  for key in value:result[key]=clean(value[key])
  return result
 if value is Array:
  var result=[]
  for item in value:result.append(clean(item))
  return result
 return value
func save_game(game,path:String="")->Error:
 var model=game.level.model
 var fixed:bool=model.generation==FixedSave.GEN
 var layout:=""
 if fixed:
  var slot:=fixed_path_for(model)
  if slot.is_empty() or game.world_seed!=FixedSave.SEED or model.world_seed!=FixedSave.SEED:return ERR_INVALID_DATA
  if path.is_empty():path=slot
  elif path!=slot:return ERR_INVALID_PARAMETER
  layout=fixed_layout_for(path)
 elif path.is_empty():path=PATH
 elif not fixed_layout_for(path).is_empty():return ERR_INVALID_PARAMETER
 if path==PATH and game.level.model.generation==11:path=WORLD_10X_PATH
 elif path==PATH and game.level.model.generation==10:path=DISTRICT_LARGE_TEST_PATH
 elif path==PATH and game.level.model.generation==9:path=DISTRICT_PLAN_PATH
 elif path==PATH and game.level.model.generation==8:path=DISTRICT_STREETS_PATH
 elif path==PATH and game.level.model.generation==7:path=DISTRICT_PATH
 if not game.level.model.district_preview.is_empty():return ERR_UNAVAILABLE
 game.strategy.sync()
 for actor in game.combatants:
  if is_instance_valid(actor):game.pursuit.sync(actor)
 var cars=[]
 for car in game.pursuit.vehicles:
  if not is_instance_valid(car):continue
  cars.append({"vehicle_id":car.vehicle_id,"group":car.group_id,"passengers":car.passengers,"route":car.route,"position":car.position,"index":car.index,"age":car.age,"deployed":car.deployed,"depart_time":car.depart_time})
 var shots=[]
 for shot in game.shots.get_children():
  if shot.is_queued_for_deletion():continue
  shots.append({"source_actor":actor_id(shot.source_actor.get_ref()) if shot.source_actor else "","source_position":shot.source_position,"source_home":shot.source_home,"operation_id":shot.operation_id,"damage_override":shot.damage_override,"max_distance":shot.max_distance,"travelled":shot.travelled,"position":shot.position,"direction":shot.direction,"kind":shot.kind,"friendly":shot.friendly,"age":shot.age,"speed":shot.speed,"phase":shot.phase,"reflected":shot.reflected,"faction":shot.faction,"target":actor_id(shot.target_actor)})
 var fields=[]
 for field in game.fields.get_children():
  if field.is_queued_for_deletion():continue
  var item={"kind":field.kind,"position":field.position,"owner":actor_id(field.owner_actor),"subject":actor_id(field.subject),"inactive_for":field.inactive_for,"engineer_id":field.engineer_id}
  for key in ["age","lifetime","hp","radius","delay","tick","target","start","direction","stage","deployed","impacted","route","route_index","wave_slot"]:item[key]=field.get(key)
  fields.append(item)
 var state={"jigota_expires_at":game.jigota_charge.expires_at,"home":game.home_snapshot(),"look_id":game.player_look_id,"equipment":game.equipment.snapshot(),"test_options":{"immortal":game.immortal,"money":game.test_money},"player_effects":{"motion":game.player.locomotion.snapshot(),"blind":game.player.status.blind,"slow":game.player.slow_time,"confused":game.player.confused_time,"body":game.player.body_direction,"aim":game.player.aim},"inventory":game.inventory.snapshot(),"version":VERSION,"strategy":game.strategy.state.snapshot(fixed),"strategy_runtime":{"held":game.strategy.held,"faction":game.strategy.selected_faction,"respawns":game.strategy.respawns},"shots":shots,"fields":fields,"generation":game.level.model.generation,"seed":game.world_seed,"player":game.player.position,"hp":game.player.hp,"money":game.money,"damage":game.damage_level,"rate":game.rate_level,"kills":game.kills,"elapsed":game.elapsed,"rumor":game.rumor_known,"case":game.level.model.investigation.snapshot(),"groups":clean(game.pursuit.groups),"members":clean(game.pursuit.members),"serial":game.pursuit.serial,"cars":cars,"populations":clean(game.level.populations),"explored":game.level.explored,"coins":game.coins,"trail":game.pursuit.trail,"trail_base":game.pursuit.trail_base}
 state["civil_jobs"]=game.work_board.snapshot()
 state["social_dialogue"]=game.social_dialogue.snapshot()
 state["house_access"]=game.house_access.snapshot()
 if fixed:
  var baseline:Dictionary=model.world_pack.case_baseline()
  if not FixedSave.valid_case(baseline):return ERR_INVALID_DATA
  state.home.erase("site") # Fixed address is part of the installed map.
  state["fixed_layout"]=layout
  state["building_state"]=FixedSave.building_state(model.civilians.buildings)
  state["case"]=FixedSave.changes(baseline,state.case)
 if FileAccess.file_exists(path):
  var prior=FileAccess.open(path,FileAccess.READ)
  if fixed and prior==null:return FileAccess.get_open_error()
  if prior!=null:
   var previous=prior.get_var(false);prior.close()
   if fixed and (not previous is Dictionary or previous.get("fixed_layout")!=layout or previous.get("seed")!=FixedSave.SEED or previous.get("generation")!=FixedSave.GEN or previous.get("version")!=VERSION):return ERR_FILE_UNRECOGNIZED
   if previous is Dictionary and previous.get("version",VERSION)<VERSION:
    var backup=path+".v%d.backup"%previous.version
    if not FileAccess.file_exists(backup):
     var backup_error=DirAccess.copy_absolute(path,backup)
     if backup_error!=OK:return backup_error
 var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
 if file==null:return FileAccess.get_open_error()
 file.store_var(state);file.flush();var write_error=file.get_error();file.close()
 if write_error!=OK:return write_error
 return DirAccess.rename_absolute(path+".tmp",path)
func load_game(game,path:String="")->Error:
 var model=game.level.model if is_instance_valid(game) and game.get("level")!=null else null
 var active_fixed:bool=model!=null and model.generation==FixedSave.GEN
 if active_fixed:
  var slot:=fixed_path_for(model)
  if slot.is_empty():return ERR_UNAVAILABLE
  if path.is_empty():path=slot
  elif path!=slot:return ERR_INVALID_PARAMETER
 elif path.is_empty():path=PATH
 var layout:=fixed_layout_for(path)
 if not layout.is_empty() and not active_fixed:return ERR_UNAVAILABLE
 if not FileAccess.file_exists(path):return ERR_FILE_NOT_FOUND
 var file=FileAccess.open(path,FileAccess.READ)
 if file==null:return FileAccess.get_open_error()
 var state=file.get_var(false);file.close()
 # Validate before touching the running session; unknown versions remain untouched.
 if not state is Dictionary or state.get("version",0) not in [1,2,3,VERSION]:return ERR_FILE_UNRECOGNIZED
 for key in ["seed","player","hp","case","groups","members","populations","serial","money","damage","rate","kills","elapsed","rumor"]:
  if not state.has(key):return ERR_FILE_CORRUPT
 if not state.player is Vector2 or not state.case is Dictionary or not state.groups is Dictionary or not state.members is Dictionary:return ERR_FILE_CORRUPT
 for id in state.members:
  var member=state.members[id]
  if not member is Dictionary or not state.groups.has(member.get("group","")) or not member.get("position") is Vector2:return ERR_FILE_CORRUPT
 for group in state.groups.values():
  if not group is Dictionary or not group.get("ids") is Array:return ERR_FILE_CORRUPT
  for id in group.ids:
   if not state.members.has(id):return ERR_FILE_CORRUPT
 var generation=state.get("generation",1)
 if not generation is int or generation not in [1,2,3,4,5,6,7,8,9,10,11,12]:return ERR_FILE_CORRUPT
 var fixed:bool=generation==FixedSave.GEN
 if (not layout.is_empty())!=fixed:return ERR_FILE_CORRUPT
 if fixed:
  if state.get("fixed_layout")!=layout or state.seed!=FixedSave.SEED:return ERR_FILE_UNRECOGNIZED
  if state.version!=VERSION or not state.get("strategy") is Dictionary or state.strategy.get("seed")!=FixedSave.SEED:return ERR_FILE_CORRUPT
  if not active_fixed or model.world_seed!=FixedSave.SEED or model.world_pack.layout_id!=layout:return ERR_UNAVAILABLE
  var baseline:Dictionary=model.world_pack.case_baseline()
  if not FixedSave.valid_case(baseline) or not FixedSave.overlay(baseline,state.case) or not FixedSave.valid_case(baseline):return ERR_FILE_CORRUPT
  if not FixedSave.valid_buildings(state.get("building_state"),model.civilians.buildings):return ERR_FILE_CORRUPT
  if not FixedSave.hydrate_geo(state.strategy,game.strategy.state.territories):return ERR_FILE_CORRUPT
  if layout in [FixedSave.METROPOLIS_V2_LAYOUT,FixedSave.NEIGHBORHOOD_LAYOUT,FixedSave.INNER_DISTRICTS_LAYOUT,FixedSave.INNER_THROUGH_STREETS_LAYOUT,FixedSave.INNER_REPLAN_LAYOUT,FixedSave.DISTRICT_IDENTITY_LAYOUT]:
   CivicBuildings.relocate_saved_administration(model,baseline,state.get("civil_jobs",{}))
  state.case=baseline
 if (path==WORLD_10X_PATH)!=(generation==11):return ERR_FILE_CORRUPT
 if path==DISTRICT_LARGE_TEST_PATH and generation!=10:return ERR_FILE_CORRUPT
 if generation>=10 and state.version!=VERSION:return ERR_FILE_CORRUPT
 if state.version>=2:
  if not state.get("strategy") is Dictionary:return ERR_FILE_CORRUPT
  if state.version==2:
   for key in ["factions","territories","target"]:
    if not state.strategy.get(key) is Dictionary:return ERR_FILE_CORRUPT
   var data=preload("res://scripts/world/world_data.gd").new();data.generate(state.seed)
   var migrated=preload("res://scripts/strategy/world_state.gd").new();migrated.setup(data);migrated.migrate_legacy(state.strategy);migrated.import_patrols(state.members)
   preload("res://scripts/strategy/outcasts.gd").introduce_legacy(migrated,data)
   migrated.leaders.bootstrap()
   state.strategy=migrated.snapshot();state["strategy_runtime"]={}
  if not preload("res://scripts/strategy/world_state.gd").valid_payload(state.strategy,generation):return ERR_FILE_CORRUPT
  if state.strategy.territories.size()!=(50 if generation in [2,3,4,6,7,8,9,10,11,12] else 26):return ERR_FILE_CORRUPT
 var saved_home:Variant=state.get("home",{})
 if saved_home is Dictionary and not Residences.valid_saved(saved_home):return ERR_FILE_CORRUPT
 if fixed:
  # Reject a missing/corrupt replacement map before start_level closes an
  # interior or touches the live session. Pass this exact validated instance on.
  var prepared:Dictionary=preload("res://scripts/world/experiment_loader.gd").new().prepare_fixed(layout!=FixedSave.LAYOUT,layout)
  if not prepared.has("model") or prepared.model.world_pack==null or prepared.model.world_pack.layout_id!=layout:return ERR_FILE_CORRUPT
  if saved_home is Dictionary and saved_home.has("residence_id") and not Residences.available(prepared.model):return ERR_FILE_CORRUPT
  game.start_level(state.seed,generation,false,saved_home if saved_home is Dictionary else {},prepared)
 else:game.start_level(state.seed,generation,false,saved_home if saved_home is Dictionary else {})
 game.equipment.restore(state.get("equipment",{}))
 game.set_player_look(state.get("look_id",game.CLASSIC_LOOK))
 game.jigota_charge.restore(state.get("jigota_expires_at"))
 if state.version==1:
  var world_state=game.strategy.state
  world_state.import_patrols(state.members)
  preload("res://scripts/strategy/outcasts.gd").introduce_legacy(world_state,game.level.model)
  world_state.leaders.bootstrap()
 if state.version>=2:
  game.strategy.state.restore(state.strategy,fixed)
  game.trump.position=game.strategy.state.target.position
  var runtime_state=state.get("strategy_runtime",{})
  game.strategy.held=runtime_state.get("held","");game.strategy.selected_faction=runtime_state.get("faction","beaver");game.strategy.respawns=runtime_state.get("respawns",0)
 for actor in game.combatants:
  if is_instance_valid(actor):actor.queue_free()
 game.combatants=[];game.level.active_enemies=[]
 if fixed:
  # Unlike legacy merging, these are complete reconstructed tables: deletions
  # must survive. Keep the newly installed model's generation-time geometry.
  game.level.model.investigation.people={}
  game.level.model.investigation.clues={}
  for id in state.building_state:
   game.level.model.civilians.buildings[id].merge(state.building_state[id],true)
 game.level.model.investigation.restore(state.case)
 if fixed:game.level.model.investigation.resident_home_buckets()
 game.level.model.civilians.rebuild_resident_index()
 game.bind_keeper()
 game.level.populations=state.populations
 for pop in game.level.populations.values():pop.actors=[]
 game.level.explored=state.get("explored",{})
 game.pursuit.groups=state.groups;game.pursuit.members=state.members;game.pursuit.serial=state.serial
 if state.version<3:
  for id in game.pursuit.members.keys():
   if game.pursuit.members[id].group.begins_with("chunk-"):
    var group=game.pursuit.members[id].group
    if game.pursuit.groups.has(group):game.pursuit.groups[group].ids.erase(id)
    game.pursuit.members.erase(id)
 game.pursuit.trail=state.get("trail",[]);game.pursuit.trail_base=state.get("trail_base",0)
 for id in game.pursuit.members:
  var member=game.pursuit.members[id];member["id"]=id;member.actor=null;member.vehicle=null
 for chunk in game.level.loaded.values():game.level.remove_child(chunk);chunk.queue_free()
 game.level.loaded.clear();game.level.pending.clear();game.level.previous_cell=Vector2i(-99,-99)
 var cheats=state.get("test_options",{})
 game.immortal=cheats.get("immortal",false);game.test_money=cheats.get("money",false)
 game.work_board.restore(state.get("civil_jobs",{}))
 game.player.position=state.player;game.player.hp=state.hp
 game.player.locomotion.restore(state.get("player_effects",{}).get("motion",{}))
 game.player.status.blind=clampf(state.get("player_effects",{}).get("blind",0.0),0,1.5)
 game.inventory.restore(state.get("inventory",{}))
 game.social_dialogue.restore(state.get("social_dialogue",{}))
 game.house_access.restore(state.get("house_access",{}))
 var player_effects=state.get("player_effects",{})
 game.player.slow_time=player_effects.get("slow",0.0);game.player.confused_time=player_effects.get("confused",0.0);game.player.body_direction=player_effects.get("body",Vector2.DOWN);game.player.aim=player_effects.get("aim",Vector2.DOWN)
 if not fixed:
  for p in game.level.model.investigation.people.values():game.level.model.civilians.assign(p)
 game.money=state.money;game.damage_level=state.damage;game.rate_level=state.rate;game.kills=state.kills;game.elapsed=state.elapsed;game.rumor_known=state.rumor;game.coins=state.get("coins",[])
 game.camera.reset_smoothing();game.level.stream_at(game.player.position,true)
 for id in game.pursuit.members:
  var member=game.pursuit.members[id]
  if not member.dead and not member.virtual:game.pursuit.materialize(id,member.position,true)
 # Legacy pursuit cars lease a single existing fleet asset; exhausted fleets leave
 # the same wounded passengers walking at the saved position rather than minting a car.
 for info in state.get("cars",[]):
  var fleet=game.strategy.state.fleet;var vid=info.get("vehicle_id","")
  if not fleet.vehicles.has(vid):
   var f="spacex"
   if not info.passengers.is_empty():
    var r=game.pursuit.members[info.passengers[0]]
    f=r.get("faction","redneck" if r.kind=="lumberjack" else "spacex")
   var distance=INF
   for v in fleet.vehicles.values():
    if v.faction!=f or v.status!="Parked" or v.role!="infantry" or fleet.model(v).capacity<info.passengers.size():continue
    if v.position.distance_to(info.position)<distance:vid=v.id;distance=v.position.distance_to(info.position)
  if vid=="":
   for id in info.passengers:
    var r=game.pursuit.members[id];r.position=info.position;r.virtual=true
   continue
  var car=preload("res://scripts/combat/pursuit_vehicle.gd").new();car.setup(game.pursuit,info.group,info.passengers,info.route,vid);game.world.add_child(car)
  car.position=info.position;car.index=info.index;car.age=info.age;car.deployed=info.deployed;car.depart_time=info.depart_time
  fleet.vehicles[vid].position=info.position
  game.pursuit.vehicles.append(car)
  for id in car.passengers:game.pursuit.members[id].vehicle=car
 game.strategy.update_presence();game.strategy.update_structures();game.strategy.update_transport()
 for info in state.get("shots",[]):
  var shot=game.launch(info.position,info.direction,info.kind,info.friendly,info.get("faction",""),null,false)
  if shot==null:continue
  var source=resolve_actor(game,info.get("source_actor","player" if info.friendly else ""))
  if source is CollisionObject2D:shot.source_actor=weakref(source);shot.source_rid=source.get_rid()
  shot.source_position=info.get("source_position",info.position);shot.source_home=info.get("source_home","");shot.operation_id=info.get("operation_id","")
  for key in ["age","speed","phase","reflected"]:shot.set(key,info[key])
  shot.damage_override=info.get("damage_override",0)
  shot.max_distance=info.get("max_distance",INF);shot.travelled=info.get("travelled",0.0)
  shot.faction=info.get("faction","player" if info.friendly else "");shot.target_actor=resolve_actor(game,info.get("target",""))
 for info in state.get("fields",[]):
  var owner_actor=resolve_actor(game,info.owner)
  var field=game.fields.spawn(info.kind,info.position,owner_actor)
  if field==null:continue
  for key in ["age","lifetime","hp","radius","delay","tick","target","start","direction","stage","deployed","impacted","route","route_index","wave_slot"]:field.set(key,info[key])
  field.engineer_id=info.get("engineer_id",field.engineer_id)
  field.inactive_for=info.get("inactive_for",0.0)
  if field.kind=="turret":field.lifetime=INF
  field.subject=resolve_actor(game,info.subject)
 game.resume()
 if saved_home is Dictionary:game.restore_home_location(saved_home)
 return OK

func actor_id(actor)->String:
 if not is_instance_valid(actor):return ""
 if actor.get("vehicle_id")!=null:return "vehicle:"+str(actor.vehicle_id)
 if actor.get("delivery_id")!=null:return "delivery:"+str(actor.delivery_id)
 if actor.get("boarding")!=null:return "trump-convoy"
 if actor.kind=="player":return "player"
 return actor.strategic_id if actor.strategic_id!="" else actor.pursuit_id
func resolve_actor(game,id):
 if id.begins_with("vehicle:"):
  var vid=id.trim_prefix("vehicle:")
  if game.strategy.vehicle_nodes.has(vid):return game.strategy.vehicle_nodes[vid]
  for car in game.pursuit.vehicles:
   if is_instance_valid(car) and car.vehicle_id==vid:return car
  return null
 if id=="player":return game.player
 if id=="trump-convoy":return game.strategy.convoy
 if id.begins_with("delivery:"):return game.strategy.delivery_nodes.get(id.trim_prefix("delivery:"))
 if game.strategy.soldiers.has(id):return game.strategy.soldiers[id]
 return game.pursuit.members.get(id,{}).get("actor",null)
