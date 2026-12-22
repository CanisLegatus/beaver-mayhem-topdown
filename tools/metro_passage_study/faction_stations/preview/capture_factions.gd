extends SceneTree
const Fixture:=preload("res://fixture.gd")
func v(p:Array)->Vector3:return Vector3(p[0],p[1],p[2])
func _initialize():call_deferred("run")
func run():
	var f:=Fixture.new();root.add_child(f)
	f.install(OS.get_environment("RUIN_MODELS"))
	if f.failed:quit(3);return
	var style:=OS.get_environment("FACTION")
	var camera:=Camera3D.new();camera.near=.04;f.add_child(camera);camera.current=true
	var lighting:=preload("res://station_lighting.gd").new();var views:Dictionary=lighting.read_views()
	if views.is_empty():quit(4);return
	lighting.install(f,style,views)
	var out:=OS.get_environment("CAPTURE_DIR");DirAccess.make_dir_recursive_absolute(out)
	var visibility:=preload("res://section_visibility.gd").new()
	var errors:=0
	var observations:Dictionary={}
	var shots:=OS.get_environment("SHOTS").split(",",false)
	for key:String in views.cameras:
		if shots.size()>0 and not shots.has(key):continue
		var extra:=(key.begins_with("wc") or key.begins_with("staff") or key=="cubicle" or key=="utility")
		for nm in f.doors:
			var door:Node=f.doors[nm];door.target_open=(extra and nm!="cubicle_b" and (nm!="wc" or key not in ["wc_closed","wc_ajar"]))
		for j in 59:await physics_frame
		if key=="wc_ajar":
			f.doors["wc"].target_open=true
			for j in 20:await physics_frame
			f.doors["wc"].set_physics_process(false)
		var spec:Array=views.cameras[key]
		camera.position=v(spec[0]);camera.look_at(v(spec[1]));camera.fov=rad_to_deg(2*atan(36.*float(root.size.y)/float(root.size.x)/(2.*float(spec[2]))))
		lighting.update(camera.global_position,true)
		var baseline:Image=null;var base_calls:=-1;var base_tris:=-1
		if OS.get_environment("NATIVE_CULL_AB")=="1":
			visibility.update(camera,f,false,true)
			for j in 4:await process_frame
			await RenderingServer.frame_post_draw
			baseline=root.get_texture().get_image()
			base_calls=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);base_tris=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		visibility.update(camera,f,true,true)
		for j in 4:await process_frame
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image();if not im or im.is_empty() or im.save_png(out.path_join(key+".png"))!=OK:errors+=1
		var pixels_equal:=baseline==null or (im!=null and baseline.get_data()==im.get_data())
		if not pixels_equal:
			errors+=1;push_error("Culling changed optical result at "+key);baseline.save_png(out.path_join(key+"-unculled.png"))
		observations[key]={"draw_calls_native":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"visible_primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"before_draw_calls":base_calls,"before_primitives":base_tris,"culled_visual_sections":visibility.hidden,"identical_pixels_to_reference":pixels_equal if baseline!=null else null,"wc_degrees":snappedf(float(f.doors["wc"].angle),.1)}
		if key=="wc_ajar":f.doors["wc"].set_physics_process(true)
	var fstats:=FileAccess.open(out.path_join("viewport-stats.json"),FileAccess.WRITE);if fstats:fstats.store_string(JSON.stringify(observations,"  "))
	print("NATIVE OPTICAL REVIEW ",style," ",out," errors=",errors)
	quit(1 if errors else 0)
