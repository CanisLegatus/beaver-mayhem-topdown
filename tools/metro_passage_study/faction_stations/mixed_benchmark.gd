extends "res://tests/district_pilot_walk.gd"
## Disposable real-game review project ONLY. The production scripts and its normal entry are never modified.
## Run existing game and the actual street action, buy the fare and walk the shaft. Ongoing scene uses the real trains,
## clock, passengers, boarding, crowd batches, two running lines and original controller. Never synthesize riders.
const Fixture=preload("res://bm_station_review/fixture.gd")
const Lighting=preload("res://bm_station_review/station_lighting.gd")
const Sections=preload("res://bm_station_review/section_visibility.gd")
const Props=preload("res://bm_station_review/platform_props.gd")
var f:=Fixture.new();var lamps:=Lighting.new();var vis:=Sections.new()
var original:=[];var original_env:Environment;var candidate_env:Environment;var envnode:WorldEnvironment
var flow;var oldcam:Camera3D;var peak:=0;var hits:Dictionary={};var touched:=0;var cover:=0;var old_vertices:=0;var opt_vertices:=0
var present_now:=0
var style:="";var modes:Dictionary={};var counts:Dictionary={};var real_graphics:=false
func is_actor(n:Node)->bool:
	var p:Node=n
	while p and p!=station.root_3d:
		if p==station.train or p==station.gallery.other or p.name.begins_with("Passenger_") or p.name.begins_with("Passengers_") or p.name=="NamedDunya":return true
		p=p.get_parent()
	return false
func replace_optically(active:bool)->void:
	for item in original:
		item[0].visible=(false if active else item[1])
	f.visible=active
	envnode.environment=candidate_env if active else original_env
func install_fixture()->void:
	var search:Array[Node]=[station.root_3d]
	while not search.is_empty():
		var n:Node=search.pop_back()
		for q in n.get_children():search.append(q)
		if n is WorldEnvironment:envnode=n
		if not is_actor(n) and (n is GeometryInstance3D or n is Light3D):
			original.append([n,n.visible])
	original_env=envnode.environment
	station.root_3d.add_child(f);f.install(OS.get_environment("RUIN_MODELS"));lamps.install(f,style,Lighting.read_views())
	for n in f.get_children():
		if n is WorldEnvironment:candidate_env=n.environment;n.free()
	replace_optically(true);lamps.update(station.camera.global_position,true);vis.update(station.camera,f,true,true)
func actor_overlap()->void:
	var rects:Array=Props.BOUNDS.get(style,[])
	for r in flow.residents:
		if r.aboard:continue
		var point:Vector2=r.p
		for i in rects.size():
			var d:Array=rects[i]
			if point.x>=d[0] and point.x<=d[1] and point.y>=d[2] and point.y<=d[3]:
				var key=str(i)+":"+str(r.state)
				if not hits.has(key):hits[key]={"samples":0,"point":[point.x,point.y]}
				hits[key].samples+=1
func tick()->int:
	station.clock_epoch=690.-station.phase
	var a:=Time.get_ticks_usec();station._advance(1./30.);var us:=Time.get_ticks_usec()-a
	var n:=0
	for r in flow.residents:
		if not r.aboard:n+=1
	present_now=n;peak=maxi(peak,n);return us
func numbers(vals:Array)->Dictionary:
	vals.sort()
	if vals.is_empty():return {}
	return {"n":vals.size(),"p50":vals[vals.size()/2],"p95":vals[floori(.95*(vals.size()-1))],"p99":vals[floori(.99*(vals.size()-1))],"max":vals[-1]}
func measure_gpu(label:String,do_art:bool,do_cull:bool,output:String)->void:
	replace_optically(do_art);vis.update(station.camera,f,do_cull,true);lamps.update(station.camera.global_position,true)
	var sub:Viewport=station.camera.get_viewport()
	# Same instant of passenger simulation in all 4 passes. The distant 2D world is paused inside the station.
	for i in 12:await process_frame
	var frametime:Array=[];var draws:Array=[];var indices:Array=[]
	for i in int(OS.get_environment("GPU_SAMPLES")) if OS.has_environment("GPU_SAMPLES") else 90:
		var ts:=Time.get_ticks_usec();await process_frame;await RenderingServer.frame_post_draw
		frametime.append(Time.get_ticks_usec()-ts)
		draws.append(sub.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		indices.append(sub.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	var image:=sub.get_texture().get_image();if image and not image.is_empty():image.save_png(output.path_join(label+".png"))
	modes[label]={"draw":numbers(draws),"primitives":numbers(indices),"frame_us":numbers(frametime),"viewport":str(sub.size),"actual_train_open":station.train_open,"resident_population":flow.residents.size(),"peak_platform":peak,"culled_art":vis.hidden}
func _run()->void:
	real_graphics=DisplayServer.get_name()!="headless";style=OS.get_environment("FACTION");var output:=OS.get_environment("MIXED_OUT");DirAccess.make_dir_recursive_absolute(output)
	seed(220712);Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
	g=Game.new();game=g;root.add_child(g);await process_frame
	var until:=Time.get_ticks_msec()+150000
	while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
	if g.level==null or g.mode=="loading":push_error("Real baked city failed to load");quit(2);return
	var stop:Dictionary=g.transit_network.stop("metro:zone-4-3");if stop.is_empty():quit(3);return
	g.resume();g.money=400;g.sound.muted=true;g.strategy.state.time=690.;var street:Vector2=stop.get("street_entrance",stop.position)
	g.player.position=street;g.level.stream_at(street,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
	await _frames();await _tap(g.view.hud.transit_button,"ordinary street entrance");await _frames();station=g.separated
	if not station:quit(4);return
	station.set_process(false);camera_id=station.camera.get_instance_id();flow=station.gallery.riders.get("flow")
	if not flow:push_error("Requires the actual current passenger candidate, no fake population fallback");quit(5);return
	install_fixture()
	if f.failed or not _walk(Vector2(0.,.1)) or not _walk(Vector2(-3.55,-1.23)):quit(6);return
	await _tap(station.action,"ordinary fare")
	if not station.ticket or not _walk(Vector2(0.,.1)) or not _walk(Vector2(0.,4.7)) or not _walk(Vector2(0.,20.1)):quit(7);return
	station.yaw=PI-.48;station.pitch=-.065
	var us:Array=[];var runtime:Array=[];var busy:int=0;var board0:int=station.gallery.riders.boarded+station.gallery.riders.alighted
	var present:=-1;var snapshot_total:=0;var snapshot_slide:=0.;var snapshot_open:=false;var snapshot_tick:=-1
	for i in 3600:
		us.append(tick());var t:=Time.get_ticks_usec();lamps.update(station.camera.global_position);vis.update(station.camera,f);runtime.append(Time.get_ticks_usec()-t)
		if i%10==0:actor_overlap()
		if present_now>=120 and station.train_open and station.door_slide>.85:
			busy+=1
			if present<0:
				present=present_now;snapshot_total=flow.residents.size();snapshot_slide=station.door_slide;snapshot_open=station.train_open;snapshot_tick=i
				if real_graphics:
					await measure_gpu("A-stock",false,false,output);await measure_gpu("B-room-unculled",true,false,output);await measure_gpu("C-room-culled",true,true,output);await measure_gpu("A2-stock",false,false,output)
					replace_optically(true);vis.update(station.camera,f,true,true)
		if i%180==0:await process_frame
	var board1:int=station.gallery.riders.boarded+station.gallery.riders.alighted
	var reserve:Array=[]
	var candidates:Array=[]
	for pnt in station.gallery.riders.waiting_slots():candidates.append(pnt)
	for i in station.gallery.riders.AMBIENT_PER_SIDE:candidates.append(station.gallery.riders.legacy_slot(i))
	var tested:=0;var min_gap:=99999.
	for side in 2:
		for q:Vector2 in candidates:
			var pnt:Vector2=station.gallery.riders.Track.surface(q,side)
			for idx in Props.BOUNDS.get(style,[]).size():
				var rect:Array=Props.BOUNDS[style][idx];var gap:float=pnt.distance_to(Vector2(clampf(pnt.x,rect[0],rect[1]),clampf(pnt.y,rect[2],rect[3])))
				min_gap=minf(gap,min_gap);tested+=1
				if gap<.26:reserve.append({"side":side,"x":pnt.x,"z":pnt.y,"gap":gap,"prop":idx})
	var stats={"reserved_points":candidates.size()*2,"static_pairs_checked":tested,"min_center_to_prop_m":min_gap,"reserved_radius_m":.26,"violations":reserve,"operator":station.operator_id,"preview_skin":style,"normal_street_and_paid_route":station.ticket,"native_viewport":real_graphics,"platform_peak":peak,"on_platform_at_checkpoint":present,"total_at_checkpoint":snapshot_total,"snapshot_tick":snapshot_tick,"busy_frames":busy,"train_open":snapshot_open,"door_slide":snapshot_slide,"real_board_or_alight_delta":board1-board0,"old_architecture_drawables_optically_switched":original.size(),"simulate_us":numbers(us),"lighting_and_portals_us":numbers(runtime),"prop_center_overlaps":hits,"renders":modes,"no_main_changes":true}
	var file:=FileAccess.open(output.path_join("mixed.json"),FileAccess.WRITE);file.store_string(JSON.stringify(stats,"  "));print("MIXED_STATION ",JSON.stringify(stats))
	var ok:bool=peak>=120 and present>=120 and hits.is_empty() and reserve.is_empty() and snapshot_open and board1>board0 and camera_id==station.camera.get_instance_id() and not f.failed
	g.queue_free();await process_frame;quit(0 if ok else 8)
