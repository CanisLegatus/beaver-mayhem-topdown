extends SceneTree
const Fixture:=preload("res://fixture.gd")
const Solids:=preload("res://platform_props.gd")
var f:=Fixture.new();var count:=0;var bad:=0
func _initialize():call_deferred("run")
func ck(b:bool,m:String):
	count+=1
	if not b:bad+=1;push_error(m)
func run():
	root.add_child(f)
	var s:=OS.get_environment("FACTION")
	Solids.add(f,s);await physics_frame;await physics_frame
	var space:=f.get_world_3d().direct_space_state
	for d:Array in Solids.BOUNDS.get(s,[]):
		var x:float=(d[0]+d[1])*.5;var z:float=(d[2]+d[3])*.5
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,-4.,z),Vector3(x,-6.39,z),4))
		ck(not hit.is_empty() and absf(hit.position.y-(-6.4+d[4]))<.015,"Missing physical furniture")
	for d:Array in Solids.ROOM_ITEMS.get(s,[]):
		var px:float=(d[0]+d[1])*.5;var pz:float=(d[2]+d[3])*.5
		var h:=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(px,2,pz),Vector3(px,.02,pz),4))
		ck(not h.is_empty() and absf(h.position.y-d[4])<.015,"No collision under loaded trolley")
	for z in [21.5,23.,24.75,44.,46.5,48.1]:
		var q:=PhysicsRayQueryParameters3D.create(Vector3(-12.4,-5.7,z),Vector3(10.,-5.7,z),4)
		ck(space.intersect_ray(q).is_empty(),"New prop seals primary circulation band z="+str(z))
	f.queue_free();await physics_frame;print("FURNITURE SOLIDS ",s," ",count-bad,"/",count,"; errors=",bad);quit(1 if bad else 0)
