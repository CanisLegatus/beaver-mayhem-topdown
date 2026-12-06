extends SceneTree

const GAME=preload("res://scripts/game.gd")
var game
var elapsed=0.0
var stage=-1
var previous_us=0
var samples=[]
var max_calls=0
var max_objects=0
var traversed={}
var start=Vector2.ZERO
var without_ai="--without-npc-ai" in OS.get_cmdline_user_args()
var timings=preload("res://tests/frame_timings.gd").new() if "--subsystems" in OS.get_cmdline_user_args() else null
var mist_night="--outcast-night" in OS.get_cmdline_user_args()

var engineers_only="--engineers-15" in OS.get_cmdline_user_args()

func _initialize():
 call_deferred("run")

func run():
 root.size=Vector2i(960,540)
 root.content_scale_size=root.size
 game=GAME.new();root.add_child(game)
 seed(42)
 game.start_level(42);game.resume()
 game.sound.muted=true;game.immortal=true
 game.low_quality="--mobile-visuals" in OS.get_cmdline_user_args()
 game.perf_timings=timings
 game.strategy.state.perf_timings=timings
 process_frame.connect(sample)

func sample():
 var expected_mode="map" if stage==2 else "playing"
 if game.mode!=expected_mode:
  push_error("PROFILE interrupted in stage %d (%s), expected %s" % [stage,game.mode,expected_mode])
  process_frame.disconnect(sample)
  game.queue_free()
  call_deferred("quit",2)
  return
 var now=Time.get_ticks_usec()
 var dt=minf(.15,root.get_process_delta_time())
 elapsed+=dt
 var next_stage=mini(3,int(elapsed/6.0))
 if stage!=next_stage:
  if stage>=0:
   report()
   if timings:timings.report();timings.reset()
  stage=next_stage
  samples.clear()
  max_calls=0;max_objects=0
  if stage==0:
   var cell=Vector2i(game.player.position/800)
   start=Vector2(cell)*800+Vector2(400,440)
   game.player.position=start
   game.level.stream_at(start,true);game.camera.reset_smoothing()
  elif stage==1:
   game.controls.reset()
   var state=game.strategy.state
   var battle=state.territories[state.key(Vector2i(game.player.position/800))]
   if mist_night:
    var camps=state.territories.frontier.get("camps",{}).values()
    if not camps.is_empty():battle=state.territories[camps[0].target]
    elif battle.id=="frontier":battle=state.territories["zone-1-2"]
    state.time=game.level.model.civilians.DAY*.75
   elif battle.id=="frontier":battle=state.territories["zone-1-2"]
   game.player.position=battle.control+Vector2(140,-40)
   game.level.stream_at(game.player.position,true);game.camera.reset_smoothing()
   state.report_attack(battle.id,game.player.position)
   var enemy_count=12 if mist_night else 15 if engineers_only else 18
   var denominator=15.0 if engineers_only and not mist_night else 18.0
   var spawned=0
   for i in range(enemy_count):
    var point=game.player.position+Vector2.from_angle(i*TAU/denominator)*Vector2(350,240)
    var kind="outcast" if mist_night else "engineer" if engineers_only else ["engineer","lumberjack"][i%2]
    if game.level.blocked(point,20):point=game.strategy.free_position(point,20)
    if not point.is_finite():continue
    var actor=game.create_enemy(kind,point);actor.faction="outcast" if mist_night else "spacex"
    actor.alerted=true;actor.last_seen=game.player.position;spawned+=1
   print("PROFILE_FIXTURE enemies=",spawned," of ",enemy_count," engineers_only=",engineers_only," mist_night=",mist_night)
   if mist_night:
    var point=game.strategy.free_position(game.player.position-Vector2(265,0),27)
    if point.is_finite():
     var boss=state.territories.frontier.militia.filter(func(r):return r.kind=="outcast_leader")[0]
     boss.position=point
     boss["mist"]={"ambush":.2}
     game.strategy.update_presence()
     var node=game.strategy.soldiers.get(boss.id)
     if is_instance_valid(node):node.position=point;node.mist.ambush_cooldown=.2
     game.player.status.apply_blind()
   game.controls.right_id=2;game.controls.aiming=Vector2.RIGHT
  elif stage==2:
   game.controls.reset();game.view.toggle_map()
  else:
   process_frame.disconnect(sample)
   print("STREAM crossed_chunks=",traversed.size()," max_slice_us=",game.level.max_stream_slice_us," max_step_us=",game.level.max_stream_step_us," max_publish_us=",game.level.max_publish_us)
   print("PRESENTATION_MAX_US ",game.strategy.frame_costs)
   print("CIVIL_US step=",game.strategy.state.living.max_advance_us," routes=",game.level.model.civilians.max_route_slice_us)
   if "chunk_jobs" in game.level:
    print("WORKERS chunks=",game.level.chunk_jobs.stats()," grid=",game.level.planner.grid_jobs.stats(),
     " civilians=",game.level.model.civilians.route_tasks.stats()," soldiers=",game.strategy.state.motion.route_tasks.stats())
   if "local_jobs" in game.level.planner:
    print("ROUTE_WORKERS paths=",game.level.planner.local_jobs.stats(),
     " logistics=",game.strategy.state.logistics.batch_jobs.stats())
   print("STATE ",game.strategy.state.validate())
   game.sound.muted=true
   game.queue_free()
   finish.call_deferred()
   return
 if timings:timings.frames+=1
 if without_ai:
  for actor in game.combatants:
   if is_instance_valid(actor):actor.set_physics_process(false)
 if stage==0:
  game.player.position=start+Vector2(850.0*elapsed,0)
  traversed[Vector2i(game.player.position/800)]=true
 if previous_us>0 and fmod(elapsed,6.0)>.75:
  samples.append((now-previous_us)/1000.0)
  max_calls=maxi(max_calls,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
  max_objects=maxi(max_objects,int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
 previous_us=now

func report():
 if samples.is_empty():return
 samples.sort()
 print("PROFILE ",["traversal","outcast_night" if mist_night else "combat","map"][stage]," frames=",samples.size(),
  " median_ms=",samples[samples.size()/2],
  " p95_ms=",samples[mini(samples.size()-1,int(samples.size()*.95))],
  " p99_ms=",samples[mini(samples.size()-1,int(samples.size()*.99))],
  " draw_calls=",max_calls," nodes=",max_objects,
  " static_bytes=",Performance.get_monitor(Performance.MEMORY_STATIC))

func finish():
 await process_frame
 await process_frame
 quit()
