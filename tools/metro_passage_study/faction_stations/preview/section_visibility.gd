extends RefCounted
## Conservative portal tests only. No guessed distance cutoffs, target-dependent walls or hidden collision bodies.
## A plane rectangle is padded. Culling is allowed only if its four corners are ALL outside the same frustum plane.
## Adjacent structural walls/jambs stay visible in the annex; the main vestibule provides its west wall.
const UPPER:=["entry","city","facilities"]
const BELOW:=["platform","bridge","interchange","galleryjoint"]
var memo_pos:=Vector3.INF;var memo_dir:=Vector3.ZERO;var previous:Dictionary={};var hidden:PackedStringArray=[]
static func zportal(z:float,x1:float,x2:float,y1:float,y2:float)->Array:
	return [Vector3(x1,y1,z),Vector3(x2,y1,z),Vector3(x1,y2,z),Vector3(x2,y2,z)]
static func xportal(x:float,z1:float,z2:float,y1:float,y2:float)->Array:
	return [Vector3(x,y1,z1),Vector3(x,y1,z2),Vector3(x,y2,z1),Vector3(x,y2,z2)]
static func in_view(planes:Array[Plane],corners:Array)->bool:
	for pl in planes:
		var out:=true
		for p:Vector3 in corners:
			if pl.distance_to(p)<=.07:out=false;break
		if out:return false
	return true
static func inside(v:Vector3,a:Vector3,b:Vector3)->bool:return v.x>a.x and v.x<b.x and v.y>a.y and v.y<b.y and v.z>a.z and v.z<b.z
func update(cam:Camera3D,f:Node3D,mode:=true,force:=false)->void:
	var v:=cam.global_position;var dir:Vector3=-cam.global_basis.z
	if mode and not force and memo_pos.is_finite() and memo_pos.distance_squared_to(v)<.001 and memo_dir.dot(dir)>.99999:return
	memo_pos=v;memo_dir=dir;var hide:Dictionary={}
	if mode:
		var planes:=cam.get_frustum()
		var below_portal:=zportal(4.0,-2.61,2.61,-.46,4.30)
		var upper_portal:=zportal(16.0,-2.66,2.66,-6.84,-2.10)
		var street_portal:=zportal(-7.65,-1.47,1.47,-.28,2.86)
		var near_public=inside(v,Vector3(-5.0,-.1,-7.40),Vector3(10.90,3.54,3.62))
		var inside_annex=inside(v,Vector3(5.29,-.10,-7.40),Vector3(10.90,2.91,3.74))
		if near_public or inside_annex:
			if not in_view(planes,below_portal):
				for k in BELOW+["shaft"]:hide[k]=1
			if not in_view(planes,street_portal):hide["city"]=1
			if inside_annex:
				var zc:float=-4.35 if v.z< -1.34 else .95
				if not in_view(planes,xportal(5.05,zc-.84,zc+.84,-.25,2.50)):
					for k in BELOW+["city","shaft"]:hide[k]=1
		# From downstream of the shaft, the upper station has only the stairwell mouth as a line of sight.
		if v.z>16.62 and v.y< -2.80 and not in_view(planes,upper_portal):
			for k in UPPER+["shaft","leaves"]:hide[k]=1
		# From inside the U central corridor each exit lies beyond a 90° turn at one end.
		# The surrounding landing walls overlap +/-20 cm; keep both adjacent chunks while crossing a threshold.
		if inside(v,Vector3(21.83,-6.28,8.75),Vector3(38.18,-3.92,11.24)):
			if not in_view(planes,xportal(21.40,8.23,11.79,-6.84,-3.15)) and not in_view(planes,xportal(38.60,8.23,11.79,-6.84,-3.15)):
				for k in UPPER+["shaft","platform","bridge","leaves"]:hide[k]=1
	if hide==previous and not force:return
	previous=hide;hidden=PackedStringArray(hide.keys())
	for id in f.visuals:f.visuals[id].visible=not hide.has(id)
	for d in f.doors.values():d.visible=not hide.has("leaves")
