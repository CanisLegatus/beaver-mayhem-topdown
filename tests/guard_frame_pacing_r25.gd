extends "res://tests/guard_free_look.gd"
## Opt-in only. Actual successive process_frame timestamps; never use --fixed-fps.
const Fix=preload("res://tests/guard_context_fixture.gd")
var w
var frames:=1200
var native:=false
var node_counts:=[0,0]
var timer_count:=0
var timer_nodes:=0
func node_added_count(_n:Node)->void:node_counts[0]+=1
func node_removed_count(_n:Node)->void:node_counts[1]+=1
func timer_tick()->void:timer_count+=1
func hook_activity()->void:
 # Optional audit only; source snapshots are outside the measured phase.
 node_added.connect(node_added_count);node_removed.connect(node_removed_count)
 for timer:Timer in table.find_children("*","Timer",true,false):
  timer.timeout.connect(timer_tick);timer_nodes+=1
func sched_ns()->int:
 var f:=FileAccess.open("/proc/thread-self/schedstat",FileAccess.READ)
 if not f:return -1
 var raw:=f.get_line().get_slice(" ",0)
 return int(raw) if raw.is_valid_int() else -1
func dist(a:Array)->Dictionary:
 if a.is_empty():return {}
 var s:=a.duplicate();s.sort();var n:=s.size()
 return {"n":n,"p50":s[ceili(.5*n)-1],"p95":s[ceili(.95*n)-1],"p99":s[ceili(.99*n)-1],"p99.9":s[ceili(.999*n)-1] if n>=1000 else null,"max":s[-1]}
func rss()->int:
 var f:=FileAccess.open("/proc/self/status",FileAccess.READ)
 if f:
  while not f.eof_reached():
   var line:=f.get_line()
   if line.begins_with("VmRSS:"):return int(line.trim_prefix("VmRSS:").strip_edges().get_slice(" ",0))
 return -1
func bench_pick()->void:
 var a:=[];var selected:Dictionary={}
 for i in 200:
  var stamp:=Time.get_ticks_usec()
  for j in 100:
   var key:String=head._pick_prop()
   selected[key]=int(selected.get(key,0))+1
  a.append((Time.get_ticks_usec()-stamp)/100.)
 print("R25_PICK ",JSON.stringify({"us_per_pick_batches_100":dist(a),"targets":selected}))
func sample(label:String,at:Vector3,stick:Vector2)->void:
 w._reset_motion(at);w._set_outdoor(label=="service_weather");w.active=true;w.suspended=false;head.looking=true;head.yaw=0.;w.axis=stick
 var wall:=[];var engine_physics:=[];var engine_process:=[];var gpu:=[];var render_cpu:=[];var over:=[0,0,0];var hits:=0;var tick:=Engine.get_physics_frames();var rid:RID=table.viewport.get_viewport_rid()
 await process_frame
 node_counts=[0,0];timer_count=0;var static_start:=Performance.get_monitor(Performance.MEMORY_STATIC)
 if "--no-slices" not in OS.get_cmdline_user_args():table.guard_profile_reset()
 var start:=Time.get_ticks_usec();var phase_start:=start;var thread_start:=sched_ns()
 for i in frames:
  await process_frame
  var now:=Time.get_ticks_usec();var usec:=now-start;start=now;wall.append(usec)
  if label=="aisle_walk":w.axis=Vector2(0,1 if (int((now-phase_start)/250000)%2)==0 else -1)
  for j in 3:
   if usec>[16670,33330,50000][j]:over[j]+=1
  if Engine.get_physics_frames()!=tick:
   tick=Engine.get_physics_frames()
   if w.body.get_slide_collision_count()>0:hits+=1
  if i%60==0:
   engine_physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1e6)
   engine_process.append(Performance.get_monitor(Performance.TIME_PROCESS)*1e6)
  if native:
   var cpu:=RenderingServer.viewport_get_measured_render_time_cpu(rid)
   var gput:=RenderingServer.viewport_get_measured_render_time_gpu(rid)
   if cpu>0:render_cpu.append(cpu)
   if gput>0:gpu.append(gput)
 table.guard_profile_enabled=false
 var thread_end:=sched_ns()
 var cpu_parts:Dictionary={}
 for k in table.guard_profile_parts:cpu_parts[k]=dist(table.guard_profile_parts[k])
 var mem:=Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
 print("R25_FRAMES ",JSON.stringify({"phase":label,"node_add_remove":node_counts if node_added.is_connected(node_added_count) else null,"registered_timer_nodes":timer_nodes if node_added.is_connected(node_added_count) else null,"timer_node_timeouts":timer_count if node_added.is_connected(node_added_count) else null,"godot_static_delta_bytes":Performance.get_monitor(Performance.MEMORY_STATIC)-static_start,"wall_us":dist(wall),"calling_thread_scheduled_ms":(thread_end-thread_start)/1e6 if thread_start>=0 and thread_end>=thread_start else null,"elapsed_ms":(start-phase_start)/1000.,"frames_gt_16_67_33_33_50_ms":over,"script_slices_wall_us":cpu_parts,"engine_periodic_process_us":dist(engine_process),"engine_periodic_physics_us":dist(engine_physics),"render_cpu_ms":dist(render_cpu),"render_gpu_ms":dist(gpu),"rss_kib":rss(),"godot_static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"reported_vram_bytes":mem if native and mem>0 else null,"contact_ticks_observed":hits,"end_pos":str(w.body.position)}))
 if label=="desk_contact":check(hits>0,"actual desk collision")
# Real elapsed full-shift run. No sleeps, time warp, engine cap or quality
# settings; no per-frame script-slice arrays on memory-constrained hardware.
func full_shift()->void:
 var walls:=PackedInt32Array();var over:=[0,0,0];var prev:=Time.get_ticks_usec()
 var started:=prev;var thread_start:=sched_ns();var peak_rss:=rss();var peak_godot:=0.;var peak_video:=0.
 while not table.night.finished and prev-started<1050000000:
  await process_frame
  var now:=Time.get_ticks_usec();var d:=now-prev;prev=now;walls.append(d)
  if d>16670:over[0]+=1
  if d>33330:over[1]+=1
  if d>50000:over[2]+=1
  if walls.size()%300==0:
   peak_rss=maxi(peak_rss,rss());peak_godot=maxf(peak_godot,Performance.get_monitor(Performance.MEMORY_STATIC))
   if native:peak_video=maxf(peak_video,Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
 var thread_end:=sched_ns()
 print("R25_FULL_SHIFT ",JSON.stringify({"wall_us":dist(Array(walls)),"frames_gt_16_67_33_33_50_ms":over,"elapsed_sec":(prev-started)/1e6,"finished":table.night.finished,"backend":DisplayServer.get_name(),"main_thread_scheduled_ms":(thread_end-thread_start)/1e6 if thread_start>=0 and thread_end>=thread_start else null,"peak_rss_observed_kib":peak_rss,"peak_godot_static_observed_bytes":peak_godot,"peak_video_observed_bytes":peak_video if peak_video>0 else null}))
 check(table.night.finished,"whole real-time shift captured")
func _test()->void:
 seed(2525);Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 for arg in OS.get_cmdline_user_args():
  if arg=="--uncapped-probe":Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
  if arg.begins_with("--frames="):frames=maxi(8,int(arg.get_slice("=",1)))
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 var stamp:=Time.get_ticks_usec()
 var lab_button:Button=g.view.panel.get_node("GuardShiftLab")
 var middle:=lab_button.get_global_rect().get_center()
 await touch(middle,true)
 var scenario_events:bool="--events" in OS.get_cmdline_user_args() or "--events-only" in OS.get_cmdline_user_args()
 seed(8743 if scenario_events else 2525) # Just before the real button release: reproduce lab.begin's two random draws.
 await touch(middle,false);await process_frame
 table=g.view.guard_lab.screen.content
 while table.has_meta("guard_warming") and Time.get_ticks_usec()-stamp<120000000:await process_frame
 var check_begin:=Time.get_ticks_usec()
 check(not table.has_meta("guard_warming"),"public entry warmup finished")
 check(Fix.checked_in(table),"shipping check-in")
 print("R25_FIRST ",JSON.stringify({"feature":"checkin_fixture_including_alignment_us","us":Time.get_ticks_usec()-check_begin}))
 head=table.head_look;w=head.walk
 native=DisplayServer.get_name()!="headless"
 if "--activity" in OS.get_cmdline_user_args():hook_activity()
 if native:RenderingServer.viewport_set_measure_render_time(table.viewport.get_viewport_rid(),true)
 print("R25_ENTRY ",JSON.stringify({"us":Time.get_ticks_usec()-stamp,"backend":DisplayServer.get_name(),"viewport":str(table.viewport.size),"msaa":int(table.viewport.msaa_3d),"max_fps":Engine.max_fps,"low_processor":OS.low_processor_usage_mode,"physics_separate_thread_setting":ProjectSettings.get_setting("physics/3d/run_on_separate_thread",false),"physics_tps":Engine.physics_ticks_per_second,"vsync":DisplayServer.window_get_vsync_mode(),"renderer":RenderingServer.get_current_rendering_method(),"engine":Engine.get_version_info().string}))
 if "--full-shift" in OS.get_cmdline_user_args():
  await full_shift();g.queue_free();await process_frame;await process_frame;quit(int(failure>0));return
 w._reset_motion(Vector3(-.72,.026,-3.05));w.active=true;w.suspended=false;head.looking=true;head.yaw=0.;w._set_outdoor(false);await process_frame
 if "--no-slices" not in OS.get_cmdline_user_args():bench_pick()
 if "--pick-only" not in OS.get_cmdline_user_args():
  if "--events-only" not in OS.get_cmdline_user_args():
   await sample("idle",Vector3(-1.05,.026,-2.74),Vector2.ZERO)
   await sample("aisle_walk",Vector3(-1.05,.026,-2.74),Vector2(0,1))
   await sample("desk_contact",Vector3(-.72,.026,-3.05),Vector2(0,-1))
  if scenario_events:
   if table.night.seed!=582940487 or table.weather.plan.kind!="storm" or table.raccoons.actors.size()!=25:
    printerr("FAIL incorrect event seed ",table.night.seed," weather=",table.weather.plan.kind," actors=",table.raccoons.actors.size());quit(2);return
   var first:=Time.get_ticks_usec();var ok:bool=table.toggle_guard_breaker("breaker_0")
   print("R25_FIRST ",JSON.stringify({"feature":"breaker:first_sync_dispatch","us":Time.get_ticks_usec()-first,"ok":ok}))
   first=Time.get_ticks_usec()
   table.night.seconds=float(table.weather.plan.start)+22.;table.weather.observe(table.night.seconds)
   print("R25_FIRST ",JSON.stringify({"feature":"rain:first_sync_dispatch","us":Time.get_ticks_usec()-first,"weather_plan":table.weather.plan}))
   check(is_instance_valid(table.weather.drops) and table.weather.drops.visible and table.weather.rain>.01,"rain actually active")
   var c=table.raccoons
   c.state.phase="service";c.state.last=table.night.seconds;c.state.service_due=table.night.seconds-14.;c.state.service_at=c.state.service_due;c.state.service_end=table.night.seconds+52.;c.state.service_started=true;c.state.service_failure_selected=false
   for a:Dictionary in c.state.actors:
    a.phase="yard";a.pos=Vector3(float(a.side)*2.,.04,-6.5);a.next=0.;a.panic_at=table.night.seconds
   check(c.state.actors.size()==25 and is_instance_valid(c.team),"25 actors and service team mounted")
   print("R25_SERVICE_FIXTURE actors=",c.state.actors.size())
   await sample("service_weather",Vector3(2.42,.04,-8.2),Vector2.ZERO)
   check(c.team.stage_elapsed>0. and c.team.current_shots>0,"service timeline really active: movements and shots")
   print("R25_SERVICE_ACTIVE ",JSON.stringify({"crew_seconds":c.team.stage_elapsed,"actual_shots":c.team.current_shots,"rain":table.weather.rain}))
 g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
