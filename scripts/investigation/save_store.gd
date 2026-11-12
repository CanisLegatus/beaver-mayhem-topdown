extends RefCounted
const VERSION=1
const PATH="user://woodland-save.dat"
func clean(value):
 if value is Object:return null
 if value is Dictionary:
  var result={}
  for key in value:result[key]=clean(value[key])
  return result
 if value is Array:
  var result=[]
  for item in value:result.append(clean(item))
  return result
 return value
func save_game(game,path=PATH)->Error:
 for actor in game.combatants:
  if is_instance_valid(actor):game.pursuit.sync(actor)
 var cars=[]
 for car in game.pursuit.vehicles:
  if not is_instance_valid(car):continue
  cars.append({"group":car.group_id,"passengers":car.passengers,"route":car.route,"position":car.position,"index":car.index,"age":car.age,"deployed":car.deployed,"depart_time":car.depart_time})
 var shots=[]
 for shot in game.shots.get_children():
  if shot.is_queued_for_deletion():continue
  shots.append({"position":shot.position,"direction":shot.direction,"kind":shot.kind,"friendly":shot.friendly,"age":shot.age,"speed":shot.speed,"phase":shot.phase,"reflected":shot.reflected})
 var fields=[]
 for field in game.fields.get_children():
  if field.is_queued_for_deletion():continue
  var item={"kind":field.kind,"position":field.position,"owner":field.owner_actor.pursuit_id if is_instance_valid(field.owner_actor) else "","subject":field.subject.pursuit_id if is_instance_valid(field.subject) else ""}
  for key in ["age","lifetime","hp","radius","delay","tick","target","start","direction","stage","deployed","impacted","route","route_index","wave_slot"]:item[key]=field.get(key)
  fields.append(item)
 var state={"version":VERSION,"shots":shots,"fields":fields,"seed":game.world_seed,"player":game.player.position,"hp":game.player.hp,"money":game.money,"damage":game.damage_level,"rate":game.rate_level,"kills":game.kills,"elapsed":game.elapsed,"rumor":game.rumor_known,"case":game.level.model.investigation.snapshot(),"groups":clean(game.pursuit.groups),"members":clean(game.pursuit.members),"serial":game.pursuit.serial,"cars":cars,"populations":clean(game.level.populations),"explored":game.level.explored,"coins":game.coins,"trail":game.pursuit.trail,"trail_base":game.pursuit.trail_base}
 var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
 if file==null:return FileAccess.get_open_error()
 file.store_var(state);file.flush();file.close()
 return DirAccess.rename_absolute(path+".tmp",path)
func load_game(game,path=PATH)->Error:
 if not FileAccess.file_exists(path):return ERR_FILE_NOT_FOUND
 var file=FileAccess.open(path,FileAccess.READ)
 if file==null:return FileAccess.get_open_error()
 var state=file.get_var(false);file.close()
 # Validate before touching the running session; unknown versions remain untouched.
 if not state is Dictionary or state.get("version",0)!=VERSION:return ERR_FILE_UNRECOGNIZED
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
 game.start_level(state.seed)
 for actor in game.combatants:
  if is_instance_valid(actor):actor.queue_free()
 game.combatants=[];game.level.active_enemies=[]
 game.level.model.investigation.restore(state.case)
 game.level.populations=state.populations
 for pop in game.level.populations.values():pop.actors=[]
 game.level.explored=state.get("explored",{})
 game.pursuit.groups=state.groups;game.pursuit.members=state.members;game.pursuit.serial=state.serial
 game.pursuit.trail=state.get("trail",[]);game.pursuit.trail_base=state.get("trail_base",0)
 for member in game.pursuit.members.values():member.actor=null;member.vehicle=null
 for chunk in game.level.loaded.values():game.level.remove_child(chunk);chunk.queue_free()
 game.level.loaded.clear();game.level.pending.clear();game.level.previous_cell=Vector2i(-99,-99)
 game.player.position=state.player;game.player.hp=state.hp
 game.money=state.money;game.damage_level=state.damage;game.rate_level=state.rate;game.kills=state.kills;game.elapsed=state.elapsed;game.rumor_known=state.rumor;game.coins=state.get("coins",[])
 game.camera.reset_smoothing();game.level.stream_at(game.player.position,true)
 for id in game.pursuit.members:
  var member=game.pursuit.members[id]
  if not member.dead and not member.virtual:game.pursuit.materialize(id,member.position,true)
 for info in state.get("cars",[]):
  var car=preload("res://scripts/combat/pursuit_vehicle.gd").new();car.setup(game.pursuit,info.group,info.passengers,info.route);game.world.add_child(car)
  car.position=info.position;car.index=info.index;car.age=info.age;car.deployed=info.deployed;car.depart_time=info.depart_time
  game.pursuit.vehicles.append(car)
  for id in car.passengers:game.pursuit.members[id].vehicle=car
 for info in state.get("shots",[]):
  game.launch(info.position,info.direction,info.kind,info.friendly)
  var shot=game.shots.get_child(-1)
  for key in ["age","speed","phase","reflected"]:shot.set(key,info[key])
 for info in state.get("fields",[]):
  var owner_actor=game.pursuit.members.get(info.owner,{}).get("actor",null)
  var field=game.fields.spawn(info.kind,info.position,owner_actor)
  if field==null:continue
  for key in ["age","lifetime","hp","radius","delay","tick","target","start","direction","stage","deployed","impacted","route","route_index","wave_slot"]:field.set(key,info[key])
  field.subject=game.pursuit.members.get(info.subject,{}).get("actor",null)
 game.resume();return OK
