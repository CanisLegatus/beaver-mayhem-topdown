extends SceneTree
const Fixture:=preload("res://fixture.gd")
const Walk:=preload("res://walk_routes.gd")
var f:=Fixture.new();var v:=CharacterBody3D.new();var failures:=0;var legs:=0
func _initialize():call_deferred("run")
func step(t:Vector3,name:String)->void:
	legs+=1
	for i in 560:
		await physics_frame
		var d:=Vector3(t.x-v.position.x,0,t.z-v.position.z)
		if d.length()<.10 and absf(v.position.y-(t.y+.77))<.32:return
		if d.length()>.05:d=d.normalized()
		v.velocity=Vector3(d.x*3.4,v.velocity.y-9.8/60.,d.z*3.4)
		v.move_and_slide()
	failures+=1;push_error("%s missed by %s, expected %s" % [name,v.position,t]);v.position=t+Vector3.UP*.80;v.velocity=Vector3.ZERO
func run():
	root.add_child(f);f.install(OS.get_environment("RUIN_MODELS"),not OS.get_environment("RUIN_MODELS").is_empty());Walk.std(f)
	var col:=CollisionShape3D.new();var cap:=CapsuleShape3D.new();cap.radius=.22;cap.height=1.54;col.shape=cap;v.add_child(col);v.collision_layer=1;v.collision_mask=6;v.floor_snap_length=.25;v.floor_max_angle=deg_to_rad(49.);root.add_child(v)
	v.position=Vector3(3.75,.8,-9.60)
	for t in [Vector3(0,0,-9.60),Vector3(0,0,-7.4),Vector3(0,0,3.8),Vector3(0,-6.4,16.3),Vector3(4,-6.4,20),Vector3(6.7,-6.4,23.38),Vector3(12.1,-2.22,23.38),Vector3(13.12,-2.22,23.4),Vector3(13.12,-2.22,45.62),Vector3(12.1,-2.22,45.62),Vector3(6.8,-6.4,45.62),Vector3(3,-6.4,49)]:
		await step(t,"from street to far platform")
	v.position=Vector3(12,-5.6,16.2);v.velocity=Vector3.ZERO
	for t in [Vector3(20,-6.4,16.18),Vector3(20,-6.4,10),Vector3(40,-6.4,10),Vector3(40,-6.4,16.18)]:
		await step(t,"through paid U gallery")
	f.queue_free();v.queue_free();await physics_frame
	print("WALK ROUTES ",legs-failures,"/",legs,"; errors=",failures);quit(1 if failures else 0)
