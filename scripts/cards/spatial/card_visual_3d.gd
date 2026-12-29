extends Node3D
## Physical poker-sized card, measured in local widths; y=0 rests on the table.
## Mesh reused by displayed face, materials and one compressed print atlas reused by every card.
const ATLAS = preload("res://assets/cards/spatial/playing_cards.jpg")
const BACK := 52
const CORNERS := 4
static var _cache: Dictionary = {}
static var _print: StandardMaterial3D
static var _edge: StandardMaterial3D
static var _selected: StandardMaterial3D
var card_id: int = -1
var display_id: int = -1
var down: bool = true
var _face: MeshInstance3D
var is_highlighted := false

static func make(id: int, display: int, face_down: bool) -> Node3D:
	var result := new()
	result.bind(id,display,face_down)
	return result

static func warm() -> void:
	# Call in the host preloading phase; no first-use mesh building during the shift.
	_init_materials()
	for i in range(53):
		_mesh(i)

func bind(id: int, display: int, face_down: bool) -> void:
	card_id=id
	display_id=display
	down=face_down or display<0 or id<0
	if not is_instance_valid(_face):
		_face=MeshInstance3D.new()
		_face.name="Printed card"
		_face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(_face)
	_face.mesh = _mesh(BACK if down else posmod(display,52))
	highlight(is_highlighted)

func highlight(value:bool) -> void:
	is_highlighted=value
	if is_instance_valid(_face):
		# Subtle dark gold bevel only; never hide a printed face.
		_face.set_surface_override_material(1,_selected if value else null)

static func _init_materials() -> void:
	if _print != null: return
	_print=StandardMaterial3D.new()
	_print.albedo_texture=ATLAS
	_print.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_print.roughness=.76
	_print.metallic=0
	_edge=StandardMaterial3D.new()
	_edge.albedo_color=Color("#dac8a6")
	_edge.roughness=.93
	_selected=StandardMaterial3D.new()
	_selected.albedo_color=Color("#dca545")
	_selected.roughness=.62
	_selected.emission_enabled=true
	_selected.emission=Color("#b37827")
	_selected.emission_energy_multiplier=.45

static func _ring(inset:float,y:float) -> PackedVector3Array:
	var points:=PackedVector3Array()
	var r:=.057-inset
	var hubs:=[Vector2(.443,-.643),Vector2(.443,.643),Vector2(-.443,.643),Vector2(-.443,-.643)]
	for k in range(4):
		for step in range(CORNERS+1):
			var a:float=(-90.0+k*90.0+step*90.0/CORNERS)*PI/180.
			points.append(Vector3(hubs[k].x+cos(a)*r,y,hubs[k].y+sin(a)*r))
	return points

static func _uv(p:Vector3,face:int,reverse:bool) -> Vector2:
	# Texture top corresponds to far edge (-Z); bottom is near player (+Z).
	var uv:=Vector2(p.x+.5,(p.z+.7)/1.4)
	if reverse:uv.x=1.-uv.x
	return (Vector2((face%8)*192,(face/8)*256)+Vector2(6,6)+uv*Vector2(180,244))/2048.

static func _triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,normal:Vector3,face:int=-1,reverse:bool=false) -> void:
	for p in [a,b,c]:
		st.set_normal(normal)
		st.set_uv(_uv(p,face,reverse) if face>=0 else Vector2.ZERO)
		st.add_vertex(p)

static func _mesh(face:int) -> ArrayMesh:
	_init_materials()
	if _cache.has(face):return _cache[face]
	var mesh:=ArrayMesh.new()
	var upper:=_ring(.002,.012)
	var outer_u:=_ring(0,.010)
	var outer_l:=_ring(0,.002)
	var lower:=_ring(.002,0.)
	var n:=upper.size()
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n):
		var j:=(i+1)%n
		_triangle(st,Vector3(0,.012,0),upper[i],upper[j],Vector3.UP,face)
		_triangle(st,Vector3.ZERO,lower[j],lower[i],Vector3.DOWN,BACK,true)
	st.index()
	st.commit(mesh)
	mesh.surface_set_material(0,_print)
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:=[upper,outer_u,outer_l,lower]
	for k in range(3):
		for i in range(n):
			var j:=(i+1)%n
			var a:Vector3=rings[k][i]
			var b:Vector3=rings[k][j]
			var c:Vector3=rings[k+1][j]
			var d:Vector3=rings[k+1][i]
			var normal:Vector3=(c-a).cross(b-a).normalized()
			_triangle(st,a,b,c,normal)
			_triangle(st,a,c,d,normal)
	st.index()
	st.commit(mesh)
	mesh.surface_set_material(1,_edge)
	_cache[face]=mesh
	return mesh
