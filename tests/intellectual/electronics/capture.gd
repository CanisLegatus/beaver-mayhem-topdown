extends SceneTree
# Real Godot graphics runner. CPU model comes from provider, not a render-only prop.
const P=preload("res://scripts/intellectual/electronics/provider.gd")
const S=preload("res://scripts/intellectual/electronics/surface.gd")
func _initialize()->void:call_deferred("_capture")
func shot(name:String)->void:
 await process_frame;await RenderingServer.frame_post_draw
 var output:=OS.get_environment("CARD_SCREENSHOTS")
 if output.is_empty():output="user://"
 var im:=root.get_texture().get_image()
 if im==null or im.is_empty():printerr("No real graphics output");quit(1);return
 if im.save_png(output.path_join(name+".png"))!=OK:quit(1)
func _capture()->void:
 root.size=Vector2i(1280,720)
 var scene=Node3D.new();root.add_child(scene)
 var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#142620");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#eddbc0");env.environment.ambient_light_energy=.45;scene.add_child(env)
 var light=DirectionalLight3D.new();scene.add_child(light);light.rotation_degrees=Vector3(-65,-25,0);light.light_energy=1.03;light.shadow_enabled=true
 var camera=Camera3D.new();scene.add_child(camera);camera.position=Vector3(0,1.10,.50);camera.fov=39.;camera.look_at(Vector3.ZERO);camera.current=true
 var bench=S.new();scene.add_child(bench);bench.setup("digital_electronics","course",Vector2(1.12,.70),camera)
 var state=P.new_game("digital_electronics","course",1,{"lesson":1})
 state=P.apply_action(state,{"type":"input","id":"a","value":1}).state
 state=P.apply_action(state,{"type":"input","id":"b","value":1}).state
 state=P.apply_action(state,{"type":"step","count":20}).state
 bench.show_view(P.view(state));await shot("electronics-half-adder")
 bench.queue_free();await process_frame
 bench=S.new();scene.add_child(bench);bench.setup("digital_electronics","cpu_lab",Vector2(1.12,.70),camera)
 state=P.new_game("digital_electronics","cpu_lab",2)
 for i in 6:state=P.apply_action(state,{"type":"step","count":64}).state
 assert(state.nodes.acc.memo.value==12 and state.nodes.ram.memo.memory["5"]==12)
 bench.tab="trace";bench.show_view(P.view(state));await shot("electronics-cpu-halt")
 bench.queue_free();await process_frame
 bench=S.new();scene.add_child(bench);bench.setup("turing_machine","binary_increment",Vector2(1.05,.60),camera)
 state=P.new_game("turing_machine","binary_increment",3)
 state=P.apply_action(state,{"type":"step","count":5}).state
 bench.show_view(P.view(state));await shot("turing-real-step")
 state=P.apply_action(state,{"type":"step","count":32}).state;assert(state.state=="halt")
 bench.show_view(P.view(state));await create_timer(.2).timeout;await shot("turing-0111-plus-one")
 print("Captured four real physical electronics and Turing scenes.")
 quit()
