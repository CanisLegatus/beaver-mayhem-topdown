extends SceneTree
const P=preload("res://scripts/intellectual/twisty/provider.gd")
const S=preload("res://scripts/intellectual/twisty/surface.gd")
var checks:=0
var bad:=0
func ck(ok:bool,label:String):
	checks+=1
	if not ok:bad+=1;printerr("FAIL ",label)
func projected_box(cam:Camera3D,node:MeshInstance3D)->Rect2:
	var bounds=node.get_aabb()
	var rect=Rect2(cam.unproject_position(node.to_global(bounds.position)),Vector2.ZERO)
	for j in 8:rect=rect.expand(cam.unproject_position(node.to_global(bounds.get_endpoint(j))))
	return rect
func _initialize():call_deferred("_start")
func _start():
	# Exact guard/portable camera-local transform, not tabletop view.
	var viewport=SubViewport.new();viewport.size=Vector2i(960,540);root.add_child(viewport)
	var world=Node3D.new();viewport.add_child(world)
	var cam=Camera3D.new();cam.fov=56;world.add_child(cam);cam.make_current()
	var anchor=Node3D.new();cam.add_child(anchor)
	anchor.transform=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,0,-.38))
	for info in P.games():
		if info.id=="hypercube4":continue # table-only registry
		for variant in info.variants:
			var s=S.new();anchor.add_child(s);s.setup(info.id,variant.id,Vector2(.22,.22),cam)
			s.set_held_view(true);s.show_view(P.view(P.new_game(info.id,variant.id,9)))
			s.set_session_metrics(65.3,17,{"best_seconds":100.5})
			await process_frame
			var plate:MeshInstance3D=s.get_node("PhysicalTimer")
			var lcd:Label3D=s.get_node("TimerLCD")
			var rect=projected_box(cam,plate)
			ck(rect.position.y>0 and rect.end.y<540 and rect.position.x>0 and rect.end.x<960,"panel inside "+variant.id+str(rect))
			ck(rect.size.y>40 and rect.size.x>150,"physical panel legibility "+variant.id+str(rect))
			ck(lcd.text.begins_with("01:05.3") and lcd.text.contains("017"),"timer text")
			for rotation in [Vector3(.20,.35,0),Vector3(.4,.8,.2),Vector3(1.,.5,.4),Vector3(0,0,0),Vector3(.8,2.,.7)]:
				s.holder.rotation=rotation
				await process_frame
				var first=true;var object_rect=Rect2()
				for node in s.parts.values():
					var rr=projected_box(cam,node);object_rect=rr if first else object_rect.merge(rr);first=false
				ck(not rect.intersects(object_rect),"LCD/cube projection overlap "+info.id+" "+variant.id+str(rect)+str(object_rect))
				var px=cam.unproject_position(lcd.global_position)
				ck(s._hit_timer(px) and s._pick(px).is_empty(),"LCD touch ray unoccluded "+variant.id)
			s.queue_free();await process_frame
	print("held timer ",checks-bad,"/",checks," passed");quit(bad)
