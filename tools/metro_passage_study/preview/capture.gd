extends SceneTree
# Isolated model inspection only; no runtime source or scenes are changed.
var root3:Node3D
var cam:Camera3D
var env:Environment
var capture_dir := ""
var fail := false
func _initialize():
	call_deferred("capture")
func add_light(at:Vector3,c:Color, energy:float, rad:float)->void:
	var l:=OmniLight3D.new()
	l.position=at
	l.light_color=c
	l.light_energy=energy
	l.omni_range=rad
	l.omni_attenuation=1.1
	l.shadow_enabled=false
	root3.add_child(l)
func picture(target:Vector3,aim:Vector3,key:String):
	cam.position=target
	cam.look_at(aim)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	if im==null or im.is_empty():
		push_error("Framebuffer missing "+key)
		fail=true
		return
	if im.save_png(capture_dir.path_join(key+".png"))!=OK:
		fail=true
func capture():
	capture_dir=OS.get_environment("CAPTURE_DIR")
	if capture_dir.is_empty():capture_dir=OS.get_user_data_dir().path_join("captures")
	DirAccess.make_dir_recursive_absolute(capture_dir)
	for style in ["beaver","redneck","spacex","outcast","neutral"]:
		var hues:Dictionary={"beaver":Color("#ffcc8f"),"redneck":Color("#ffddae"),"spacex":Color("#d0f9ff"),"outcast":Color("#f9bc96"),"neutral":Color("#e4ebce")}
		var c:Color=hues[style]
		for route in ["interchange","bridge","city"]:
			root3=Node3D.new();root.add_child(root3)
			var world:=WorldEnvironment.new();env=Environment.new()
			env.background_mode=Environment.BG_COLOR
			env.background_color=Color("#151d22")
			env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color=Color("#cfd6dd")
			env.ambient_light_energy=0.43
			env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
			world.environment=env
			root3.add_child(world)
			cam=Camera3D.new();cam.fov=65;cam.near=.04;root3.add_child(cam);cam.current=true
			var doc:=GLTFDocument.new();var st:=GLTFState.new()
			var folder:=OS.get_environment("MODEL_DIR")
			if folder.is_empty():folder="models"
			if doc.append_from_file("res://%s/%s_%s.glb"%[folder,style,route],st)!=OK:
				push_error("bad model %s %s"%[style,route]);quit(1);return
			root3.add_child(doc.generate_scene(st))
			if route=="interchange":
				for xx in [20.,23.,26.,29.,32.,35.,38.,40.]:
					add_light(Vector3(xx,2.09,10.75),c,1.05,4.8)
					add_light(Vector3(xx,1.85,9.12),c.lerp(Color.WHITE,.35),.53,4.)
				for xx in [20.,40.]:
					for zz in [12.1,14.7]:
						add_light(Vector3(xx+.57,2.05,zz),c,1.1,4.7)
				await picture(Vector3(22.27,1.49,10.12),Vector3(32.4,1.43,9.89),style+"_gallery")
				await picture(Vector3(39.6,1.64,14.6),Vector3(40.18,1.46,10.07),style+"_turn")
			elif route=="bridge":
				for start_z in [23.38,45.62]:
					for xx in [7.6,9.5,11.6,13.12]:
						add_light(Vector3(xx,clampf((xx-7.)*4.18/5.09,0.,4.18)+2.05,start_z+.59),c,1.1,4.7)
				for zz in [25.,28.,31.,34.,37.,40.,43.]:
					add_light(Vector3(13.71,6.31,zz),c,1.1,4.8)
				await picture(Vector3(6.65,1.32,23.36),Vector3(11.25,4.67,23.31),style+"_stair")
			else:
				add_light(Vector3(-.25,1.69,-8.6),c,1.55,3.8)
				add_light(Vector3(1.7,1.79,-9.6),c,.92,3.4)
				await picture(Vector3(.11,1.35,-7.03),Vector3(.32,1.41,-9.1),style+"_city")
			root3.queue_free()
			for i in 2:await process_frame
	print("REVIEW CAPTURES ",capture_dir)
	quit(1 if fail else 0)
