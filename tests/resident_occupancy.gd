extends SceneTree

const Game=preload("res://scripts/game.gd")
const Resident=preload("res://scripts/systems/npc.gd")
const CivilianLife=preload("res://scripts/strategy/civilian_life.gd")
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL "+msg)

func _run()->void:
 var game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true
 var model=game.level.model
 var city=model.civilians
 var state=game.strategy.state
 var data=model.investigation
 var citizen:Dictionary={}
 for row in data.people.values():
  if not city.citizen_record(row) or not city.is_residence(row.get("home_building","")):continue
  var entry:Vector2=city.door(city.buildings[row.home_building])
  game.player.position=entry+Vector2(120,0)
  game.level.stream_at(game.player.position,true)
  if game.level.loaded.has(Vector2i(entry/800)) and not game.level.blocked(entry,18):
   citizen=row;break
 check(not citizen.is_empty(),"live generated reachable doorway for ordinary citizen")
 if citizen.is_empty():quit(1);return
 var id:String=citizen.id
 var bid:String=citizen.home_building
 var porch:Vector2=city.door(city.buildings[bid])
 game.player.position=porch+Vector2(120,0)
 game.level.stream_at(game.player.position,true)
 # Remove unrelated startup presentation; only this exact record is under test.
 for chunk in game.level.loaded.values():
  for npc in chunk.npcs.duplicate():
   if npc.case_id==id:npc.queue_free();chunk.npcs.erase(npc)
 await process_frame
 state.time=CivilianLife.DAY-CivilianLife.OPEN-float(citizen.schedule_offset)+15.0
 city.mark_outdoor(citizen,state.time)
 citizen.position=porch;citizen.cell=Vector2i(porch/800)
 var chunk=game.level.loaded.get(citizen.cell)
 var actor=Resident.new()
 actor.setup(game,"keeper",porch);actor.case_id=id;actor.role="witness";actor.configure_person(citizen)
 chunk.add_child(actor);chunk.npcs.append(actor)
 actor._civilian_step(.025)
 check(actor.is_queued_for_deletion() and not actor.visible and actor not in chunk.npcs,
  "real outdoor NPC reaches the door and is retired")
 check(not citizen.physical and city.current_home(citizen,state)==bid,
  "same record becomes the occupant")
 check(city.home_occupants(bid,state).any(func(p:Dictionary)->bool:return p.id==id),
  "interior reports exact citizen ID")
 check(city.home_occupants("missing-building",state).is_empty(),"invalid interior returns no residents")
 var snapshot:Dictionary=data.snapshot().duplicate(true)
 citizen.erase("indoors_at")
 data.restore(snapshot)
 check(data.people[id].get("indoors_at","")==bid,"occupancy survives investigation save round trip")
 var parked:Vector2=citizen.position
 city.advance(citizen,state,5,true)
 check(citizen.position==parked,"parked indoors: no nominal movement or path job")
 check(game.strategy.resident_spawn(citizen,false,[])==Vector2.INF,"no exterior duplicate during rest hours")
 state.time+=CivilianLife.OPEN+25
 check(city.leave_due(citizen,bid,state),"staggered departure opens at daytime")
 check(game.strategy.resident_spawn(citizen,false,[porch])==Vector2.INF,"busy doorway delays departure")
 check(game.strategy.resident_spawn(citizen,false,[])==porch,"departure uses the actual threshold")
 await process_frame
 game.strategy.update_civilians()
 var copies:=0
 for loaded in game.level.loaded.values():
  for npc in loaded.npcs:
   if npc.case_id==id and not npc.is_queued_for_deletion():copies+=1
 # Real presentation uses its normal slice and budget; give a loaded roster time to reach this ID.
 for attempt in range(60):
  if copies>0:break
  game.strategy.update_civilians()
  for loaded in game.level.loaded.values():
   for npc in loaded.npcs:
    if npc.case_id==id and not npc.is_queued_for_deletion():copies+=1
 check(copies==1 and not citizen.has("indoors_at") and city.current_home(citizen,state).is_empty(),
  "runtime rematerializes exactly one actor and vacates the slot")

 var visit_seen:=false
 for p in data.people.values():
  if not city.citizen_record(p):continue
  for day in range(4):
   state.time=day*CivilianLife.DAY+CivilianLife.VISIT_START+2.0-CivilianLife.OPEN-float(p.schedule_offset)
   var visit:String=city.visit_target(p,state)
   if visit.is_empty():continue
   var plan={}
   var dest:Vector2=city.world_goal(p,state,plan)
   check(visit!=p.home_building and dest==city.door(city.buildings[visit]),"visitor routes to a different actual house")
   check(city.enter_residence(p,visit,dest),"same resident can enter as a visitor")
   check(city.home_occupants(visit,state).any(func(q:Dictionary)->bool:return q.id==p.id),"guest visible under same ID")
   check(not city.home_occupants(p.home_building,state).any(func(q:Dictionary)->bool:return q.id==p.id),"guest never shown at both houses")
   check(not city.leave_due(p,visit,state),"visit stays present during its window")
   state.time+=CivilianLife.VISIT_END-CivilianLife.VISIT_START
   check(city.leave_due(p,visit,state),"visitor leaves when the window closes")
   city.buildings[visit]["destroyed"]=true
   check(city.home_occupants(visit,state).is_empty(),"destroyed building cannot report occupants")
   city.buildings[visit]["destroyed"]=false
   p.alive=false
   check(not city.home_occupants(visit,state).any(func(q:Dictionary)->bool:return q.id==p.id),"death cannot create indoor apparition")
   visit_seen=true
   break
  if visit_seen:break
 check(visit_seen,"deterministic neighboring visit exists on generated map")
 game.queue_free()
 await process_frame
 print("RESIDENT_OCCUPANCY checks=",checks," failures=",failures)
 quit(failures)
