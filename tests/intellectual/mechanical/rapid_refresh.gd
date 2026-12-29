extends SceneTree
# Regression: rapidly commit legal revisions while earlier piece animations
# are in flight. Stable geometry and node-bound Tween lifetime must survive.
const P=preload("res://scripts/intellectual/mechanical/provider.gd")
const S=preload("res://scripts/intellectual/mechanical/surface.gd")
var checks=0
var failures=0
func ck(v:bool,msg:String):
	checks+=1
	if not v:failures+=1;printerr("FAIL "+msg)
func _initialize():run.call_deferred()
func run():
	var room=Node3D.new();root.add_child(room)
	var camera=Camera3D.new();room.add_child(camera);camera.position=Vector3(0,1.1,.7);camera.look_at(Vector3.ZERO);camera.current=true
	for game in P.games():
		var id=game.id;var variant=game.variants[0].id
		var one=P.new_game(id,variant,9027)
		var action=P.legal_actions(one)[0]
		var result=P.apply_action(one,action);ck(result.ok,id+" legal step")
		if not result.ok:continue
		var two=result.state
		var surface=S.new();room.add_child(surface);surface.setup(id,variant,Vector2(.7,.58),camera)
		var v1=P.view(one);var v2=P.view(two);surface.show_view(v1)
		var ids={}
		for key in surface._moving_parts:ids[key]=surface._moving_parts[key].get_instance_id()
		var base_nodes=surface._world.get_child_count()
		for i in 64:
			surface.show_view(v2 if i%2==0 else v1,true)
			if i%2==0:await process_frame
		await create_timer(.65).timeout
		ck(surface._world.get_child_count()<=base_nodes+2,id+" no accumulate")
		for key in ids:
			ck(surface._moving_parts.has(key) and surface._moving_parts[key].get_instance_id()==ids[key],id+" stable key "+key)
		# A genuine variant/reset rebuild may release all node IDs. The tween
		# callbacks must not survive the removed nodes.
		surface.show_view(v2,true);surface._layout_key="forced reset";surface.show_view(v1,false)
		await create_timer(.5).timeout
		ck(is_instance_valid(surface),id+" rapid rebuild during animation")
		room.remove_child(surface);surface.queue_free();await process_frame
	print("rapid keyed refresh: ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)

