extends SceneTree
# Isolated model inspection (not live game), same finished solids + camera points as studio.
func v(p:Array)->Vector3:return Vector3(p[0],p[1],p[2])
var emergency:OmniLight3D
var phase:=0.0
func _process(delta:float)->bool:
	phase=fmod(phase+delta,19.5)
	if is_instance_valid(emergency):
		# One failing amber ballast, slow dip not a strobe; no extra lights or per-passenger work.
		var strength:=1.0-.52*smoothstep(5.1,5.75,phase)*(1.-smoothstep(6.30,7.15,phase))
		emergency.light_energy=1.232*strength
	return false
func _initialize():call_deferred("run")
func run():
	var studio:=Node3D.new();root.add_child(studio)
	var world:=WorldEnvironment.new();var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#141916")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#afbcac");env.ambient_light_energy=.42
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	world.environment=env;studio.add_child(world)
	var camera:=Camera3D.new();camera.near=.04;studio.add_child(camera);camera.current=true
	var folder:=OS.get_environment("RUIN_MODELS")
	var f:=FileAccess.open(OS.get_environment("RUIN_VIEWS"),FileAccess.READ)
	if not f:push_error("Missing RUIN_VIEWS");quit(2);return
	var views:Dictionary=JSON.parse_string(f.get_as_text())
	var dir:=OS.get_environment("CAPTURE_DIR");DirAccess.make_dir_recursive_absolute(dir)
	var total:=0
	for key in ["bridge","interchange","city","concourse","shaft","platform","passagedress"]:
		var doc:=GLTFDocument.new();var state:=GLTFState.new()
		if doc.append_from_file(folder.path_join(key+".glb"),state)!=OK:push_error(key);quit(2);return
		var art:=doc.generate_scene(state)
		if not art:quit(3);return
		studio.add_child(art)
		if key in ["bridge","interchange"]:art.position.y=-6.4
		var meshes:=art.find_children("*","MeshInstance3D",true,false)
		if art is MeshInstance3D:meshes.append(art)
		if meshes.size()!=1:push_error("Unexpected meshes");quit(4);return
		for mesh_node in meshes:
			var m:Mesh=mesh_node.mesh;var tris:=0
			for i in m.get_surface_count():
				tris+=m.surface_get_array_index_len(i)/3
				if not m.surface_get_material(i):push_error("Missing mat");quit(5);return
			print(key," ",tris," triangles, ",m.get_surface_count()," surfaces")
			total+=tris
	print("NATIVE GLB 7/7  tris=",total)
	if OS.get_environment("IMPORT_ONLY")=="1":quit(0);return
	var lights:Array=[]
	for lamp in views.lights:
		var l:=OmniLight3D.new();l.position=v(lamp[0]);l.light_color=Color("#"+lamp[2]);l.light_energy=float(lamp[1])*.011;l.omni_attenuation=1.35;l.omni_range=float(lamp[3]);l.shadow_enabled=false
		studio.add_child(l);lights.append(l)
		if str(lamp[2])=="c0834a":emergency=l
	for key:String in views.cameras:
		var spec:Array=views.cameras[key]
		camera.position=v(spec[0]);camera.look_at(v(spec[1]));camera.fov=rad_to_deg(2*atan( 36.*float(root.size.y)/float(root.size.x)/(2.*float(spec[2])) ))
		# Only photographic review lights nearest the player's current shot desire live lighting; other fixtures are baked emissive.
		var show:=lights.duplicate();show.sort_custom(func(a,b):return a.position.distance_squared_to(camera.position)<b.position.distance_squared_to(camera.position))
		for i in show.size():show[i].visible=i<6
		for fr in 6:await process_frame
		await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		if not frame or frame.is_empty() or frame.save_png(dir.path_join(key+".png"))!=OK:push_error("No framebuffer");quit(6);return
	print("NATIVE PNG 11/11 ",dir)
	quit()
