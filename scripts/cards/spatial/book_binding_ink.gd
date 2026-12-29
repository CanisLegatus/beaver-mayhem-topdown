extends Control
## One atlas per owned volume, drawn once. Lettering occupies UVs of the actual
## leather mesh surface; there are no Label3D nodes, billboard or raised title planes.
const W=1024
const H=1024
const FRONT=Rect2(4,4,504,752)
const BACK=Rect2(516,4,504,752)
const SPINE=Rect2(4,772,1016,226)
var title:String=""
var leather:=Color("#633c32")
var foil:=Color("#e0bc79")
var cover:Texture2D
var imprint:String="BEAVER MAYHEM"
func _lines(s:String,px:int,width:int)->Array:
	var out=[];var line=""
	var font=ThemeDB.fallback_font
	for word in s.split(" ",false):
		var next=line+" "+word if not line.is_empty() else word
		if font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width and not line.is_empty():
			out.append(line);line=word
		else:line=next
	if not line.is_empty():out.append(line)
	return out
func _centered(box:Rect2,s:String,px:int,y:float):
	var f=ThemeDB.fallback_font
	for line in _lines(s,px,int(box.size.x*.85)):
		while f.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>box.size.x*.90 and px>16:px-=1
		var width=f.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		draw_string(f,Vector2(box.position.x+(box.size.x-width)*.5,y),line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,foil)
		y+=px*1.22
func _draw():
	draw_rect(Rect2(0,0,W,H),leather)
	for box in [FRONT,BACK,SPINE]:
		draw_rect(box,leather)
		draw_rect(box.grow(-8),foil.darkened(.25),false,2.)
		for j in 17:
			var y=box.position.y+13+j*maxf(2.,box.size.y/20.)
			draw_line(Vector2(box.position.x+9,y),Vector2(box.end.x-9,y),Color(.15,.10,.08,.026))
	if cover!=null:
		draw_texture_rect(cover,FRONT,false)
		# SVG artwork may contain unsupported text elements on mobile. Stamp the
		# real Cyrillic title into its lower title cartouche explicitly.
		var cartouche=Rect2(FRONT.position+Vector2(36,FRONT.size.y*.76),Vector2(FRONT.size.x-72,FRONT.size.y*.17))
		draw_rect(cartouche,leather.darkened(.16));draw_rect(cartouche,foil.darkened(.24),false,1.5)
		_centered(cartouche,title,31,cartouche.position.y+36)
	else:
		_centered(FRONT,title,48,FRONT.position.y+100)
		_centered(FRONT,imprint,21,FRONT.end.y-65)
	_centered(BACK,title,34,BACK.position.y+BACK.size.y*.32)
	_centered(BACK,"BEAVER MAYHEM",24,BACK.end.y-72)
	_centered(SPINE,title,55,SPINE.position.y+100)
static func strip_labels(node:Node):
	for child in node.get_children():
		if child is Label3D:node.remove_child(child);child.free()
		else:strip_labels(child)
## mode fy/fz/ry/rz: front/back in the appropriate model plane.
## sx is old cover's rectangular spine, cy cylindrical spine's negative-X arc.
static func ink_mesh(target:MeshInstance3D,atlas:Texture2D,mode:String)->void:
	var old=target.mesh
	if old==null:return
	var result=ArrayMesh.new()
	var aabb=old.get_aabb()
	for surface in old.get_surface_count():
		var a=old.surface_get_arrays(surface)
		var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		var uv=PackedVector2Array();uv.resize(verts.size())
		for j in verts.size():
			var v=(verts[j]-aabb.position)/Vector3(maxf(.00001,aabb.size.x),maxf(.00001,aabb.size.y),maxf(.00001,aabb.size.z))
			var n=normals[j] if j<normals.size() else Vector3.ZERO
			var rect=Rect2(2,1010,2,2);var local=Vector2(.5,.5)
			match mode:
				"fy":
					if v.y>.999:rect=FRONT;local=Vector2(v.x,v.z)
				"ry":
					if v.y<.001:rect=BACK;local=Vector2(1.-v.x,v.z)
				"fz":
					if n.z>.55:rect=FRONT;local=Vector2(v.x,1.-v.y)
				"rz":
					if n.z<-.55:rect=BACK;local=Vector2(1.-v.x,1.-v.y)
				"sx":
					if n.x<-.55:rect=SPINE;local=Vector2(v.y,v.z)
				"cy":
					# Keep UV continuous around the cylindrical spine; the lettering
					# is on the outer left arc and blank leather on its inner arc.
					var angle=atan2(n.z,-n.x)
					if absf(n.y)<.55:
						rect=SPINE;local=Vector2(v.y,angle/TAU+.5)
			uv[j]=(rect.position+local*rect.size)/Vector2(W,H)
		a[Mesh.ARRAY_TEX_UV]=uv
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	target.mesh=result
	var mat=StandardMaterial3D.new();mat.albedo_texture=atlas;mat.roughness=.84
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	target.material_override=mat

