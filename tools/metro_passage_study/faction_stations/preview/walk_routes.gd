extends RefCounted
## Invisible preview-only walk solids fit the signed station dimensions. All visible surfaces remain real Sculta geometry.
static func beam(f:Node3D,a:Vector3,b:Vector3,width:float,h:float,below:float=0.)->void:
	var v=b-a;var length=v.length()
	if length<.001:return
	var zaxis:=v.normalized();var xaxis:=Vector3.UP.cross(zaxis).normalized();var yaxis:=zaxis.cross(xaxis).normalized()
	var col:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(width,h,length+.012);col.shape=sh
	var body:=StaticBody3D.new();body.collision_layer=4;body.collision_mask=1;body.transform=Transform3D(Basis(xaxis,yaxis,zaxis),(a+b)*.5+yaxis*below);f.add_child(body);body.add_child(col)
static func strip(f:Node3D,a:Vector3,b:Vector3,w:float,guard:bool=true)->void:
	beam(f,a,b,w,.16,-.08)
	if not guard:return
	var normal=Vector3.UP.cross((b-a).normalized()).normalized()
	for side in [-1,1]:
		var edge:Vector3=normal*(w*.5+.02)*side+Vector3.UP*1.35
		beam(f,a+edge,b+edge,.08,2.7)
static func seamless_floor(f:Node3D,a:Vector3,b:Vector3,w:float)->void:
	var side:=Vector3.UP.cross((b-a).normalized()).normalized()*w*.5
	var pts:=PackedVector3Array([a-side,b-side,b+side,a-side,b+side,a+side])
	var mesh:=ConcavePolygonShape3D.new();mesh.backface_collision=true;mesh.set_faces(pts)
	var col:=CollisionShape3D.new();col.shape=mesh;var body:=StaticBody3D.new();body.collision_layer=4;body.collision_mask=1;f.add_child(body);body.add_child(col)
static func std(f:Node3D)->void:
	preload("res://platform_props.gd").add(f,OS.get_environment("FACTION"))
	f.wall(Vector3(0,-.17,-1.8),Vector3(10.2,.34,11.9))
	f.wall(Vector3(-5.09,1.58,-1.8),Vector3(.1,3.2,11.9))
	for x in [-3.02,3.02]:
		f.wall(Vector3(x,1.58,-7.72),Vector3(4.,3.2,.10))
		f.wall(Vector3(x*1.19,1.58,4.05),Vector3(2.84,3.2,.10))
	strip(f,Vector3(0,0,4.),Vector3(0,-6.4,16.),4.23)
	f.wall(Vector3(0,-6.49,20.72),Vector3(28.7,.18,11.21))
	f.wall(Vector3(0,-6.49,48.48),Vector3(28.7,.18,11.47))
	for z in [26.26,42.70]:f.wall(Vector3(0,-5.80,z),Vector3(28.71,1.1,.07))
	for x in [-8.32,8.32]:f.wall(Vector3(x,-4.65,14.95),Vector3(12.23,3.5,.1))
	f.wall(Vector3(0,-4.65,54.1),Vector3(28.7,3.5,.1))
	for sign_x in [-1.,1.]:
		for z in [16.2,52.4]:f.wall(Vector3(sign_x*17.53,-6.485,z),Vector3(6.39,.17,3.52))
		for z in [22.,46.95]:f.wall(Vector3(sign_x*14.37,-4.9,z),Vector3(.1,3.,8.15))
	# Blind rear access pocket ends beyond the viewpoint of a civilian; the elbow is open across the full width.
	strip(f,Vector3(0,0.,-7.66),Vector3(0,0.,-9.62),2.,false)
	f.wall(Vector3(2.24,-.085,-9.60),Vector3(6.53,.17,2.03))
	f.wall(Vector3(2.27,1.32,-10.65),Vector3(6.60,2.65,.08))
	f.wall(Vector3(-1.04,1.32,-8.70),Vector3(.08,2.65,1.95))
	f.wall(Vector3(2.81,1.32,-8.56),Vector3(3.43,2.65,.08))
	f.wall(Vector3(4.55,1.32,-9.59),Vector3(.09,2.65,2.1))
	# A footbridge up and down OVER the tracks; gap around the landing and ramp mouths is left open.
	seamless_floor(f,Vector3(7,-6.4,23.38),Vector3(12.09,-2.22,23.38),2.52)
	seamless_floor(f,Vector3(12.09,-2.22,23.49),Vector3(14.20,-2.22,23.49),2.74)
	strip(f,Vector3(13.12,-2.22,24.65),Vector3(13.12,-2.22,44.35),2.52)
	seamless_floor(f,Vector3(12.09,-2.22,45.55),Vector3(14.20,-2.22,45.55),2.74)
	seamless_floor(f,Vector3(12.09,-2.22,45.62),Vector3(7,-6.4,45.62),2.52)
	f.wall(Vector3(20.04,-6.4+3.29,14.62),Vector3(2.98,1.22,.34))
	# Paid gallery in a U. Three floor solids overlap only inside platform landing or elbow, no clipping colliders.
	f.wall(Vector3(20,-6.48,13.07),Vector3(2.72,.16,9.0));f.wall(Vector3(30,-6.48,10),Vector3(22.72,.16,2.72));f.wall(Vector3(40,-6.48,13.07),Vector3(2.72,.16,9.0))
	f.wall(Vector3(30,-5.05,8.60),Vector3(22.78,2.7,.08));f.wall(Vector3(30,-5.05,11.40),Vector3(17.2,2.7,.08))
	for x in [18.60,41.40]:f.wall(Vector3(x,-5.05,11.67),Vector3(.08,2.7,6.12))
	for x in [21.40,38.60]:f.wall(Vector3(x,-5.05,13.81),Vector3(.08,2.7,4.86))
