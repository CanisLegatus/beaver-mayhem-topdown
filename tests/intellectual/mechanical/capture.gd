extends SceneTree
# Real Godot graphical fixture; no mocked screenshot.
const P=preload("res://scripts/intellectual/mechanical/provider.gd")
const Surface=preload("res://scripts/intellectual/mechanical/surface.gd")
func _initialize():run.call_deferred()
func run():
	root.size=Vector2i(1280,900)
	var room=Node3D.new();root.add_child(room)
	var cam=Camera3D.new();room.add_child(cam);cam.position=Vector3(0,.76,.58);cam.look_at(Vector3(0,.015,0));cam.current=true;cam.fov=52
	var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#282a25");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#e4d8c6");env.environment.ambient_light_energy=.48;room.add_child(env)
	var key=DirectionalLight3D.new();room.add_child(key);key.rotation_degrees=Vector3(-66,-30,0);key.light_energy=.78;key.shadow_enabled=true
	var table=MeshInstance3D.new();var mesh=BoxMesh.new();mesh.size=Vector3(1.05,.08,.92);table.mesh=mesh;var mat=StandardMaterial3D.new();mat.albedo_color=Color("#4a382c");mat.roughness=.91;table.material_override=mat;room.add_child(table);table.position.y=-.068
	var out=OS.get_environment("CARD_CAPTURE_DIR")
	if out.is_empty():out=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	DirAccess.make_dir_recursive_absolute(out)
	for g in P.games()+[{"id":"peg_solitaire","variants":[{"id":"english_metal"}]}]:
		var v=g.variants[0].id
		var capture_id=g.id+("_metal" if v.ends_with("_metal") else "")
		if g.id=="fifteen":v="4x4"
		var state=P.new_game(g.id,v,9027)
		var surface=Surface.new();room.add_child(surface);surface.setup(g.id,v,Vector2(.74,.58),cam);surface.show_view(P.view(state))
		await create_timer(.18).timeout;await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(out+"/mechanical_"+capture_id+".png")!=OK:quit(1);return
		var actions=P.legal_actions(state)
		if not actions.is_empty():
			state=P.apply_action(state,actions[0]).state;surface.show_view(P.view(state),true)
			await create_timer(.32).timeout;await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(out+"/mechanical_"+capture_id+"_move.png")!=OK:quit(1);return
		room.remove_child(surface);surface.queue_free()
	print("captured twelve real puzzle views")
	quit()

