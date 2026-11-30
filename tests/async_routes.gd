extends SceneTree

const VehicleNav=preload("res://scripts/strategy/vehicle_navigation.gd")
const Game=preload("res://scripts/game.gd")
var errors=0

func _initialize():call_deferred("run")

func check(ok:bool,description:String):
 if ok:print("PASS ",description)
 else:
  errors+=1
  push_error("FAIL "+description)

func until(done:Callable,pump:Callable):
 var deadline=Time.get_ticks_msec()+4000
 while not done.call() and Time.get_ticks_msec()<deadline:
  pump.call()
  await process_frame

func run():
 var game=Game.new()
 root.add_child(game)
 game.start_level(42,1)
 game.resume()
 game.sound.muted=true
 game.player.set_physics_process(false)
 game.strategy.set_process(false)
 var level=game.level
 var planner=level.planner
 var state=game.strategy.state
 var source=state.territories["zone-2-0"]
 var destination=state.territories["zone-2-1"]
 var origin:Vector2=source.base.road_entry
 game.player.position=origin
 level.stream_at(origin,true)

 var targets=[origin+Vector2(320,40),origin+Vector2(-230,180)]
 var expected=targets.map(func(target):return planner.find_path(level,origin,target,true))
 check(not expected[0].is_empty(),"fixture reaches a destination on the loaded raster")
 check(planner.request_paths(level,"test-stale",origin,targets)==null,"local A* returns control while the worker runs")
 check(not planner.local_jobs.tasks.is_empty(),"local path batch is sent to a worker")
 level.nav_revision+=1
 planner.rebuild(level,true)
 var pump_paths=func():planner.pump_paths(level)
 await until(func():return planner.local_jobs.tasks.is_empty(),pump_paths)
 check(not planner.local_results.has("test-stale"),"old navigation revision is discarded before publication")
 check(planner.request_paths(level,"test-current",origin,targets)==null,"the new revision is requested asynchronously")
 await until(func():return planner.local_results.has("test-current"),pump_paths)
 var actual=planner.request_paths(level,"test-current",origin,targets)
 check(actual==expected,"worker reproduces the synchronous A* waypoints for the same geometry")
 check(not planner.local_jobs.worker_ids.is_empty() and not planner.local_jobs.worker_ids.has(OS.get_main_thread_id()),"local A* ran outside the main thread")

 var vehicle_target:Vector2=targets[0]
 var vehicle_search=VehicleNav.solve.bind(level.loaded.keys(),[],35.0,origin,vehicle_target)
 var expected_vehicle=vehicle_search.call()[0]
 var prepare_vehicle=func():return vehicle_search
 check(planner.request_vehicle_path(level,"test-vehicle",origin,vehicle_target,prepare_vehicle)==null,"large-body static A* also queues to a worker")
 await until(func():return planner.local_results.has("test-vehicle"),pump_paths)
 var actual_vehicle=planner.request_vehicle_path(level,"test-vehicle",origin,vehicle_target,prepare_vehicle)
 check(not expected_vehicle.is_empty() and actual_vehicle==expected_vehicle,"large-body worker keeps the same raw route before physics validation")

 var reserve_pump=func():state.pump_reserve_routes(Time.get_ticks_usec()+10000)
 var original_ids={}
 for t in state.territories.values():
  for soldier in t.militia:original_ids[soldier.id]=soldier.hp
 state.report_attack(destination.id,destination.control)
 state.open_reserve_alert(destination)
 state.request_reserves(destination,"spacex",destination.militia.size(),20,"",true)
 check(state.operations.is_empty() and not state.pending_reserves.is_empty(),"reserve search queues without removing soldiers or allocating trucks")
 await until(func():return state.pending_reserves.is_empty(),reserve_pump)
 check(state.operations.size()==1,"matching reserve batch dispatches one convoy")
 if state.operations.size()==1:
  var operation=state.operations.values()[0]
  var donor=state.territories[operation.source]
  check(donor.militia.size()>=state.reserve_floor(donor) and operation.soldiers.all(func(r):return original_ids.get(r.id,-1)==r.hp),"reserve dispatch preserves donor floor, soldier IDs and wounds")

  var fleet=state.fleet
  var first=fleet.vehicles[operation.vehicle_ids[0]]
  first.status="Traveling"
  var second=fleet.available("zone-0-3","infantry")[0]
  fleet.assign(second,"fixture",state.logistics.route(second.position,state.territories["zone-0-4"].control,second.faction))
  second.status="Traveling"
  var vehicles_before=fleet.vehicles.size()
  var first_passengers=first.passengers.duplicate()
  fleet.queue_reroute(first,Vector2.INF,"blocked")
  fleet.queue_reroute(second,Vector2.INF,"blocked")
  fleet.pump_reroutes()
  check(fleet.reroute_batch.size()==2 and fleet.route_held(first),"two convoys use one worker batch and wait at their current coordinates")
  var previous=second.route.duplicate()
  second.status="Parked"
  await until(func():return fleet.pending_reroutes.is_empty(),fleet.pump_reroutes)
  check(first.index==1 and first.passengers==first_passengers and fleet.vehicles.size()==vehicles_before,"reroute keeps the same vehicle and passengers")
  check(second.status=="Parked" and second.route==previous,"a superseded convoy result is discarded")

  var received=state.logistics.batch_jobs.completed
  fleet.queue_reroute(first,Vector2.INF,"blocked")
  fleet.pump_reroutes()
  state.treaties[state.pair(first.faction,"beaver")]={"kind":"Military Access","until":state.time+50}
  await until(func():return fleet.pending_reroutes.is_empty(),fleet.pump_reroutes)
  check(state.logistics.batch_jobs.completed>=received+2 and first.passengers==first_passengers,"a changed road policy forces a fresh convoy calculation before handoff")

 state.accumulator=state.tick_interval-1
 var logistics=state.logistics
 var pump_supply=func():logistics.pump_supply(state)
 pump_supply.call()
 await until(func():return not logistics.prepared_supply.is_empty(),pump_supply)
 var queries=logistics.supply_queries(state)
 var supply=logistics.Search.supply_batch(logistics.roads,queries)
 check(logistics.prepared_supply.get("supplied",[])==supply,"prefetched supply connectivity matches synchronous calculation")
 logistics.supply(state)
 check(logistics.prepared_supply.is_empty() and state.validate().is_empty(),"applying supply once preserves strategic invariants")
 print("ASYNC_ROUTES failures=",errors," local=",planner.local_jobs.stats()," logistics=",logistics.batch_jobs.stats())
 game.queue_free()
 await process_frame
 await process_frame
 quit(errors)
