extends SceneTree
# Real Godot 3D capture, not a mockup. CARD_CAPTURE_DIR must exist or be writable.
const Reader=preload("res://scripts/cards/spatial/book_3d.gd")
func _initialize():run.call_deferred()
func run():
	root.size=Vector2i(1280,900)
	var room=Node3D.new();root.add_child(room)
	var table=MeshInstance3D.new();var slab=BoxMesh.new();slab.size=Vector3(1,.08,.82);table.mesh=slab;room.add_child(table);table.position.y=-.04
	var m=StandardMaterial3D.new();m.albedo_color=Color("#554030");m.roughness=.74;table.material_override=m
	var ambient=WorldEnvironment.new();var env=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#342a21");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#dfdfdf");env.ambient_light_energy=.62;ambient.environment=env;room.add_child(ambient)
	var light=DirectionalLight3D.new();room.add_child(light);light.rotation_degrees=Vector3(-65,-25,-7);light.light_energy=1.1;light.shadow_enabled=true
	var cam=Camera3D.new();room.add_child(cam);cam.position=Vector3(.0,.63,.24);cam.look_at(Vector3(0,.01,0));cam.current=true;cam.fov=52
	var book=Reader.new();room.add_child(book)
	var progress={};var out=OS.get_environment("CARD_CAPTURE_DIR")
	if out.is_empty():out=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	DirAccess.make_dir_recursive_absolute(out)
	for g in ["pyramid","bridge","preferans","holdem"]:
		if not book.setup(g,progress,cam,Vector2(.58,.42)):quit(1);return
		book.goto_chapter("rules")
		await create_timer(.8).timeout
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(out+"/physical_"+g+".png")!=OK:quit(1);return
	book.close_book();await create_timer(.7).timeout;await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(out+"/physical_cover.png")!=OK:quit(1);return
	print("Physical 3D capture: 4 opened volumes + closed individual cover")
	quit()

