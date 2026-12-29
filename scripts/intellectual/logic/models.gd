extends RefCounted
## Miniature furniture-grade game pieces. A model merges authored bevelled
## meshes into a few material surfaces; no collision/physics or per-frame nodes.
const Craft=preload("res://scripts/intellectual/logic/craft.gd")
static func _mat(color:String,rough:=.46,metal:=0.)->StandardMaterial3D:
	return Craft.material(Color(color),rough,metal)
static func _plate(parts:Array,pos:Vector3,w:float,d:float,h:float,bev:float,mat:Material,rot:=Basis.IDENTITY)->void:
	parts.append({"mesh":Craft.tray(w,d,h,bev),"transform":Transform3D(rot,pos),"mat":mat})
static func _lathe(parts:Array,pos:Vector3,profile:Array,mat:Material,rot:=Basis.IDENTITY)->void:
	parts.append({"mesh":Craft.lathe(profile,20),"transform":Transform3D(rot,pos),"mat":mat})
static func _scaled_profile(profile:Array,scale:float)->Array:
	var p=[]
	for row in profile:p.append([float(row[0])*scale,float(row[1])*scale])
	return p
static func _merge(parts:Array)->ArrayMesh:
	# Concatenate authored submeshes by shared material so draw calls do not
	# grow with screws, wheels or tiny crests. Preserve explicit normals.
	var buckets={}
	for part in parts:
		var material:Material=part.mat
		var key=material.get_instance_id()
		if not buckets.has(key):buckets[key]={"material":material,"vertices":PackedVector3Array(),"normals":PackedVector3Array(),"uv":PackedVector2Array()}
		var b:Dictionary=buckets[key];var t:Transform3D=part.transform
		for surface in part.mesh.get_surface_count():
			var arr:Array=part.mesh.surface_get_arrays(surface)
			var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
			var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
			for i in verts.size():
				b.vertices.append(t*verts[i]);b.normals.append((t.basis*normals[i]).normalized());b.uv.append(uv[i])
		buckets[key]=b
	var out=ArrayMesh.new()
	for b in buckets.values():
		var arr=[];arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX]=b.vertices;arr[Mesh.ARRAY_NORMAL]=b.normals;arr[Mesh.ARRAY_TEX_UV]=b.uv
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr);out.surface_set_material(out.get_surface_count()-1,b.material)
	return out
static func robot(cell:float,color:String)->ArrayMesh:
	var parts=[]
	var enamel=_mat(color,.36,.19)
	var rubber=_mat("#282a2b",.85)
	var chrome=_mat("#adb3ae",.30,.72)
	var black=_mat("#263334",.42,.25)
	var lamp=_mat("#e6d9af",.36)
	var step=cell
	# Molded base, bevels, battery shell and top panel, all physically
	# smaller than a cell; wheels overhang only their own chassis.
	_plate(parts,Vector3(0,.085,0)*step,.42*step,.59*step,.22*step,.042*step,enamel)
	_plate(parts,Vector3(0,.055,0)*step,.39*step,.55*step,.06*step,.014*step,black)
	_plate(parts,Vector3(0,.305,.025)*step,.34*step,.39*step,.12*step,.024*step,enamel)
	var wheel=_scaled_profile([[0,0],[.095,0],[.123,.023],[.123,.081],[.097,.105],[0,.105]],step)
	var hub=_scaled_profile([[0,0],[.067,0],[.07,.008],[.05,.018],[0,.018]],step)
	for sign in [-1,1]:
		var rot=Basis(Vector3.FORWARD,-sign*PI*.5)
		for z in [-.185,.185]:
			var p=Vector3(sign*.30,.124,z)*step
			_lathe(parts,p,wheel,rubber,rot)
			_lathe(parts,p+Vector3(sign*.008*step,0,0),hub,chrome,Basis(Vector3.FORWARD,sign*PI*.5))
	# Distinct front optical sensor, grill, and two pale indicator lenses.
	_plate(parts,Vector3(0,.277,-.263)*step,.28*step,.075*step,.055*step,.012*step,black)
	for x in [-.082,.082]:
		_lathe(parts,Vector3(x,.332,-.258)*step,_scaled_profile([[0,0],[.031,0],[.035,.035],[.020,.046],[0,.046]],step),lamp)
	_plate(parts,Vector3(0,.425,.025)*step,.25*step,.19*step,.015*step,.012*step,chrome)
	return _merge(parts)
static func icon(category:int)->ArrayMesh:
	var parts=[]
	var bronze=_mat("#8c6841",.45,.38)
	var steel=_mat("#b2b7af",.40,.57)
	var ink=_mat("#394145",.62,.12)
	var ivory=_mat("#e2cc9c",.62)
	var brown=_mat("#977b53",.70)
	var amber=_mat("#af6944",.45,.08)
	match category:
		0:
			# Beaver head miniature in relief: rounded head, muzzle, two ears.
			_lathe(parts,Vector3(0,0,-.045),[[0,0],[.23,0],[.33,.07],[.33,.18],[.24,.32],[.1,.37],[0,.37]],brown)
			for x in [-.26,.26]:
				_lathe(parts,Vector3(x,.04,-.25),[[0,0],[.105,0],[.115,.08],[.055,.19],[0,.2]],brown)
				_lathe(parts,Vector3(x,.20,-.25),[[0,0],[.065,0],[.04,.025],[0,.025]],ivory)
			_lathe(parts,Vector3(0,.10,.225),[[0,0],[.18,0],[.19,.08],[.17,.17],[0,.17]],ivory)
			_lathe(parts,Vector3(0,.27,.325),[[0,0],[.075,0],[.056,.045],[0,.045]],ink)
		1:
			# Heraldic plaque with raised edge, field, and riveted central bar.
			_plate(parts,Vector3.ZERO,.72,.84,.12,.10,bronze)
			_plate(parts,Vector3(0,.12,0),.57,.69,.07,.07,ink)
			for x in [-.17,.17]:_plate(parts,Vector3(x,.19,0),.085,.47,.045,.02,ivory,Basis(Vector3.UP,PI*.21))
			_lathe(parts,Vector3(0,.235,0),[[0,0],[.10,0],[.11,.055],[0,.055]],bronze)
		2:
			# Miniature trade tool: rounded timber handle and forged hammer head.
			_plate(parts,Vector3(0,.02,.08),.18,.66,.15,.043,brown,Basis(Vector3.UP,-.22))
			_plate(parts,Vector3(-.05,.08,-.225),.72,.24,.21,.045,steel,Basis(Vector3.UP,-.22))
			_plate(parts,Vector3(.28,.11,-.29),.13,.26,.132,.025,ink)
		3:
			# Glazed cup with a genuinely hollow inner wall and tiny ring handle.
			_lathe(parts,Vector3(-.085,0,0),[[0,0],[.27,0],[.29,.07],[.28,.31],[.26,.35],[.21,.35],[.21,.07],[0,.07]],ivory)
			_lathe(parts,Vector3(-.085,.17,0),[[0,0],[.209,0],[.209,.012],[0,.012]],amber)
			_lathe(parts,Vector3(.23,.18,0),[[.10,0],[.19,0],[.19,.07],[.10,.07],[.10,0]],ivory,Basis(Vector3.RIGHT,PI*.5))
		4:
			# Embossed animal paw on a small wooden medallion.
			_lathe(parts,Vector3.ZERO,[[0,0],[.36,0],[.39,.06],[.35,.10],[0,.10]],bronze)
			_lathe(parts,Vector3(0,.10,.12),[[0,0],[.16,0],[.18,.08],[.15,.12],[0,.12]],ink)
			for x in [-.18,-.06,.06,.18]:
				_lathe(parts,Vector3(x,.10,-.13-absf(x)*.25),[[0,0],[.075,0],[.08,.08],[.05,.115],[0,.115]],ink)
	return _merge(parts)

