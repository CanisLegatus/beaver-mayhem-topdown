extends SceneTree
const P=preload("res://scripts/intellectual/strategy/provider.gd")
const S=preload("res://scripts/intellectual/strategy/surface.gd")
func _initialize()->void:
	call_deferred("_run")
func _run()->void:
	var cam:=Camera3D.new();root.add_child(cam);cam.position=Vector3(0,1,1);cam.look_at(Vector3.ZERO);cam.current=true
	var start:=Time.get_ticks_usec();S.warm();print("Baked mesh/atlas warm CPU ms: ",(Time.get_ticks_usec()-start)/1000.)
	for row in P.games():
		var s:=P.new_game(row.id,row.variants[0].id,42)
		var v:=P.view(s)
		var times:Array=[]
		for n in range(10):
			var node:=S.new();root.add_child(node)
			var before:=Time.get_ticks_usec()
			node.setup(row.id,s.variant,Vector2(.6,.6),cam);node.show_view(v)
			times.append((Time.get_ticks_usec()-before)/1000.)
			node.queue_free();await process_frame
		times.sort()
		print(row.id," headless CPU mount P50=",times[5]," P95≈",times[9])
	quit()
