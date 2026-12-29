extends SceneTree
# Actual in-hand camera anchor, same book used by gameplay and global wrapper.
const R=preload("res://scripts/cards/spatial/book_3d.gd")
const Catalog=preload("res://scripts/books/catalog.gd")
func _initialize():run.call_deferred()
func shot(path:String):
	await create_timer(.15).timeout
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(path)==OK
func run():
	root.size=Vector2i(1280,900)
	var room=Node3D.new();root.add_child(room)
	var cam=Camera3D.new();room.add_child(cam);cam.current=true;cam.fov=66
	var ambient=WorldEnvironment.new();var env=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#282f29");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#dfdfdf");env.ambient_light_energy=.7;ambient.environment=env;room.add_child(ambient)
	var light=DirectionalLight3D.new();room.add_child(light);light.rotation_degrees=Vector3(-19,-24,0);light.light_energy=1.2
	var anchor=Node3D.new();cam.add_child(anchor);anchor.position=Vector3(0,0,-.69);anchor.rotation.x=PI*.5
	var b=R.new();anchor.add_child(b)
	var out=OS.get_environment("CARD_CAPTURE_DIR")
	if out.is_empty():out=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	DirAccess.make_dir_recursive_absolute(out)
	var progress={}
	ck(b.setup("pyramid",progress,cam,Vector2(.58,.42)))
	b.begin_inspection();ck(await shot(out+"/held_pyramid_front.png"))
	b.inspect_drag(Vector2((PI-.56)/.009,0));ck(await shot(out+"/held_pyramid_back.png"))
	b.inspect_release();b.open_from_inspection();await create_timer(.65).timeout
	b.goto_chapter("rules");await create_timer(.7).timeout;ck(await shot(out+"/held_pyramid_open.png"))
	var old=Catalog.pages("zamshel")
	ck(b.setup_legacy("zamshel",Catalog.ITEMS.zamshel.title,old,3,progress,cam,Vector2(.58,.42),Catalog.ITEMS.zamshel))
	b.begin_inspection();ck(await shot(out+"/held_legacy_front.png"))
	b.open_from_inspection();await create_timer(.65).timeout;ck(await shot(out+"/held_legacy_open.png"))
	quit()
func ck(v:bool):
	if not v:printerr("capture failed");quit(1)

