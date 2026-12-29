extends RefCounted
## Model meshes with rounded bevel rings and lathed profiles. No primitive
## Mesh resources: contact surfaces, chamfers, taper and UVs are authored.
static func tray(w:float,d:float,h:float,bevel:float)->ArrayMesh:
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings=[]
	var radius=minf(bevel,minf(w,d)*.22)
	for lev in 4:
		var y=[0.,minf(bevel,h*.3),h-minf(bevel,h*.3),h][lev]
		var inset=radius*.35 if lev in [0,3] else 0.
		var pts=[]
		for c in 4:
			var center=Vector2((w*.5-radius-inset)*(1 if c in [0,3] else -1),(d*.5-radius-inset)*(1 if c in [0,1] else -1))
			var first=[0.,PI*.5,PI,PI*1.5][c]
			for i in 5:
				var p=center+Vector2.from_angle(first+PI*.5*i/4.)*radius
				pts.append(Vector3(p.x,y,p.y))
		rings.append(pts)
	for k in range(3):
		for i in rings[k].size():
			var j=(i+1)%rings[k].size()
			_tri(st,rings[k][i],rings[k+1][i],rings[k][j],w,d)
			_tri(st,rings[k][j],rings[k+1][i],rings[k+1][j],w,d)
	for i in rings[3].size():
		var j=(i+1)%rings[3].size()
		_tri(st,Vector3(0,h,0),rings[3][i],rings[3][j],w,d)
		_tri(st,Vector3.ZERO,rings[0][j],rings[0][i],w,d)
	st.generate_normals();return st.commit()
static func lathe(profile:Array,segments:int=24)->ArrayMesh:
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(profile.size()-1):
		for i in segments:
			var a=TAU*i/float(segments);var b=TAU*(i+1)/float(segments)
			var r0=float(profile[row][0]);var h0=float(profile[row][1])
			var r1=float(profile[row+1][0]);var h1=float(profile[row+1][1])
			var p=Vector3(cos(a)*r0,h0,sin(a)*r0);var q=Vector3(cos(b)*r0,h0,sin(b)*r0)
			var r=Vector3(cos(a)*r1,h1,sin(a)*r1);var s=Vector3(cos(b)*r1,h1,sin(b)*r1)
			_tri(st,p,r,q,1.,1.);_tri(st,q,r,s,1.,1.)
	st.generate_normals();return st.commit()
static func ink(path:Array,width:float,y:float)->ArrayMesh:
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(path.size()-1):
		var a:Vector3=path[i];var b:Vector3=path[i+1]
		var d=Vector2(b.x-a.x,b.z-a.z)
		if d.length()<.00001:continue
		d=d.normalized().orthogonal()*width*.5
		var off=Vector3(d.x,0,d.y)
		a.y=y;b.y=y
		_tri(st,a-off,a+off,b+off,1.,1.);_tri(st,a-off,b+off,b-off,1.,1.)
	st.generate_normals();return st.commit()
static func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,w:float,d:float)->void:
	for v in [a,b,c]:
		st.set_uv(Vector2(v.x/w+.5,v.z/d+.5));st.add_vertex(v)
static func material(color:Color,rough:=.65,metal:=0.,texture:="")->StandardMaterial3D:
	var m=StandardMaterial3D.new();m.albedo_color=color;m.roughness=rough;m.metallic=metal
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if texture!="" and ResourceLoader.exists(texture):
		m.albedo_texture=load(texture);m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m

