extends SceneTree
const P=preload("res://scripts/intellectual/twisty/provider.gd")
const S=preload("res://scripts/intellectual/twisty/surface.gd")
var bad:=0
func _initialize():
	call_deferred("_start")
func _start():
	var world=Node3D.new();root.add_child(world)
	var camera=Camera3D.new();world.add_child(camera);camera.position=Vector3(0,.8,.9);camera.look_at(Vector3(0,.16,0));camera.make_current()
	for d in P.games():
		for v in d.variants:
			var surface=S.new();world.add_child(surface);surface.setup(d.id,v.id,Vector2(.6,.5),camera)
			var s=P.new_game(d.id,v.id,9)
			surface.show_view(P.view(s))
			await process_frame
			var a=P.suggest(s);var r=P.apply_action(s,a)
			if not r.ok:bad+=1
			surface.show_view(P.view(r.state),true)
			await create_timer(.25).timeout
			for node in surface.parts.values():
				if node.mesh==null or node.mesh.get_surface_count()==0:bad+=1;printerr(d.id," empty solid ",node.name)
			print(d.id," ",v.id," meshes ",surface.parts.size())
			surface.queue_free();await process_frame
	print("surface failures ",bad);quit(bad)
