extends SceneTree
const P=preload("res://scripts/intellectual/mechanical/provider.gd")
const Surface=preload("res://scripts/intellectual/mechanical/surface.gd")
var current={}
var changes=0
var failures=0
var checks=0
var surface
func ck(value:bool,label:String):
	checks+=1
	if not value:failures+=1;printerr("FAIL "+label)
func _initialize():run.call_deferred()
func commit(a:Dictionary):
	var r=P.apply_action(current,a)
	if r.ok:
		current=r.state;changes+=1;surface.show_view(P.view(current),true)
func run():
	var room=Node3D.new();root.add_child(room)
	var cam=Camera3D.new();room.add_child(cam);cam.position=Vector3(0,.82,.57);cam.look_at(Vector3.ZERO);cam.current=true
	for d in P.games():
		var v=d.variants[0].id
		current=P.new_game(d.id,v,723)
		surface=Surface.new();room.add_child(surface);surface.setup(d.id,v,Vector2(.73,.58),cam);surface.action_requested.connect(commit);surface.show_view(P.view(current))
		ck(surface._moving_parts.size()>0,d.id+" physical objects")
		var action=P.legal_actions(current)[0]
		var before=changes
		match d.id:
			"fifteen":
				var tag="tile:%d"%action.args[0]
				var pos=cam.unproject_position(surface._moving_parts[tag].global_position)
				ck(surface.pointer_press(pos),"fifteen real ray")
				surface.pointer_release(pos,60)
			"klotski":
				var tag="block:%d"%action.args[0]
				var point=surface._moving_parts[tag].global_position
				var a=cam.unproject_position(point);var b=cam.unproject_position(point+Vector3(action.args[1],0,action.args[2])*surface._board_cell)
				ck(surface.pointer_press(a),"klotski ray")
				surface.pointer_drag(b,b-a);surface.pointer_release(b,350)
			"peg_solitaire":
				var a=cam.unproject_position(surface._moving_parts["peg:%d"%action.args[0]].global_position)
				var b=cam.unproject_position(surface._moving_parts["hole:%d"%action.args[2]].global_position)
				ck(surface.pointer_press(a),"peg ray")
				surface.pointer_release(a,60);surface.pointer_press(b);surface.pointer_release(b,60)
			"hanoi":
				var a=cam.unproject_position(surface._moving_parts["disk:1"].global_position)
				var r=action.args[1]
				var b=cam.unproject_position(surface._moving_parts["rod:%d"%r].global_position)
				ck(surface.pointer_press(a),"disk ray")
				surface.pointer_drag(b,b-a);surface.pointer_release(b,300)
			"soma":
				var a=action.args
				var p=surface._moving_parts["piece:%d"%a[0]]
				ck(p.get_child_count()>0,"real cubes")
				# Test exact logical snapping independently of view orientation.
				surface._apply("place",a)
		ck(changes==before+1,d.id+" committed physical action")
		ck(P.validate(current),d.id+" state after physical gesture")
		var saved=JSON.parse_string(JSON.stringify(current));ck(P.validate(saved),d.id+" JSON restoration")
		surface.queue_free();await process_frame
	print("surface ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)

