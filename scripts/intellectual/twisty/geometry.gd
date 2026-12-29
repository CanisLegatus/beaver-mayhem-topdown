extends RefCounted
## Convex cut solids built from intersections of planes. Ghost uses genuinely
## oblique outer planes and orthogonal internal cuts; no textured fake pieces.
static func material(color:Color,metallic:=0.,rough:=.46)->StandardMaterial3D:
	var m=StandardMaterial3D.new();m.albedo_color=color;m.metallic=metallic;m.roughness=rough
	return m
static var _plastic:StandardMaterial3D
static func plastic()->StandardMaterial3D:
	if _plastic!=null:return _plastic
	var img:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	var noise:=FastNoiseLite.new();noise.seed=44581;noise.frequency=.125;noise.fractal_octaves=2
	for y in 64:
		for x in 64:
			var r:=.40+noise.get_noise_2d(x,y)*.035
			img.set_pixel(x,y,Color(r,r,r,1.))
	img.generate_mipmaps()
	_plastic=material(Color.WHITE,0.,1.);_plastic.vertex_color_use_as_albedo=true
	_plastic.roughness_texture=ImageTexture.create_from_image(img)
	_plastic.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	_plastic.metallic_specular=.48
	_plastic.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return _plastic

static func _vertex(st:SurfaceTool,p:Vector3,n:Vector3,c:Color)->void:
	var an:=n.abs();var uv:Vector2
	if an.x>=an.y and an.x>=an.z:uv=Vector2(p.z,p.y)
	elif an.y>=an.z:uv=Vector2(p.x,p.z)
	else:uv=Vector2(p.x,p.y)
	st.set_uv(uv*1.35);st.set_normal(n);st.set_color(c);st.add_vertex(p)

static func _ordered(pts:Array,normal:Vector3)->Array:
	var center:=Vector3.ZERO
	for p in pts:center+=p
	center/=maxi(1,pts.size())
	var u:Vector3=(pts[0]-center).normalized();var v:=normal.cross(u)
	var result=pts.duplicate()
	result.sort_custom(func(a,b):return atan2((a-center).dot(v),(a-center).dot(u))<atan2((b-center).dot(v),(b-center).dot(u)))
	return result

static func _connect(st:SurfaceTool,outer:Array,inner:Array,normal:Vector3,color:Color,normals:bool=true)->void:
	# Two coplanar/slope polygon rings. Use actual cross product normals;
	# smooth the edge normals across a radius instead of painting a glow.
	for i in outer.size():
		var j:=(i+1)%outer.size()
		var a:Vector3=outer[i];var b:Vector3=outer[j];var c:Vector3=inner[j];var d:Vector3=inner[i]
		var n:Vector3=(b-a).cross(c-a).normalized()
		if n.dot(normal)<0.:n=-n
		if n.length_squared()<.01:n=normal
		var m:=n.lerp(normal,.38).normalized() if normals else n
		for tri in [[a,c,b],[a,d,c]]:
			var tn:Vector3=(tri[1]-tri[0]).cross(tri[2]-tri[0])
			if tn.dot(m)>0.:tri.reverse()
			for v in tri:_vertex(st,v,m,color)

static func _tile(st:SurfaceTool,polygon:Array,normal:Vector3,color:Color,depth:=.014,inset:=.90)->void:
	if polygon.size()<3:return
	var pts:=_ordered(polygon,normal);var center:=Vector3.ZERO
	for p in pts:center+=p
	center/=pts.size()
	var rounded:Array=[]
	for i in pts.size():
		var v:Vector3=center+(pts[i]-center)*inset
		var p:Vector3=center+(pts[posmod(i-1,pts.size())]-center)*inset
		var n:Vector3=center+(pts[(i+1)%pts.size()]-center)*inset
		# Rounded corner (quadratic arc) with true changing contour.
		var r:=minf(.065,minf(v.distance_to(p),v.distance_to(n))*.19)
		var a:=v+(p-v).normalized()*r;var b:=v+(n-v).normalized()*r
		for j in 6:
			var t:=float(j)/5.
			rounded.append(a*(1.-t)*(1.-t)+v*2.*t*(1.-t)+b*t*t)
	var base:=rounded.map(func(p):return p+normal*.001)
	var shoulder:=rounded.map(func(p):return center+(p-center)*.992+normal*depth*.55)
	var top:=rounded.map(func(p):return center+(p-center)*.974+normal*depth)
	_connect(st,base,shoulder,normal,color.darkened(.13))
	_connect(st,shoulder,top,normal,color.darkened(.035))
	_add_face(st,top,normal,color)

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
			_vertex(st,pt,normal,color)
static func solid(planes:Array,offset:Vector3,colors:Array,gap:=.985,soft:=false)->ArrayMesh:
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
		if soft and face.size()>=3:
			var ordered:=_ordered(face,p.normal);var fc:=Vector3.ZERO
			for v in ordered:fc+=v
			fc/=ordered.size()
			var edge:=ordered.map(func(v):return (center-offset)+(v-(center-offset))*.988)
			var plate:=ordered.map(func(v):return fc+(v-fc)*.955)
			_connect(st,edge,plate,p.normal,colors[i].darkened(.035))
			_add_face(st,plate,p.normal,colors[i])
		else:_add_face(st,face,p.normal,colors[i])
	st.set_material(plastic());return st.commit()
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
			colors.append(Color("#2e3439"))
	if ghost:
		var rot:=Basis.from_euler(Vector3(.24,.17,-.28))
		var shifted:=Vector3(.07,-.04,.03)
		for ax in 3:
			for sg in [-1,1]:
				var normal:Vector3=rot[ax]*sg
				planes.append(Plane(normal,1.31+normal.dot(shifted)));colors.append(Color("#9d9a8f").lightened(float(posmod(int(home[0])*13+int(home[1])*7+int(home[2])*3,7))*.004))
	else:
		# Small bevels on coloured plastic corners; no plain box prims.
		for a in 3:
			for b in range(a+1,3):
				for sa in [-1,1]:
					for sb in [-1,1]:
						var normal:=Vector3.ZERO;normal[a]=sa;normal[b]=sb;normal=normal.normalized()
						planes.append(Plane(normal,center.dot(normal)+.671))
						colors.append(Color("#222627"))
	var mesh:=solid(planes,center,colors,.978 if ghost else .965,ghost)
	if ghost:return mesh
	# All sticker geometry is combined into the same opaque plastic material;
	# no node or texture per sticker. The rounded inset is a genuine raised
	# surface over the bevelled body.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(mesh,0,Transform3D.IDENTITY)
	for ax in 3:
		for sg in [-1,1]:
			if home[ax]!=sg*(n-1):continue
			var normal:=Vector3.ZERO;normal[ax]=sg
			var u:=Vector3.ZERO;u[(ax+1)%3]=1
			var v:=normal.cross(u)
			var points:Array=[]
			for a in [-1,1]:
				for b in [-1,1]:points.append(normal*.4825+u*.44*a+v*.44*b)
			_tile(st,points,normal,stickers[ax*2+(1 if sg>0 else 0)],.015,.97)
	st.set_material(plastic());return st.commit()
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
	var top_face=poly.map(func(p):return p+Vector3.UP*y1)
	var bottom_face=poly.map(func(p):return p+Vector3.UP*y0)
	_add_face(st,top_face,Vector3.UP,Color("#303539"))
	_add_face(st,bottom_face,Vector3.DOWN,Color("#303539"))
	if is_top:_tile(st,top_face,Vector3.UP,top,.013,.93)
	else:_tile(st,bottom_face,Vector3.DOWN,bottom,.013,.93)
	for i in poly.size():
		var a:Vector3=poly[i];var b:Vector3=poly[(i+1)%poly.size()]
		var mid:Vector3=(a+b)*.5
		var edge:=b-a
		var normal:=Vector3(edge.z,0,-edge.x).normalized()
		if normal.dot(mid-center)<0.:normal=-normal
		var color:Color=Color("#292d2e") if i==0 or i==poly.size()-1 else [Color("#da493b"),Color("#2572b8"),Color("#ef9638"),Color("#239255")][posmod(roundi(atan2(normal.z,normal.x)/(PI/2.)),4)]
		var face=[a+Vector3.UP*y0,b+Vector3.UP*y0,b+Vector3.UP*y1,a+Vector3.UP*y1]
		_add_face(st,face,normal,Color("#303539"))
		if i!=0 and i!=poly.size()-1:_tile(st,face,normal,color,.013,.93)
	st.set_material(plastic());return st.commit()


static func square_middle(half:int)->Mesh:
	var planes:Array=[Plane(Vector3.RIGHT,1.),Plane(Vector3.LEFT,1.),Plane(Vector3.FORWARD,1.),Plane(Vector3.BACK,1.),Plane(Vector3.UP,.065),Plane(Vector3.DOWN,.065)]
	var cut:=Vector3(cos(PI/12.),0,sin(PI/12.))
	planes.append(Plane(cut*(-1 if half==0 else 1),0.))
	var colors=[]
	for i in planes.size():colors.append(Color("#3a4045") if i!=6 else Color("#222629"))
	return solid(planes,Vector3.ZERO,colors,.978)


static func hardware_box(size:Vector3,radius:float,color:Color)->ArrayMesh:
	var planes=[];var colors=[];var half:=size*.5
	for a in 3:
		for sg in [-1,1]:
			var normal:=Vector3.ZERO;normal[a]=sg
			planes.append(Plane(normal,half[a]));colors.append(color)
	for a in 3:
		for b in range(a+1,3):
			for sa in [-1,1]:
				for sb in [-1,1]:
					var normal:=Vector3.ZERO;normal[a]=sa;normal[b]=sb;normal=normal.normalized()
					planes.append(Plane(normal,(half[a]+half[b]-radius)*.70710678));colors.append(color.lightened(.045))
	return solid(planes,Vector3.ZERO,colors,1.)
