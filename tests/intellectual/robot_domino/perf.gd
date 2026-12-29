extends SceneTree
const G=preload("res://scripts/intellectual/robot_domino/provider.gd")
const S=preload("res://scripts/intellectual/robot_domino/surface.gd")
func _initialize():go.call_deferred()
func stats(a:Array)->Dictionary:
	a.sort();return {"p50":a[int(a.size()*.5)],"p95":a[int(a.size()*.95)],"p99":a[int(a.size()*.99)],"max":a.back()}
func go():
	root.size=Vector2i(1280,720)
	var sc=Node3D.new();root.add_child(sc)
	var cam=Camera3D.new();sc.add_child(cam);cam.position=Vector3(0,1.3,1.1);cam.look_at(Vector3.ZERO);cam.current=true
	var sf=S.new();sc.add_child(sf);sf.setup("programmable_robot","custom",Vector2(1.6,1.),cam)
	var s=G.new_game("programmable_robot","custom",13,{"program":"loop: ADD R0 1\nJMP loop"})
	sf.show_view(G.view(s),false);await process_frame
	s=G.apply_action(s,{"type":"run","id":"run"}).state;sf.show_view(G.view(s),false)
	var original_robot=sf.robot.get_instance_id();var build=sf._robot_static_builds;var ctrl=sf._robot_control_builds
	var logic=[];var visuals=[]
	for i in range(300):
		var t=Time.get_ticks_usec()
		var result=G.apply_action(s,{"type":"tick","count":1})
		logic.append(float(Time.get_ticks_usec()-t)/1000.);s=result.state
		var o=G.view(s);t=Time.get_ticks_usec();sf.show_view(o,true);visuals.append(float(Time.get_ticks_usec()-t)/1000.)
		if i%30==0:await process_frame
	var stable=sf.robot.get_instance_id()==original_robot and sf._robot_static_builds==build and sf._robot_control_builds==ctrl
	print("PERF provider transition ",stats(logic)," surface ",stats(visuals)," retained=",stable)
	# Rapid toggles, retained stage and save/restore exact snapshot.
	for i in range(12):
		s=G.apply_action(s,{"type":"pause","id":"pause"}).state;sf.show_view(G.view(s),true)
		s=G.apply_action(s,{"type":"switch","id":"switch0"}).state;sf.show_view(G.view(s),true)
		s=G.apply_action(s,{"type":"run","id":"run"}).state;sf.show_view(G.view(s),true)
	var saved=bytes_to_var(var_to_bytes(s))
	var ok=stable and G.validate(saved) and saved==s and sf.robot.get_instance_id()==original_robot and sf._robot_static_builds==build
	print("PERF RAPID/SAVE ",ok);quit(int(not ok))
