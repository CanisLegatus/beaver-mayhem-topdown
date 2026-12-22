extends SceneTree
const Lighting:=preload("res://station_lighting.gd")
func _initialize():call_deferred("run")
func run():
	var n:=Node3D.new();root.add_child(n);var l:=Lighting.new();var plan:=Lighting.read_views();if plan.is_empty():quit(1);return
	l.install(n,OS.get_environment("FACTION"),plan);var bad:=0;var total:=0
	for p in [Vector3(3.41,1.58,-4.35),Vector3(-.2,-4.88,22.94),Vector3(22.52,-4.88,10.65),Vector3(9.50,1.6,1.5)]:
		l.update(p,true);var expected:Array=range(l.marks.size());expected.sort_custom(func(a,b):return p.distance_squared_to(l.marks[a][0])<p.distance_squared_to(l.marks[b][0]))
		total+=1
		if l.lamps.size()!=6 or l.selections.size()!=6:bad+=1
		for i in 6:
			total+=1;if not expected[i] in l.selections or not l.lamps[i].visible or l.lamps[i].shadow_enabled:bad+=1
		var calls:=l.refreshes;var sel:=l.selections.duplicate();l.update(p+Vector3(.05,0,.03));total+=1
		if calls!=l.refreshes or sel!=l.selections:bad+=1
	n.queue_free();await physics_frame;print("LIGHTING PLAN ",total-bad,"/",total,"; lamps=",l.lamps.size()," failures=",bad);quit(1 if bad else 0)
