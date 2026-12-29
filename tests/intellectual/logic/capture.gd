extends SceneTree
# Render the real game nodes and play using the same camera rays as Android.
const Provider=preload("res://scripts/intellectual/logic/provider.gd")
const Surface=preload("res://scripts/intellectual/logic/surface.gd")
var world:Node3D
var cam:Camera3D
var surf:Node3D
var state={}
var checks=0
var bad=[]
func ck(b:bool,m:String)->void:
	checks+=1
	if not b:bad.append(m)
func _initialize()->void:_run.call_deferred()
func _setup()->void:
	root.size=Vector2i(1280,720)
	world=Node3D.new();root.add_child(world)
	var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#161d1b");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#e6d9bb");env.environment.ambient_light_energy=.40;world.add_child(env)
	var light=DirectionalLight3D.new();world.add_child(light);light.rotation_degrees=Vector3(-65,-25,0);light.light_color=Color("#ffe3c3");light.light_energy=.78;light.shadow_enabled=true
	var rim=OmniLight3D.new();world.add_child(rim);rim.position=Vector3(.34,.7,.25);rim.light_energy=.22;rim.light_color=Color("#bdd3e0");rim.omni_range=2.
	cam=Camera3D.new();world.add_child(cam);cam.position=Vector3(0,.84,.075);cam.look_at(Vector3.ZERO);cam.fov=52;cam.current=true
func _scene(game:String,v:String,seed:int,options:Dictionary={})->void:
	if is_instance_valid(surf):world.remove_child(surf);surf.queue_free()
	state=Provider.new_game(game,v,seed,options)
	ck(Provider.validate(state),"valid "+game)
	surf=Surface.new();world.add_child(surf)
	surf.setup(game,v,Vector2(.94,.66),cam)
	surf.action_requested.connect(func(a):
		var r=Provider.apply_action(state,a)
		if r.ok:state=r.state;surf.show_view(Provider.view(state,0),true)
		else:bad.append("physical action rejected "+str(a)))
	surf.show_view(Provider.view(state,0))
	await process_frame
func _tap(p:Vector2,duration:=60)->void:
	var pos=cam.unproject_position(surf.to_global(surf._pos(p,surf.board_height)))
	ck(surf.pointer_press(pos),"physical press "+state.game)
	ck(surf.pointer_release(pos,duration),"physical release "+state.game)
func _swipe(p:Vector2,q:Vector2)->void:
	var first=cam.unproject_position(surf.to_global(surf._pos(p,surf.board_height)))
	ck(surf.pointer_press(first),"physical drag press "+state.game)
	for j in range(1,9):
		var pt=p.lerp(q,j/8.)
		surf.pointer_drag(cam.unproject_position(surf.to_global(surf._pos(pt,surf.board_height))),Vector2.ZERO)
	var last=cam.unproject_position(surf.to_global(surf._pos(q,surf.board_height)))
	ck(surf.pointer_release(last,360),"physical drag release "+state.game)
func _frame(id:String)->void:
	if DisplayServer.get_name()=="headless":return
	await create_timer(.48).timeout
	await RenderingServer.frame_post_draw
	var args=OS.get_cmdline_user_args()
	var dir=args[0] if not args.is_empty() else "user://"
	var img=root.get_texture().get_image()
	ck(img!=null and not img.is_empty(),"actual capture")
	if img!=null and not img.is_empty():ck(img.save_png(dir.path_join("logic-"+id+".png"))==OK,"saved image "+id)
func _run()->void:
	_setup();await process_frame
	await _scene("mastermind","code4",27)
	for j in [0,1,2,3]:
		await _tap(Vector2(.12+.59*j/5.,.915))
	await _tap(Vector2(.925,.91))
	ck(state.moves==1 and state.history.size()==1,"physical complete code row")
	await _frame("mastermind")
	await _scene("lights_out","5x5",17,{"difficulty":1})
	var before=int(state.board)
	await _tap(Vector2(.5,.48))
	ck(int(state.board)!=before and state.moves==1,"physical cell toggles cross")
	await _frame("lights-out")
	await _scene("sprouts","normal",7,{"spots":3})
	var a=Vector2(state.spots[0][0],state.spots[0][1]);var b=Vector2(state.spots[1][0],state.spots[1][1])
	await _swipe(a,b)
	ck(state.moves==1 and state.spots.size()==4 and state.edges.size()==2,"drawn line produces new spot")
	await _frame("sprouts")
	await _scene("ricochet","8x8",71,{"difficulty":1})
	var rr=int(state.robots[state.target_robot]);var step=minf(surf.extent.x*.91/8.,surf.extent.y*.85/8.);var sx=step/surf.extent.x;var sy=step/surf.extent.y
	var p=Vector2(.5+(rr%8-3.5)*sx,.51+(floori(rr/8.)-3.5)*sy)
	await _swipe(p,p+Vector2(0,-.10))
	ck(state.moves==1 and state.robots[state.target_robot]!=rr,"physical robot slides to obstacle")
	await _frame("ricochet")
	cam.position=Vector3(0,.63,.57);cam.look_at(Vector3.ZERO);await _frame("ricochet-oblique")
	cam.position=Vector3(0,.84,.075);cam.look_at(Vector3.ZERO)
	await _scene("einstein","easy",2)
	await _tap(Vector2(.06+.6/5.*1.5,.16+.58/3.*.5))
	await _tap(Vector2(.06+.6*.5/4,.83))
	ck(int(state.grid[0][0])==0,"physical tile assigned")
	await _tap(Vector2(.06+.6*1.5/4,.83),550)
	ck(((int(state.notes[0][0])>>1)&1)==0,"long physical tap toggles note")
	await _frame("einstein")
	cam.position=Vector3(0,.63,.57);cam.look_at(Vector3.ZERO);await _frame("einstein-oblique")
	print("LOGIC physical ",checks," failures ",bad," graphical=",DisplayServer.get_name())
	quit(0 if bad.is_empty() else 1)

