extends RefCounted
## Convex cut solids built from intersections of planes. Ghost uses genuinely
## oblique outer planes and orthogonal internal cuts; no textured fake pieces.
static func material(color:Color,metallic:=0.,rough:=.46)->StandardMaterial3D:
	var m=StandardMaterial3D.new();m.albedo_color=color;m.metallic=metallic;m.roughness=rough
	return m
static func _add_face(st:SurfaceTool,pts:Array,normal:Vector3,color:Color)->void:
	if pts.size()<3:return
	var center:=Vector3.ZERO
	for p in pts:center+=p
	center/=pts.size()
	var u:Vector3=(pts[0]-center).normalized();var v:=normal.cross(u)
	pts.sort_custom(func(a,b):return atan2((a-center).dot(v),(a-center).dot(u))<atan2((b-center).dot(v),(b-center).dot(u)))
	for i in range(1,pts.size()-1):
		# Godot uses clockwise winding viewed from the front.
		for pt in [pts[0],pts[i+1],pts[i]]:
			st.set_normal(normal);st.set_color(color);st.add_vertex(pt)
static func solid(planes:Array,offset:Vector3,colors:Array,gap:=.985)->ArrayMesh:
	var points=[]
	for i in planes.size():
		for j in range(i+1,planes.size()):
			for k in range(j+1,planes.size()):
				var a:Plane=planes[i];var b:Plane=planes[j];var c:Plane=planes[k]
				var v=a.intersect_3(b,c)
				if v==null:continue
				var valid:=true
				for p:Plane in planes:
					if p.distance_to(v)>.0004:valid=false;break
				if valid and not points.any(func(o):return o.distance_to(v)<.0003):points.append(v)
	if points.size()<4:return ArrayMesh.new()
	var center:=Vector3.ZERO
	for p in points:center+=p
	center/=points.size()
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in planes.size():
		var p:Plane=planes[i];var face=[]
		for v in points:
			if absf(p.distance_to(v))<.0005:face.append(center+(v-center)*gap-offset)
		_add_face(st,face,p.normal,colors[i])
	var m=material(Color.WHITE);m.vertex_color_use_as_albedo=true
	st.set_material(m);return st.commit()
static func cubie(home:Array,n:int,ghost:=false)->ArrayMesh:
	var center:=Vector3(float(home[0]),float(home[1]),float(home[2]))*.5
	var planes=[];var colors=[]
	var stickers=[Color("#ef4136"),Color("#e68a25"),Color("#f7d631"),Color("#f8f6df"),Color("#2674c6"),Color("#299552")]
	for ax in 3:
		for sg in [-1,1]:
			var normal:=Vector3.ZERO;normal[ax]=sg
			var outside:bool=home[ax]==sg*(n-1)
			var bound:=center.dot(normal)+(.5 if not ghost or not outside else 1.65)
			planes.append(Plane(normal,bound))
			colors.append(stickers[ax*2+(1 if sg>0 else 0)] if outside and not ghost else Color("#242728"))
	if ghost:
		var rot:=Basis.from_euler(Vector3(.24,.17,-.28))
		var shifted:=Vector3(.07,-.04,.03)
		for ax in 3:
			for sg in [-1,1]:
				var normal:Vector3=rot[ax]*sg
				planes.append(Plane(normal,1.31+normal.dot(shifted)));colors.append(Color("#bdb9ac"))
	else:
		# Small bevels on coloured plastic corners; no plain box prims.
		for a in 3:
			for b in range(a+1,3):
				for sa in [-1,1]:
					for sb in [-1,1]:
						var normal:=Vector3.ZERO;normal[a]=sa;normal[b]=sb;normal=normal.normalized()
						planes.append(Plane(normal,center.dot(normal)+.671))
						colors.append(Color("#222627"))
	return solid(planes,center,colors,.978 if ghost else .965)
static func wedge(units:int,is_top:bool,home_angle:float)->ArrayMesh:
	# Two arc boundaries cut an original square. A corner consists of two
	# angular segments, an edge one. The perimeter hits the square's edges.
	var rad:=PI/6.;var begin:=home_angle;var end:=begin+units*rad
	var points:Array=[Vector3.ZERO]
	# Only actual polygon corners and boundary intersections. Sampling
	# points along a straight edge produced artificial strips in lighting.
	var angles=[begin]
	for i in range(-8,9):
		var a:=PI*.25+float(i)*PI*.5
		if a>begin+.0001 and a<end-.0001:angles.append(a)
	angles.append(end);angles.sort()

	for a in angles:
		var v:=Vector2(cos(a),sin(a));v=v/maxf(absf(v.x),absf(v.y))
		points.append(Vector3(v.x,0,v.y))
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top:=Color("#eaeade") if is_top else Color("#242728")
	var bottom:=Color("#242728") if is_top else Color("#f3c629")
	var y1:=.34;var y0:=-.34
	var center:=Vector3.ZERO
	for v in points:center+=v
	center/=points.size()
	var poly=points.map(func(p):return center+(p-center)*.975)
	_add_face(st,poly.map(func(p):return p+Vector3.UP*y1),Vector3.UP,top)
	_add_face(st,poly.map(func(p):return p+Vector3.UP*y0),Vector3.DOWN,bottom)
	for i in poly.size():
		var a:Vector3=poly[i];var b:Vector3=poly[(i+1)%poly.size()]
		var mid:Vector3=(a+b)*.5
		var edge:=b-a
		var normal:=Vector3(edge.z,0,-edge.x).normalized()
		if normal.dot(mid-center)<0.:normal=-normal
		var color:Color=Color("#292d2e") if i==0 or i==poly.size()-1 else [Color("#da493b"),Color("#2572b8"),Color("#ef9638"),Color("#239255")][posmod(roundi(atan2(normal.z,normal.x)/(PI/2.)),4)]
		_add_face(st,[a+Vector3.UP*y0,b+Vector3.UP*y0,b+Vector3.UP*y1,a+Vector3.UP*y1],normal,color)
	var m=material(Color.WHITE);m.vertex_color_use_as_albedo=true;st.set_material(m);return st.commit()


static func square_middle(half:int)->Mesh:
	var planes:Array=[Plane(Vector3.RIGHT,1.),Plane(Vector3.LEFT,1.),Plane(Vector3.FORWARD,1.),Plane(Vector3.BACK,1.),Plane(Vector3.UP,.065),Plane(Vector3.DOWN,.065)]
	var cut:=Vector3(cos(PI/12.),0,sin(PI/12.))
	planes.append(Plane(cut*(-1 if half==0 else 1),0.))
	var colors=[]
	for i in planes.size():colors.append(Color("#3a4045") if i!=6 else Color("#222629"))
	return solid(planes,Vector3.ZERO,colors,.978)
