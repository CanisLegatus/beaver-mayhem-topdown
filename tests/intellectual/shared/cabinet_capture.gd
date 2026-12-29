extends SceneTree
const Cabinet=preload("res://scripts/intellectual/shared/cabinet.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
func _initialize()->void:
	call_deferred("_render")
func _render()->void:
	root.size=Vector2i(1280,920)
	var stage:=Node3D.new();root.add_child(stage)
	for path in ["res://assets/jobs/guard/keeper-shell-r11.glb","res://assets/jobs/guard/keeper-furnishings-r11.glb","res://assets/jobs/guard/keeper-dressing-r12.glb"]:
		if ResourceLoader.exists(path):
			var packed:PackedScene=load(path)
			stage.add_child(packed.instantiate())
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#35443d")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#e2dcce");env.environment.ambient_light_energy=.55
	stage.add_child(env)
	var lamp:=OmniLight3D.new();lamp.position=Vector3(1.3,1.9,-3.15);lamp.light_energy=2.2;lamp.light_color=Color("#ffd8ad");lamp.omni_range=3.0;lamp.shadow_enabled=true;stage.add_child(lamp)
	var cabinet:=Cabinet.new();cabinet.position=Vector3(2.60,.82,-3.75);cabinet.rotation.y=-PI/2;stage.add_child(cabinet)
	var store:=Store.fresh();Store.ensure_collection(store,"guard",12);cabinet.setup(store,"guard")
	var cam:=Camera3D.new();cam.position=Vector3(.92,1.43,-3.58);cam.fov=52;stage.add_child(cam);cam.look_at(Vector3(2.40,1.37,-3.75));cam.current=true
	await process_frame
	await create_timer(.8).timeout
	if DisplayServer.get_name()=="headless":
		print("HEADLESS: no rendered PNG");quit();return
	await RenderingServer.frame_post_draw
	var p:=root.get_texture().get_image()
	var out:="/tmp/int-cabinet/cabinet-mounted.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.substr(6)
	var result:=p.save_png(out)
	quit(0 if result==OK else 1)
