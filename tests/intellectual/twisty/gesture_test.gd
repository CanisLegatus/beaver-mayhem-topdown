extends SceneTree
const P=preload("res://scripts/intellectual/twisty/provider.gd")
const S=preload("res://scripts/intellectual/twisty/surface.gd")
var bad:=0
var acted:Dictionary={}
func _initialize():
	call_deferred("_start")
func _start():
	root.size=Vector2i(1280,720)
	var world=Node3D.new();root.add_child(world)
	var camera=Camera3D.new();world.add_child(camera);camera.position=Vector3(0,.70,.90);camera.look_at(Vector3(0,.20,0));camera.make_current()
	for d in P.games():
		var v=d.variants[0].id
		var surface=S.new();world.add_child(surface);surface.setup(d.id,v,Vector2(.6,.5),camera)
		var s=P.new_game(d.id,v,14)
		surface.show_view(P.view(s));surface.action_requested.connect(func(a):acted=a)
		await process_frame
		acted={}
		for node in surface.parts.values():
			var px:Vector2=camera.unproject_position(node.global_position)
			if not Rect2(Vector2.ZERO,root.size).has_point(px):continue
			for drag in [Vector2(45,0),Vector2(-45,0),Vector2(0,45),Vector2(0,-45)]:
				surface.pointer_press(px);surface.pointer_drag(px+drag,drag);surface.pointer_release(px+drag,180)
				if not acted.is_empty():break
			if not acted.is_empty():break
		if acted.is_empty() or not P.apply_action(s,acted).ok:
			bad+=1;printerr("gesture missed ",d.id)
		else:print(d.id," gesture emitted legal ",acted.id)
		var basis:Basis=surface.holder.basis
		surface.pointer_press(Vector2(4,4));surface.pointer_drag(Vector2(44,34),Vector2(40,30));surface.pointer_release(Vector2(44,34),150)
		if surface.holder.basis==basis:bad+=1;printerr("orbit did not move")
		surface.queue_free();await process_frame
	print("gesture errors ",bad);quit(bad)
