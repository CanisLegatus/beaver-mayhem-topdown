extends SceneTree
const C:=preload("res://section_visibility.gd")
const Fixture:=preload("res://fixture.gd")
func _initialize():call_deferred("run")
func run():
	var f:=Fixture.new();root.add_child(f);var camera:=Camera3D.new();f.add_child(camera);camera.current=true
	var vis:=C.new();var plan:Dictionary=preload("res://station_lighting.gd").read_views();var seen:=0;var bad:=0
	var out:Dictionary={}
	for k:String in plan.cameras:
		var a:Array=plan.cameras[k];var p:Array=a[0];var dir:Array=a[1];camera.position=Vector3(p[0],p[1],p[2]);camera.look_at(Vector3(dir[0],dir[1],dir[2]))
		camera.fov=rad_to_deg(2*atan(36.*float(root.size.y)/float(root.size.x)/(2.*float(a[2]))));vis.update(camera,f,true,true)
		out[k]=vis.hidden.duplicate();seen+=1
	# Looking directly through the lower shaft cannot hide its visible volume, even with no meshes loaded.
	camera.position=Vector3(0,-4.8,18.3);camera.look_at(Vector3(0,-3.26,14.7));vis.update(camera,f,true,true);if "shaft" in vis.hidden:bad+=1
	# Facing the platform edge from the same coordinates, no upper room can be seen.
	camera.look_at(Vector3(0,-4.7,30));vis.update(camera,f,true,true);if not "entry" in vis.hidden:bad+=1
	# Looking back through an open vestibule the blind pocket can be visible; it is not distance culled.
	camera.position=Vector3(0,1.58,-.8);camera.look_at(Vector3(0,1.58,-7.65));vis.update(camera,f,true,true);if "city" in vis.hidden:bad+=1
	if not OS.get_environment("PORTAL_REPORT").is_empty():
		var w:=FileAccess.open(OS.get_environment("PORTAL_REPORT"),FileAccess.WRITE);w.store_string(JSON.stringify(out))
	f.queue_free();await physics_frame;print("PORTALS ",seen+3-bad,"/",seen+3," failures=",bad);quit(1 if bad else 0)
