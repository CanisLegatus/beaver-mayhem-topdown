extends SceneTree

const Game=preload("res://scripts/game.gd")
const Search=preload("res://scripts/strategy/road_search.gd")
var errors=0
var game

func _initialize():call_deferred("run")

func check(condition:bool,message:String):
 if condition:print("PASS ",message)
 else:
  errors+=1
  push_error("FAIL "+message)

func settle(keep_waiting:Callable,pump:Callable):
 var deadline=Time.get_ticks_msec()+3000
 while keep_waiting.call() and Time.get_ticks_msec()<deadline:
  pump.call()
  await process_frame

func run():
 game=Game.new()
 root.add_child(game)
 game.start_level(42)
 game.resume()
 game.sound.muted=true
 game.player.set_physics_process(false)
 var level=game.level
 var runtime=game.strategy
 var state=runtime.state
 var civilians=level.model.civilians
 var origin:Vector2=game.player.position
 var goal:Vector2=state.territories["zone-1-2"].control

 # Launch the actual army and resident pipelines, then drive their handoff
 # explicitly so fixed- and variable-frame runs exercise the same cases.
 var soldier={"id":"test-walker","position":origin,"hp":100.0}
 var retired={"id":"test-retired","position":origin,"hp":100.0}
 state.motion.go(soldier,goal,.5,90.0,"")
 state.motion.go(retired,goal,.5,90.0,"")
 runtime.set_process(false)
 var army_pump=func():state.motion.pump(Time.get_ticks_usec()+10000,true)
 army_pump.call()
 check(state.motion.route_tasks.tasks.has(soldier.id),"army planning starts on a worker")
 var new_goal:Vector2=state.territories["zone-2-2"].control
 var changed_request=state.motion.waiting[soldier.id]
 changed_request.goal=new_goal
 retired.physical=true
 var previous_roads=state.logistics.roads
 state.logistics.restore(state.logistics.snapshot(),state)
 check(not is_same(previous_roads,state.logistics.roads),"restoring the road graph installs a distinct snapshot")
 await settle(func():return not state.motion.waiting.is_empty(),army_pump)
 check(state.motion.waiting.is_empty() and soldier.get("walk_goal")==new_goal,"a superseded army route is re-planned from the current request")
 var expected=Array(state.logistics.route(origin,new_goal))
 expected.append(new_goal)
 check(soldier.get("walk_path",[])==expected,"worker and synchronous search produce the same road waypoints")
 check(retired.position==origin and not retired.has("walk_goal"),"worker handoff leaves a physical soldier authoritative")

 # A worker launched with military access must not advance a soldier
 # across a border after that treaty expires.
 for faction in state.FACTIONS:
  if faction!="beaver":
   state.treaties[state.pair("beaver",faction)]={"kind":"Military Access","until":state.time+1}
 var foreign_goal=Vector2.INF
 for territory in state.territories.values():
  if territory.owner not in ["beaver","neutral"] and not state.logistics.route(origin,territory.control,"beaver").is_empty():
   foreign_goal=territory.control
   break
 check(foreign_goal.is_finite(),"the fixture has a route requiring military access")
 if foreign_goal.is_finite():
  var denied={"id":"test-denied","position":origin,"hp":100.0}
  runtime.set_process(true)
  state.motion.go(denied,foreign_goal,.5,90.0,"beaver")
  runtime.set_process(false)
  army_pump.call()
  state.time+=2
  await settle(func():return not state.motion.waiting.is_empty(),army_pump)
  check(state.motion.waiting.is_empty() and denied.position==origin and not denied.has("walk_goal"),"treaty expiry prevents applying a route calculated with old permissions")

 var resident:Dictionary={}
 var request:Dictionary={}
 state.time=civilians.DAY*.3
 for p in level.model.investigation.people.values():
  if not p.alive or p.get("physical",false):continue
  var target:Vector2=civilians.goal(p,state)
  if p.position.distance_to(target)<80:continue
  var candidate:Dictionary=civilians.route_request(p,state,target)
  if candidate.doors.same_room or Search.route(candidate.roads,candidate.query).is_empty():continue
  resident=p
  request=candidate
  break
 check(not resident.is_empty(),"a real resident has a route between schedule locations")
 if not resident.is_empty():
  var civil_pump=func():civilians.pump_routes(state,Time.get_ticks_usec()+10000)
  civilians.route_jobs[resident.id]=.5
  await settle(func():return not civilians.route_jobs.is_empty(),civil_pump)
  var streets=Search.route(request.roads,request.query)
  var expected_civil=Array(request.doors.exit)
  expected_civil.append_array(Array(streets))
  expected_civil.append_array(Array(request.doors.entry))
  expected_civil.append(request.target)
  check(resident.get("civil_route",[])==expected_civil,"worker route preserves doorway order and the resident's destination")
  check(civilians.route_tasks.completed>0,"civilian route was collected from the pool")

 var first_cell=Vector2i(2,2)
 var final_cell=Vector2i(12,12)
 game.player.position=Vector2(first_cell)*800+Vector2(400,400)
 level.stream_at(game.player.position)
 level.pump_stream()
 check(not level.chunk_jobs.tasks.is_empty(),"chunk geometry is dispatched before scene publication")
 game.player.position=Vector2(final_cell)*800+Vector2(400,400)
 level.stream_at(game.player.position)
 await settle(func():return not level.pending.is_empty() or level.planner.revision!=level.nav_revision,level.pump_stream)
 var all_complete=level.loaded.size()==9 and level.pending.is_empty() and level.staging.is_empty()
 for key in level.loaded:
  var chunk=level.loaded[key]
  all_complete=all_complete and absi(key.x-final_cell.x)<=1 and absi(key.y-final_cell.y)<=1
  all_complete=all_complete and chunk.build_complete and chunk.published and chunk.nav!=null
 check(all_complete,"rapid relocation publishes only complete chunks within the new stream window")
 check(level.planner.revision==level.nav_revision and level.planner.grid_jobs.completed>0,"the latest shared navigation raster is published from a worker")
 check(level.chunk_jobs.worker_ids.keys().all(func(id):return id!=OS.get_main_thread_id()),"chunk jobs ran outside the main thread")
 check(state.motion.route_tasks.worker_ids.keys().all(func(id):return id!=OS.get_main_thread_id()),"army road queries ran outside the main thread")

 var retired_chunks=level.chunk_jobs
 game.player.position=Vector2(first_cell)*800+Vector2(400,400)
 level.stream_at(game.player.position)
 level.pump_stream()
 check(not retired_chunks.tasks.is_empty(),"a world can have active chunk tasks at restart")
 game.start_level(43)
 check(retired_chunks.tasks.is_empty() and game.level!=level,"restarting the world releases the old worker handles")

 game.queue_free()
 await process_frame
 await process_frame
 quit(errors)
