extends SceneTree
## Measurement harness only: actual providers, host worker entrypoints and surfaces.
## -- --graphics selects real rendered frame pacing (do not combine with --headless).
## -- --only=ID isolates a game; -- --hints enables expensive worker hints.
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Work=preload("res://scripts/intellectual/shared/work.gd")
const Worker=preload("res://scripts/cards/shared/async_jobs.gd")
const Values=preload("res://scripts/cards/shared/value_guard.gd")
const Worst={"rubik":"7x7","ghost_cube":"classic","square1":"classic","hypercube4":"3x3x3x3","fifteen":"5x5","klotski":"classic","peg_solitaire":"european","hanoi":"8","soma":"stair","shogi":"standard","dai_shogi":"hodges","xiangqi":"wxf","mastermind":"code6","lights_out":"7x7","sprouts":"normal","ricochet":"12x12","einstein":"hard","digital_electronics":"cpu_lab","turing_machine":"binary_increment","programmable_robot":"custom","domino":"all_fives"}
var graphics=false
var hints=false
var only=""
var group_filter=""
var frame_count=0
var repeats=12
var room:Node3D
var cam:Camera3D
var broker:Node
var hint_only=false
var stress=false
var tick_batch=1
func _initialize():run.call_deferred()
func ticks()->int:return Time.get_ticks_usec()
func delta_ms(t:int)->float:return (ticks()-t)/1000.
func _proc_field(field:String)->int:
	# Linux proc files report length zero, so Godot FileAccess may read no bytes.
	var out=[]
	if OS.execute("cat",["/proc/%d/status"%OS.get_process_id()],out,true)!=0 or out.is_empty():return -1
	for line in str(out[0]).split("
"):
		if line.begins_with(field):return int(line.trim_prefix(field).strip_edges().get_slice(" ",0))
	return -1
func rss()->int:return _proc_field("VmRSS:")
func peak_rss()->int:return _proc_field("VmHWM:")
func _pct(values:Array,f:float)->float:
	var x=values.duplicate();x.sort()
	return snappedf(float(x[clampi(ceili(x.size()*f)-1,0,x.size()-1)]),.001)
func stat(x:Array)->Dictionary:
	if x.is_empty():return {"n":0}
	var counts=[0,0,0]
	for v in x:
		if v>16.667:counts[0]+=1
		if v>33.333:counts[1]+=1
		if v>50.:counts[2]+=1
	return {"n":x.size(),"p50":_pct(x,.5),"p95":_pct(x,.95),"p99":_pct(x,.99),"max":_pct(x,1.),"over16":counts[0],"over33":counts[1],"over50":counts[2]}
func options(g:String)->Dictionary:
	match g:
		"domino":return {"players":4}
		"sprouts":return {"spots":6}
		"programmable_robot":
			var cells=[]
			for z in 16:
				for x in 16:cells.append("wall" if x==0 or z==0 or x==15 or z==15 else "floor")
			var result={"terrain":{"w":16,"h":16,"cells":cells,"objects":[],"exit":[14,14]},"ticks":15000,"instructions":15000,"program":"loop: READ R0 DIST\nADD R0 1\nWAIT 1\nJMP loop"}
			if stress:result.digital_board=load("res://scripts/intellectual/electronics/digital.gd").cpu()
			return result
		"shogi","dai_shogi","xiangqi":return {"difficulty":4}
	return {}
func stress_state(p:Script,s:Dictionary)->Dictionary:
	# Bounded synthetic fixtures constructed by the real engine helpers.
	# Dense network is valid max-node/max-wire workload, not ordinary gameplay.
	if s.game=="digital_electronics":
		var d=load("res://scripts/intellectual/electronics/digital.gd")
		s=d.fresh();s.seed=9027;s.frequency=40
		var inputs=[]
		for i in 8:inputs.append(d.add(s,"INPUT8",[float(i)/8.,.01],{"value":i*31}))
		for j in 184:
			var id=d.add(s,"OUTPUT8",[float(j%16)/16.,float(j/16+1)/13.])
			for bit in 8:
				d.connect_pin(s,inputs[j%8]+".q%d"%bit,id+".a%d"%bit)
				if j<8:d.connect_pin(s,inputs[(j+1)%8]+".q%d"%bit,id+".a%d"%bit)
		s.variant="sandbox"
	elif s.game=="turing_machine":
		for i in 16384:s.tape[str(i)]="1"
		s.frequency=40
	if s.game in ["digital_electronics","turing_machine","programmable_robot"]:
		var r=Work.apply(p,s,{"id":"run","type":"run"},0)
		if r.get("ok",false):return r.state
	return s
func choose(p:Script,s:Dictionary)->Dictionary:
	match s.game:
		"digital_electronics":return {"type":"step","count":64}
		"turing_machine":return {"type":"step","count":64}
		"programmable_robot":return {"id":"step","type":"step"}
		"einstein":return {"type":"assign","category":0,"house":0,"value":0}
		"sprouts":
			if s.spots.size()>=2:return {"type":"curve","a":0,"b":1,"points":[s.spots[0],s.spots[1]]}
	var a:Array=p.legal_actions(s,int(s.get("turn",0)))
	for v in a:
		var result=p.apply_action(s,v)
		if result.get("ok",false):return v
	return {}
func run():
	for a in OS.get_cmdline_user_args():
		if a=="--graphics":graphics=true
		elif a=="--hint-only":hint_only=true;hints=true
		elif a=="--stress":stress=true
		elif a.begins_with("--tick-batch="):tick_batch=clampi(int(a.trim_prefix("--tick-batch=")),1,64)
		elif a=="--hints":hints=true
		elif a.begins_with("--only="):only=a.trim_prefix("--only=")
		elif a.begins_with("--group="):group_filter=a.trim_prefix("--group=")
		elif a.begins_with("--frames="):frame_count=maxi(10,int(a.trim_prefix("--frames=")))
		elif a.begins_with("--n="):repeats=clampi(int(a.trim_prefix("--n=")),2,120)
	root.size=Vector2i(1050,760)
	room=Node3D.new();root.add_child(room)
	broker=Worker.new();root.add_child(broker)
	cam=Camera3D.new();room.add_child(cam);cam.position=Vector3(0,1.15,.84);cam.look_at(Vector3.ZERO);cam.current=true;cam.fov=52
	var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#282a25");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=.55;room.add_child(env)
	var light=DirectionalLight3D.new();room.add_child(light);light.rotation_degrees=Vector3(-65,-25,0);light.light_energy=.8;light.shadow_enabled=true
	if graphics:Engine.max_fps=60
	print("PROFILE META ",JSON.stringify({"graphics":graphics,"hints":hints,"stress":stress,"n":repeats,"engine":Engine.get_version_info().string,"cpu":OS.get_processor_name(),"threads":OS.get_processor_count(),"rss_kb":rss()}))
	for meta in Registry.rows():
		if not only.is_empty() and meta.id!=only:continue
		if not group_filter.is_empty() and meta.group!=group_filter:continue
		await measure(meta)
	print("PROFILE END ",JSON.stringify({"rss_kb":rss(),"hwm_kb":peak_rss()}))
	quit()
func measure(meta:Dictionary):
	var id=meta.id;var variant=Worst[id];var o=options(id);var start_rss=rss()
	print("PROFILE BEGIN "+id)
	var t=ticks();var p=Registry.provider_for(id);var provider_load=delta_ms(t)
	if p==null:print("PROFILE ERROR provider "+id);return
	var creates=[];var resumes=[];var applies=[];var hint_times=[];var ai_times=[];var refresh=[];var unchanged=[];var frames=[];var update_frames=[];var changed={};var dispatch=[];var worker_elapsed=[];var process_cpu=[];var physics_cpu=[]
	t=ticks();var first=Work.create(p,id,variant,9027,o);var cold_create=delta_ms(t)
	if not first.get("ok",false):
		print("PROFILE ERROR create ",id," ",first);return
	var s:Dictionary=first.state;var v:Dictionary=first.view
	if stress:
		s=stress_state(p,s);var resume=Work.resume(p,s,0)
		if not resume.get("ok",false):print("PROFILE ERROR stress invalid ",id);return
		v=resume.view
	var action={"type":"tick","count":tick_batch} if stress and id in ["digital_electronics","turing_machine","programmable_robot"] else choose(p,s)
	# Repeat identical fixed operation and record real worker entrypoint cost.
	for i in repeats:
		t=ticks();var r=Work.create(p,id,variant,9027+i,o);creates.append(delta_ms(t))
		if not r.ok:printerr("create failure "+id)
		t=ticks();r=Work.resume(p,s,0);resumes.append(delta_ms(t))
		if not action.is_empty():
			t=ticks();r=Work.apply(p,s,action,0);applies.append(delta_ms(t))
			if r.ok:changed=r
	# Broker launch measures synchronous copy/enqueue on main; await includes
	# worker latency plus frame-based completion poll.
	if not hint_only and not action.is_empty():
		for i in mini(4,repeats):
			t=ticks();var ticket=broker.launch(Work,"apply",[p,s,action,0],"profile.apply");dispatch.append(delta_ms(t))
			if ticket>=0:
				await broker.completed
				worker_elapsed.append(delta_ms(t))
	var hint_nonempty=false;var hint_dispatch=[];var ai_dispatch=[]
	if hints and p.has_method("suggest"):
		t=ticks();var ticket=broker.launch(Work,"hint",[p,s,0],"profile.hint");hint_dispatch.append(delta_ms(t))
		if ticket>=0:
			var response=await broker.completed
			hint_times.append(delta_ms(t));var answer=response[2];hint_nonempty=answer is Dictionary and not answer.is_empty()
	if hints and p.has_method("ai_action") and id in ["shogi","dai_shogi","xiangqi","mastermind","sprouts","domino"]:
		t=ticks();var ticket=broker.launch(Work,"decide_for",[p,s,int(s.get("turn",0)),9027],"profile.ai");ai_dispatch.append(delta_ms(t))
		if ticket>=0:
			await broker.completed
			ai_times.append(delta_ms(t))
	if hint_only:
		print("PROFILE HINT ",JSON.stringify({"game":id,"variant":variant,"hint":stat(hint_times),"hint_dispatch":stat(hint_dispatch),"hint_nonempty":hint_nonempty,"ai":stat(ai_times),"ai_dispatch":stat(ai_dispatch),"rss_kb":rss(),"hwm_kb":peak_rss()}))
		return
	var before_mount=rss();t=ticks();var script=Registry.surface_for(id);var surface_load=delta_ms(t)
	if script==null:print("PROFILE ERROR missing surface "+id);return
	t=ticks();var surface=script.new();room.add_child(surface)
	surface.setup(id,variant,Vector2(meta.extent[0],meta.extent[1]),cam)
	var setup_ms=delta_ms(t);t=ticks();surface.show_view(v,false);var initial_surface=delta_ms(t)
	var nodes=surface.find_children("*","Node",true,false).size()
	if graphics:
		await RenderingServer.frame_post_draw
		var graph_cold_ms=delta_ms(t)
		for _warm in 12:await process_frame
	else:await process_frame
	var after_mount=rss()
	# Unchanged refresh models timer/tick callbacks which still cause redraw.
	for i in repeats:
		t=ticks();surface.show_view(v,false);unchanged.append(delta_ms(t))
		if graphics:await RenderingServer.frame_post_draw
		else:await process_frame
	# Changed view models authoritative applied state and animator.
	if not changed.is_empty():
		for i in repeats:
			var start=ticks();t=ticks()
			surface.show_view(changed.view if i%2==0 else v,true);refresh.append(delta_ms(t))
			if graphics:await RenderingServer.frame_post_draw
			else:await process_frame
			update_frames.append(delta_ms(start))
	var previous=ticks()
	for i in (frame_count if frame_count>0 else (120 if graphics else 80)):
		await process_frame
		frames.append(delta_ms(previous));process_cpu.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.);physics_cpu.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.);previous=ticks()
	var before_free=rss();var surface_nodes=surface.find_children("*","Node",true,false).size()
	room.remove_child(surface);surface.queue_free()
	for i in 4:await process_frame
	print("PROFILE ROW ",JSON.stringify({"game":id,"variant":str(s.get("variant",variant)),"stress":stress,"tick_batch":tick_batch,"state_bytes":var_to_bytes(s).size(),"view_bytes":var_to_bytes(v).size(),"provider_load":provider_load,"cold_create":cold_create,"create":stat(creates),"resume":stat(resumes),"apply":stat(applies),"action":action.get("type",""),"hint":stat(hint_times),"hint_nonempty":hint_nonempty,"ai":stat(ai_times),"surface_load":surface_load,"setup":setup_ms,"initial_surface":initial_surface,"refresh":stat(refresh),"unchanged_refresh":stat(unchanged),"refresh_frame":stat(update_frames),"idle_frame":stat(frames),"engine_process":stat(process_cpu),"engine_physics":stat(physics_cpu),"dispatch":stat(dispatch),"worker_elapsed":stat(worker_elapsed),"rss_start_kb":start_rss,"rss_before_mount_kb":before_mount,"rss_after_mount_kb":after_mount,"rss_before_free_kb":before_free,"rss_after_free_kb":rss(),"peak_rss_kb":peak_rss(),"surface_nodes_initial":nodes,"surface_nodes_end":surface_nodes}))

