extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
const S=preload("res://scripts/intellectual/strategy/surface.gd")
func _initialize()->void:
	call_deferred("_render")
func _render()->void:
	root.size=Vector2i(1280,920)
	var stage:=Node3D.new();root.add_child(stage)
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#3a392f")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_energy=.7
	stage.add_child(env)
	var light:=OmniLight3D.new();light.position=Vector3(-.4,.85,.3);light.light_energy=2.;light.omni_range=3.;light.light_color=Color("#ffddbf");light.shadow_enabled=true;stage.add_child(light)
	var cam:=Camera3D.new();stage.add_child(cam);cam.position=Vector3(0,.82,.48);cam.look_at(Vector3.ZERO);cam.fov=52;cam.current=true
	S.warm()
	for row in P.games():
		var extent:=Vector2(.94,.78) if row.id=="dai_shogi" else Vector2(.84,.72)
		var surface:=S.new();stage.add_child(surface)
		surface.setup(row.id,row.variants[0].id,extent,cam)
		var state:=P.new_game(row.id,row.variants[0].id,0)
		surface.show_view(P.view(state))
		await create_timer(.5).timeout
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			var pic:=root.get_texture().get_image();pic.save_png("/tmp/int-strategy/"+row.id+"-baked.png")
		surface.queue_free();await process_frame
	quit()
