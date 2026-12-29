extends SceneTree
# Real Godot, requires renderer. Image assets and atlas textures not mockups.
const R=preload("res://scripts/cards/spatial/book_3d.gd")
const Catalog=preload("res://scripts/books/catalog.gd")
func _initialize():run.call_deferred()
func shot(name:String,out:String):
	await create_timer(.14).timeout;await RenderingServer.frame_post_draw
	var ok=root.get_texture().get_image().save_png(out+"/"+name+".png")==OK
	if not ok:quit(1)
func run():
	root.size=Vector2i(1280,900)
	var room=Node3D.new();root.add_child(room)
	var cam=Camera3D.new();room.add_child(cam);cam.current=true;cam.fov=62
	var ambient=WorldEnvironment.new();var env=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#282f29");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#dfdfdf");env.ambient_light_energy=.7;ambient.environment=env;room.add_child(ambient)
	var light=DirectionalLight3D.new();room.add_child(light);light.rotation_degrees=Vector3(-19,-24,0);light.light_energy=1.2
	var anchor=Node3D.new();cam.add_child(anchor);anchor.position=Vector3(0,0,-.55);anchor.rotation.x=PI*.5
	var b=R.new();anchor.add_child(b);var progress={}
	var out=OS.get_environment("CARD_CAPTURE_DIR")
	if out.is_empty():out=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	DirAccess.make_dir_recursive_absolute(out)
	for id in ["pyramid","zamshel"]:
		if id=="pyramid":b.setup(id,progress,cam,Vector2(.58,.42))
		else:b.setup_legacy(id,Catalog.ITEMS[id].title,Catalog.pages(id),3,progress,cam,Vector2(.58,.42),Catalog.ITEMS[id])
		b.begin_inspection();b._pose(.13,-.08);await shot(id+"_ink_front",out)
		b._pose(-1.3,0.12);await shot(id+"_ink_spine",out)
		b._pose(PI-.13,-.08);await shot(id+"_ink_back",out)
		b.open_from_inspection();await create_timer(.7).timeout
		if id=="pyramid":b.goto_chapter("rules")
		else:
			for i in b.page_count():
				if b._pages[i].rows.any(func(row):return row.kind=="image"):b.goto_page(i);break
		await create_timer(.8).timeout;await shot(id+"_ink_open",out)
	print("captured physical UV front/spine/back and open pages")
	quit()

