extends SceneTree
# Real Godot graphics fixture. No generated substitute; needs Xvfb or actual GPU.
const P=preload("res://scripts/intellectual/twisty/provider.gd")
const S=preload("res://scripts/intellectual/twisty/surface.gd")
const Geo=preload("res://scripts/intellectual/twisty/geometry.gd")
func _initialize():
	call_deferred("_start")
func _shot(name:String):
	await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	var dir=OS.get_environment("INTELLECTUAL_SCREENSHOTS")
	if dir.is_empty():dir="user://"
	if image==null or image.save_png(dir.path_join(name))!=OK:push_error("capture failed "+name)
func _start():
	root.size=Vector2i(1280,720)
	var world=Node3D.new();root.add_child(world)
	var camera=Camera3D.new();world.add_child(camera);camera.position=Vector3(0,.63,.94);camera.look_at(Vector3(0,.16,.03));camera.fov=42.;root.msaa_3d=Viewport.MSAA_4X;camera.make_current()
	var env=WorldEnvironment.new();world.add_child(env);env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#182625");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#d4e4ea");env.environment.ambient_light_energy=.43
	var lamp=OmniLight3D.new();world.add_child(lamp);lamp.position=Vector3(-.6,1.2,.55);lamp.light_energy=.62;lamp.omni_range=3.;lamp.shadow_enabled=true;lamp.shadow_blur=1.7
	var fill=OmniLight3D.new();world.add_child(fill);fill.position=Vector3(.58,.68,-.44);fill.light_color=Color("#bbd9e8");fill.light_energy=.42;fill.omni_range=2.4
	var table=MeshInstance3D.new();world.add_child(table)
	table.mesh=Geo.hardware_box(Vector3(1.2,.045,.8),.013,Color("#594334"));table.material_override=Geo.material(Color("#70523d"),0.,.77);table.position.y=-.0225
	for d in P.games():
		var v=d.variants[1 if d.id=="rubik" else 0].id
		var surface=S.new();world.add_child(surface);surface.setup(d.id,v,Vector2(.75,.63),camera);surface.show_view(P.view(P.new_game(d.id,v,0,{"mode":"solved"})))
		await create_timer(.30).timeout
		await _shot(d.id+"-solved.png")
		var s=P.new_game(d.id,v,7,{"scramble_length":10})
		surface.show_view(P.view(s))
		var a=P.suggest(s);var r=P.apply_action(s,a)
		if not r.ok:quit(1);return
		surface.show_view(P.view(r.state),true);surface.set_session_metrics(16.8,int(r.state.moves),{"best_seconds":52.4})
		await create_timer(.35).timeout
		await _shot(d.id+"-working.png")
		if d.id=="hypercube4":
			surface.projected=true;surface.show_view(P.view(r.state))
			await create_timer(.2).timeout;await _shot("hypercube4-projection.png")
		surface.queue_free();await process_frame
	quit()
