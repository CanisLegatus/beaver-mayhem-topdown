extends SceneTree

const Game=preload("res://scripts/game.gd")
const Civilian=preload("res://scripts/systems/npc.gd")
var failures=0

func _initialize():call_deferred("run")

func check(condition:bool,label:String):
 if condition:print("PASS ",label)
 else:
  failures+=1
  push_error("FAIL "+label)

func run():
 var game=Game.new()
 root.add_child(game)
 game.start_level(42)
 game.resume()
 game.sound.muted=true
 game.strategy.set_process(false)
 var state=game.strategy.state
 var living=state.living
 var model=game.level.model
 var nearby=model.investigation.people.values().filter(func(person):return person.alive and game.level.loaded.has(person.cell))
 check(not nearby.is_empty(),"fixture has a local resident")
 var physical=nearby[0] if not nearby.is_empty() else {}
 var position_before=physical.get("position",Vector2.INF)
 var time_before=physical.get("simulated_at",-1.0)
 if not physical.is_empty():physical["physical"]=true
 state.advance(.5,true)
 check(living.pending_residents.is_empty(),"live strategic tick does not queue civilian walking")
 var patrol_count=state.pending_patrols.size()
 check(patrol_count>0 and state.pending_patrols.keys().all(func(id):return state.simulates_province(id)),"live tick queues only nearby patrol work")
 living.pump_residents(state,0)
 state.pump_patrols(0)
 check(living.pending_residents.is_empty() and state.pending_patrols.size()==patrol_count,"expired budget leaves local work queued")
 for _slice in range(120):
  if state.pending_patrols.is_empty():break
  state.pump_patrols(Time.get_ticks_usec()+650)
 check(state.pending_patrols.is_empty(),"deferred local patrol work drains within its slices")
 check(physical.get("position",Vector2.INF)==position_before and physical.get("simulated_at",-1.0)==time_before,"strategic tick does not drive the materialized resident")
 check(state.validate().is_empty(),"draining deferred world updates preserves model invariants")

 var fixture={}
 var destination=Vector2.INF
 for candidate in model.investigation.people.values():
  if not candidate.alive:continue
  var goal:Vector2=model.civilians.goal(candidate,state)
  if game.level.loaded.has(Vector2i(goal/800)):
   fixture=candidate.duplicate(true)
   destination=goal
   break
 check(not fixture.is_empty(),"fixture has a scheduled destination in the loaded area")
 if not fixture.is_empty():
  var npc=Civilian.new()
  npc.setup(game,"keeper",destination)
  npc.case_id=fixture.id
  npc.configure_person(fixture)
  var queries=game.level.planner.queries
  for i in range(15):npc.street_routine(fixture,1.0/60)
  check(npc.position==destination and game.level.planner.queries==queries,"arrived civilians do not consume local navigation queries")

  var territory=state.territories[state.key(Vector2i(destination/800))]
  territory["shot_position"]=destination
  territory["shot_until"]=state.time+7
  npc.street_routine(fixture,1.0/60)
  var budget=npc.shelter_retry
  var selected=npc.roam_target
  for i in range(5):npc.street_routine(fixture,1.0/60)
  check(npc.afraid and npc.shelter_retry<budget and npc.roam_target==selected,"nearby gunfire triggers immediate flight and reuses the selected shelter")
  npc.free()

 game.queue_free()
 await process_frame
 await process_frame
 quit(failures)
