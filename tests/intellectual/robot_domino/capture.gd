extends SceneTree
const G=preload("res://scripts/intellectual/robot_domino/provider.gd")
const S=preload("res://scripts/intellectual/robot_domino/surface.gd")
func _initialize():go.call_deferred()
func go():
	root.size=Vector2i(1280,720)
	var sc=Node3D.new();root.add_child(sc)
	var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#354a47");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#e4d7b9");env.environment.ambient_light_energy=.38;sc.add_child(env)
	var light=DirectionalLight3D.new();sc.add_child(light);light.rotation_degrees=Vector3(-50,-22,0);light.light_energy=.78;light.shadow_enabled=true
	var cam=Camera3D.new();sc.add_child(cam);cam.position=Vector3(.03,1.1,.62);cam.look_at(Vector3.ZERO);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=1.12;cam.current=true
	for game in ["domino","programmable_robot"]:
		var id="classic" if game=="domino" else "sort"
		var surface=S.new();sc.add_child(surface);surface.setup(game,id,Vector2(1.6,1.),cam)
		var state=G.new_game(game,id,14)
		if game=="domino":
			for j in range(5):
				if state.status!="playing":break
				var a=G.ai_action(G.view(state,state.turn),j+4)
				state=G.apply_action(state,a).state
		surface.show_view(G.view(state,maxi(0,int(state.turn))),false);await create_timer(.8).timeout;await RenderingServer.frame_post_draw
		var folder=OS.get_environment("INTELLECTUAL_CAPTURE_DIR")
		if folder.is_empty():folder="/tmp"
		var im=root.get_texture().get_image()
		if im==null or im.is_empty() or im.save_png(folder.path_join(game+".png"))!=OK:quit(1);return
		if game=="domino":
			cam.position=Vector3(0,.52,.33);cam.look_at(Vector3(0,0,.2));cam.size=.57
			await create_timer(.6).timeout;await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("domino_close.png"))
			cam.position=Vector3(.03,1.1,.62);cam.look_at(Vector3.ZERO);cam.size=1.12
		if game=="programmable_robot":
			var u=float(surface.robot.get_meta("unit"))
			cam.position=surface.robot.global_position+Vector3(u*3.2,u*5,u*4);cam.look_at(surface.robot.global_position);cam.size=u*3.8
			await create_timer(.6).timeout;await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("robot_close.png"))
			cam.position=Vector3(.03,1.1,.62);cam.look_at(Vector3.ZERO);cam.size=1.12
		sc.remove_child(surface);surface.queue_free()
	quit()
