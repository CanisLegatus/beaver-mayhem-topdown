extends SceneTree
var game
var errors=0
func _initialize():call_deferred("run")
func frames(n):
 for i in range(n):await process_frame
func check(ok,message):
 if ok:print("PASS ",message)
 else:errors+=1;push_error("FAIL "+message)
func run():
 game=preload("res://scripts/game.gd").new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true;game.set_immortal(true)
 game.view.set_process(false);game.player.set_physics_process(false)
 var level=game.level;var rt=game.strategy
 game.player.position=Vector2(1800,10040);level.stream_at(game.player.position,true)
 await frames(120)
 level.max_stream_slice_us=0;level.stream_steps=0
 var cell=Vector2i(game.player.position/800)
 var queued=false;var max_chunks=0;var complete=true;var duplicate=false;var samples=[];var stamp=Time.get_ticks_usec()
 for i in range(660):
  game.player.position.x+=230.0/60
  var next=Vector2i(game.player.position/800)
  if next!=cell:
   cell=next;var before=level.loaded.size();level.stream_at(game.player.position)
   if not level.pending.is_empty() and level.loaded.size()<=before:queued=true
  await process_frame
  var now=Time.get_ticks_usec();samples.append(float(now-stamp)/1000);stamp=now
  max_chunks=maxi(max_chunks,level.loaded.size())
  var people={}
  for chunk in level.loaded.values():
   if not chunk.build_complete or not chunk.published:complete=false
   for npc in chunk.npcs:
    if not is_instance_valid(npc) or npc.is_queued_for_deletion():continue
    if people.has(npc.case_id):duplicate=true
    people[npc.case_id]=true
 await frames(60)
 check(queued and level.stream_steps>0,"walking requests incremental chunk preparation instead of synchronous chunk creation")
 check(max_chunks<=9 and complete and level.staging.is_empty(),"only complete chunks are published; cancelled/pending construction drains within the 3x3 window")
 check(not duplicate,"incremental chunk publication keeps civilian identities unique")
 check(level.planner.revision==level.nav_revision,"navigation eventually publishes the latest complete topology")
 check(level.planner.max_queries<=preload("res://scripts/strategy/war_balance.gd").NAV_QUERY_CAP,"physical route requests respect the per-frame budget")
 # Stop submitting new strategic work before measuring whether existing work drains.
 # A simulation tick can otherwise add a new batch on the last sampled frame.
 rt.set_process(false)
 var route_cutoff=Time.get_ticks_msec()+2500
 while not rt.state.motion.waiting.is_empty() and Time.get_ticks_msec()<route_cutoff:
  rt.state.motion.pump(Time.get_ticks_usec()+950,true)
  await process_frame
 check(rt.state.motion.max_plans<=preload("res://scripts/strategy/war_balance.gd").ABSTRACT_ROUTE_CAP and rt.state.motion.waiting.is_empty(),"distant route planning is spread across frames and queued work drains")
 rt.clock=0;rt.presentation_phase=0
 var phases=[]
 for i in range(4):rt._process(.101);phases.append(rt.last_presentation_tasks[0])
 check(phases==[0,1,2,3],"soldier, structure, vehicle and civilian presentation updates run in separate phases")
 samples.sort()
 var origin=game.player.position
 game.player.position+=Vector2(800,0);level.stream_at(game.player.position)
 var staged_key=level.pending[0];var partial=preload("res://scripts/world/chunk.gd").new();partial.begin_setup(game,level.model.chunks[staged_key]);partial.build_step();level.staging[staged_key]=partial
 game.player.position=origin-Vector2(800,0);level.stream_at(game.player.position)
 check(not is_instance_valid(partial),"changing direction cancels out-of-window construction without publishing partial NPCs")
 var old_grid=level.planner.grid;level.nav_revision+=1
 level.planner.pump(level,Time.get_ticks_usec()+100)
 check(level.planner.revision==level.nav_revision or level.planner.grid==old_grid,"incomplete navigation work leaves the last completed grid usable")
 level.nav_revision+=1;level.planner.pump(level,Time.get_ticks_usec()+1000000)
 check(level.planner.revision==level.nav_revision,"a newer topology revision replaces stale queued navigation work")
 print("STREAM_BUDGET steps=",level.stream_steps," max_slice_ms=",float(level.max_stream_slice_us)/1000," median_frame_ms=",samples[samples.size()/2]," p95_ms=",samples[int(samples.size()*.95)]," peak_frame_ms=",samples[-1]," query_deferrals=",level.planner.deferred_queries," abstract_cap=",rt.state.motion.max_plans," step_ms=",level.max_stream_step_us/1000.0," stage=",level.slowest_stream_stage," publish_ms=",level.max_publish_us/1000.0," nav_ms=",level.max_nav_slice_us/1000.0)
 print("STREAM_BUDGET errors=",errors)
 game.queue_free();await frames(4);quit(errors)
