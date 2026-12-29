extends Node3D
## Board and pieces use world coordinates. Display-only boards never own rules.
signal action_requested(action:Dictionary)
signal commands_requested(actions:Array)
var _stands:Dictionary={}
var _stand_nodes:Array=[]
var _choices:Array=[]
var _cam:Camera3D
var _extent:=Vector2.ONE
var _game:=""
var _view:Dictionary={}
var _selected:=-1
var _via:=-1
var _drop:=""
var _nodes:Dictionary={}
var _table:Node3D
var _marks:Node3D
var _pieces:Node3D
static var _materials:Dictionary={}
static var _mesh_cache:Dictionary={}
static var _print:StandardMaterial3D
const PRINT_ATLAS=preload("res://assets/intellectual/strategy/piece_print_atlas.jpg")
const PRINT_MAP=preload("res://assets/intellectual/strategy/piece_print_map.json")
var _w:=9
var _h:=9
var _step:=.07
var _pressed:=Vector2.ZERO
var _glyph_font:SystemFont
var _foley:AudioStreamPlayer3D

func setup(game,variant,extent,camera)->void:
	_game=game;_extent=extent;_cam=camera
	if not is_instance_valid(_foley):
		_foley=AudioStreamPlayer3D.new();add_child(_foley)
		_foley.stream=load("res://assets/audio/jobs/guard/foley/drawer_contact.ogg") if ResourceLoader.exists("res://assets/audio/jobs/guard/foley/drawer_contact.ogg") else null
		_foley.volume_db=-12.;_foley.max_distance=2.5
	_w=15 if game=="dai_shogi" else 9
	_h=10 if game=="xiangqi" else _w
	_step=minf(extent.x/(_w+2.6 if game=="shogi" else _w+.5),extent.y/(_h+.6))
	for c in get_children():
		if c!=_foley:c.queue_free()
	_nodes.clear()
	_stands.clear()
	_stand_nodes.clear()
	_choices.clear()
	_table=Node3D.new();add_child(_table)
	_marks=Node3D.new();add_child(_marks)
	_pieces=Node3D.new();add_child(_pieces)
	_wood_board(_table,Vector2(_step*_w+.015,_step*_h+.015),game)
	var line_color:=Color("#472a1d")
	if game=="xiangqi":
		for x in _w:
			var start:=_pos(x)
			if x in [0,8]:_line(_table,start,_pos((_h-1)*_w+x),line_color)
			else:
				_line(_table,start,_pos(4*_w+x),line_color)
				_line(_table,_pos(5*_w+x),_pos(9*_w+x),line_color)
		for y in _h:_line(_table,_pos(y*_w),_pos(y*_w+8),line_color)
		for y in [0,7]:
			_line(_table,_pos(y*_w+3),_pos((y+2)*_w+5),line_color)
			_line(_table,_pos(y*_w+5),_pos((y+2)*_w+3),line_color)
		_print_quad(_table,"river",Vector3(0,.003,0),Vector2(_step*2.7,_step*.78))
	else:
		for x in range(_w+1):
			var px:=(float(x)-float(_w)*.5)*_step
			_line(_table,Vector3(px,0,-_h*_step*.5),Vector3(px,0,_h*_step*.5),line_color)
		for y in range(_h+1):
			var pz:=(float(y)-float(_h)*.5)*_step
			_line(_table,Vector3(-_w*_step*.5,0,pz),Vector3(_w*_step*.5,0,pz),line_color)
		if game=="shogi":
			for side in [0,1]:
				var sx:=(_w*.5+.65)*_step*(1 if side==0 else -1)
				var stand:=_wood_board(_table,Vector2(_step*1.1,_step*_h),"dai_shogi");stand.position=Vector3(sx,-.003,0)

func _pos(i:int)->Vector3:
	return Vector3((float(i%_w)-float(_w-1)*.5)*_step,.001,(float(i/_w)-float(_h-1)*.5)*_step)
func _mat(c:Color)->StandardMaterial3D:
	if _materials.has(c): return _materials[c]
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=.86;m.cull_mode=BaseMaterial3D.CULL_DISABLED;_materials[c]=m;return m
func _block(parent:Node3D,p:Vector3,s:Vector3,c:Color)->MeshInstance3D:
	var mesh:=BoxMesh.new();mesh.size=s
	var node:=MeshInstance3D.new();node.mesh=mesh;node.material_override=_mat(c);parent.add_child(node);node.position=p;return node
func _line(parent:Node3D,a:Vector3,b:Vector3,c:Color)->void:
	# Printed/engraved ink sits on board surface rather than thick floating rails.
	var v:=b-a
	var key:="ink:"+str(v.length())
	var mesh:ArrayMesh=_mesh_cache.get(key)
	if mesh==null:
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in [Vector3(-.00055,0,-.5),Vector3(.00055,0,-.5),Vector3(.00055,0,.5),Vector3(-.00055,0,-.5),Vector3(.00055,0,.5),Vector3(-.00055,0,.5)]:
			st.set_normal(Vector3.UP);st.add_vertex(p)
		st.index();mesh=st.commit();mesh.surface_set_material(0,_material(c));_mesh_cache[key]=mesh
	var n:=MeshInstance3D.new();n.mesh=mesh
	parent.add_child(n);n.position=(a+b)*.5+Vector3(0,.00045,0);n.rotation.y=atan2(v.x,v.z);n.scale.z=v.length()
func _label(parent:Node3D,caption:String,p:Vector3,size:float,c:Color)->Label3D:
	var label:=Label3D.new();label.text=caption
	if not _glyph_font:
		_glyph_font=SystemFont.new();_glyph_font.font_names=["Noto Sans CJK JP","Noto Sans CJK SC","Noto Sans","sans-serif"]
	label.font=_glyph_font;label.position=p;label.rotation.x=-PI*.5;label.font_size=42;label.pixel_size=size/42.;label.outline_size=0;label.modulate=c
	parent.add_child(label);return label
static func _face_key(game:String,p:Dictionary)->String:
	if game=="xiangqi":return "x:"+String(p.role)+str(int(p.side))
	if game=="shogi" and p.promoted:return "p:"+String(p.base)
	return ("d:" if p.promoted else "j:")+String(p.role)

static func _material(color:Color)->StandardMaterial3D:
	if _materials.has(color):return _materials[color]
	var m:=StandardMaterial3D.new();m.albedo_color=color;m.roughness=.83;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	_materials[color]=m;return m

static func _piece_mesh(game:String,p:Dictionary)->ArrayMesh:
	var role:=String(p.role)
	var face:=_face_key(game,p)
	var cache_key:=game+"|"+face
	if _mesh_cache.has(cache_key):return _mesh_cache[cache_key]
	_ensure_print()
	var cell:int=int(PRINT_MAP.data.get(face,0))
	var points:Array[Vector2]=[]
	if game=="xiangqi":
		for i in 32:
			var a:=TAU*float(i)/32.;points.append(Vector2(cos(a),sin(a))*.39)
	else:
		var scale_piece:=.98 if role in ["K","CP","LN","FK"] else (.84 if role in ["P","GB"] else .91)
		points=[Vector2(-.34,.40)*scale_piece,Vector2(.34,.40)*scale_piece,Vector2(.29,-.25)*scale_piece,Vector2(0,-.44)*scale_piece,Vector2(-.29,-.25)*scale_piece]
		points.reverse()
	var mesh:=ArrayMesh.new()
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		var a:=points[i]*.90;var b:=points[(i+1)%points.size()]*.90
		for point in [Vector3(0,.15,0),Vector3(a.x,.15,a.y),Vector3(b.x,.15,b.y)]:
			st.set_normal(Vector3.UP)
			# Face print occupies center 92% of tile; map local wood top.
			var uv:=Vector2(point.x/.8+.5,point.z/.8+.5).clamp(Vector2(.025,.025),Vector2(.975,.975))
			st.set_uv((Vector2(cell%12,cell/12)+uv)/Vector2(12.,10.))
			st.add_vertex(point)
	st.index();st.commit(mesh);mesh.surface_set_material(0,_print)
	st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		var a:=points[i];var b:=points[(i+1)%points.size()]
		var v0:=Vector3(a.x,0,a.y);var v1:=Vector3(b.x,0,b.y)
		var v2:=Vector3(a.x,.10,a.y);var v3:=Vector3(b.x,.10,b.y)
		var v4:=Vector3(a.x*.90,.15,a.y*.90);var v5:=Vector3(b.x*.90,.15,b.y*.90)
		for t in [[v0,v2,v1],[v1,v2,v3],[v2,v4,v3],[v3,v4,v5],[Vector3.ZERO,v1,v0]]:
			for point in t:st.add_vertex(point)
	st.generate_normals();st.index();st.commit(mesh)
	mesh.surface_set_material(1,_material(Color("#b98b51") if game=="xiangqi" else Color("#c9aa72")))
	_mesh_cache[cache_key]=mesh;return mesh

static func warm()->void:
	for game in ["shogi","dai_shogi","xiangqi"]:
		_wood_material(game,false);_wood_material(game,true)
	# Shared baked glyph atlas and geometry variants: no per-piece Label3D
	# font upload or 130 separate glyph layouts during cold table mount.
	for face in PRINT_MAP.data:
		if face=="river" or String(face).begins_with("n:"):continue
		var parts:PackedStringArray=String(face).split(":")
		if parts[0]=="x":
			var token:=parts[1];_piece_mesh("xiangqi",{"role":token.left(token.length()-1),"side":int(token.right(1)),"promoted":false})
		elif parts[0]=="p":
			var base:String=parts[1]
			var role:="DH" if base=="B" else ("DK" if base=="R" else "G")
			_piece_mesh("shogi",{"role":role,"base":base,"promoted":true,"side":0})
		else:
			var role:String=parts[1]
			_piece_mesh("dai_shogi",{"role":role,"base":role,"promoted":parts[0]=="d","side":0})
			if parts[0]=="j":_piece_mesh("shogi",{"role":role,"base":role,"promoted":false,"side":0})

func _make_piece(p:Dictionary)->Node3D:
	var n:=Node3D.new()
	var visual:=MeshInstance3D.new();visual.mesh=_piece_mesh(_game,p);n.add_child(visual);visual.scale=Vector3.ONE*_step
	n.rotation.y=PI if int(p.side)==1 and _game!="xiangqi" else 0
	_pieces.add_child(n);return n
func show_view(view:Dictionary,animate:=false)->void:
	_view=view.duplicate(true)
	if not is_instance_valid(_pieces):return
	var next:Dictionary={}
	var old:=_nodes.duplicate()
	for i in view.board.size():
		var p=view.board[i]
		if p==null:continue
		var token:="%s:%s:%s"%[p.role,p.side,p.promoted]
		var n:Node3D=old.get(i)
		if is_instance_valid(n) and n.get_meta("token","")==token:old.erase(i)
		else:
			n=null
			if animate:
				for k in old.keys():
					var candidate:Node3D=old[k]
					if candidate.get_meta("token","")==token and (view.board[k]==null or view.board[k].role!=p.role):
						n=candidate;old.erase(k);break
			if n==null:n=_make_piece(p)
		n.set_meta("token",token)
		var target:=_pos(i)
		if animate and n.position.distance_to(target)>.001:
			var tween:=create_tween();tween.tween_property(n,"position",target+Vector3(0,_step*.24,0),.13);tween.tween_property(n,"position",target,.13);tween.tween_callback(_contact.bind(target))
		else:n.position=target
		next[i]=n
	for n in old.values():
		if not next.values().has(n):n.queue_free()
	_nodes=next
	_selected=-1;_via=-1;_drop="";_choices.clear()
	commands_requested.emit(view.get("actions",[]).filter(func(a):return int(a.get("from",-2))==-2))
	for n in _stand_nodes:n.queue_free()
	_stand_nodes.clear();_stands.clear()
	if _game=="shogi":
		for side in [0,1]:
			var k:=0
			for r in ["P","L","N","S","G","B","R"]:
				var amt:int=int(view.hands[side].get(r,0))
				if amt<=0:continue
				var node:=_make_piece({"role":r,"side":side,"promoted":false})
				node.position=Vector3((_w*.5+.65)*_step*(1 if side==0 else -1),.001,(float(k)-3.)*_step*1.12)
				_print_quad(node,"n:"+str(amt),Vector3(_step*.30,_step*.17,_step*.32),Vector2.ONE*_step*.28)
				_stand_nodes.append(node)
				if side==view.seat:_stands[r]=node.position
				k+=1
	_update_marks()
func _update_marks()->void:
	if not is_instance_valid(_marks):return
	for n in _marks.get_children():n.queue_free()
	var shown:Dictionary={}
	for a in _view.get("actions",[]):
		if (int(a.from)==_selected and _selected>=0) or (_drop!="" and a.get("drop","")==_drop):
			var dst:int=a.to
			if not shown.has(dst):
				_block(_marks,_pos(dst)+Vector3(0,.002,0),Vector3(_step*.35,.002,_step*.35),Color("#6f9c68"));shown[dst]=true
func _point(px:Vector2)->Vector3:
	if not is_instance_valid(_cam):return Vector3(INF,INF,INF)
	var origin:=to_local(_cam.project_ray_origin(px))
	var dir:=global_basis.inverse()*_cam.project_ray_normal(px)
	if absf(dir.y)<.00001:return Vector3(INF,INF,INF)
	var t:=-origin.y/dir.y
	return origin+dir*t if t>=0 else Vector3(INF,INF,INF)
func pointer_press(px:Vector2)->bool:
	_pressed=px;return is_finite(_point(px).x)
func pointer_drag(_px:Vector2,_delta:Vector2)->bool:return false
func pointer_release(px:Vector2,_duration_ms:int)->bool:
	var p:=_point(px)
	if not is_finite(p.x):return false
	for r in _stands:
		var at:Vector3=_stands[r]
		if Vector2(p.x-at.x,p.z-at.z).length()<_step*.55:
			_drop=r;_selected=-1;_choices.clear();commands_requested.emit([]);_update_marks();return true
	var x:=roundi(p.x/_step+float(_w-1)*.5)
	var y:=roundi(p.z/_step+float(_h-1)*.5)
	if x<0 or x>=_w or y<0 or y>=_h:return false
	var i:=y*_w+x
	var options:Array=[]
	for a in _view.get("actions",[]):
		if int(a.to)!=i:continue
		if (_drop!="" and a.get("drop","")==_drop) or (_drop=="" and _selected>=0 and int(a.from)==_selected):
			options.append(a)
	if options.size()==1:action_requested.emit(options[0]);return true
	if options.size()>1:
		_choices=options
		var commands:Array=[]
		for a in options:
			var c:Dictionary=a.duplicate()
			c.label=("Через %s "%str(_pos(int(a.via))) if int(a.get("via",-1))>=0 else "")+("Перевернуть" if a.get("promote",false) else "Без превращения")
			commands.append(c)
		commands_requested.emit(commands)
		return true
	var candidates:Array=[]
	for a in _view.get("actions",[]):
		if int(a.from)==i:candidates.append(a)
	_choices.clear();commands_requested.emit([]);_drop=""
	if not candidates.is_empty():_selected=i;_update_marks();return true
	_selected=-1;_update_marks();return true


func _contact(at:Vector3)->void:
	if is_instance_valid(_foley) and _foley.stream!=null:
		_foley.position=at;_foley.play()


static func _ensure_print()->void:
	if _print==null:
		_print=StandardMaterial3D.new();_print.albedo_texture=PRINT_ATLAS;_print.roughness=.86
		_print.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_print.cull_mode=BaseMaterial3D.CULL_DISABLED

static func _print_quad(parent:Node3D,key:String,position:Vector3,size:Vector2)->void:
	_ensure_print()
	var cache_key:="quad:"+key
	var mesh:ArrayMesh=_mesh_cache.get(cache_key)
	if mesh==null:
		var cell:int=int(PRINT_MAP.data.get(key,0))
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in [Vector3(-.5,0,-.5),Vector3(.5,0,-.5),Vector3(.5,0,.5),Vector3(-.5,0,-.5),Vector3(.5,0,.5),Vector3(-.5,0,.5)]:
			st.set_normal(Vector3.UP)
			st.set_uv((Vector2(cell%12,cell/12)+Vector2(p.x+.5,p.z+.5)*.95+Vector2(.025,.025))/Vector2(12.,10.))
			st.add_vertex(p)
		st.index();mesh=st.commit();mesh.surface_set_material(0,_print);_mesh_cache[cache_key]=mesh
	var n:=MeshInstance3D.new();n.mesh=mesh
	parent.add_child(n);n.position=position;n.scale=Vector3(size.x,1,size.y)


# Source: original authored wood/wood_normal embedded in existing keeper
# furnishings GLB. Three recolored albedo maps retain its measured grain.
const BOARD_WOOD={
 "shogi":preload("res://assets/intellectual/strategy/board_wood_shogi.jpg"),
 "dai_shogi":preload("res://assets/intellectual/strategy/board_wood_dai.jpg"),
 "xiangqi":preload("res://assets/intellectual/strategy/board_wood_xiangqi.jpg")}
static var _wood_normal:Texture2D
static var _wood_mats:Dictionary={}
static func _guard_normal()->Texture2D:
	if _wood_normal!=null:return _wood_normal
	var path:="res://assets/jobs/guard/keeper-furnishings-r11.glb"
	if not ResourceLoader.exists(path):return null
	var packed:PackedScene=load(path)
	var state:=packed.get_state()
	for i in state.get_node_count():
		for j in state.get_node_property_count(i):
			var value=state.get_node_property_value(i,j)
			if not value is Mesh:continue
			for surface in value.get_surface_count():
				var material=value.surface_get_material(surface)
				if material is StandardMaterial3D and material.normal_enabled and material.normal_texture!=null:
					_wood_normal=material.normal_texture
					return _wood_normal
	return null

static func _wood_material(game:String,edge:bool)->StandardMaterial3D:
	var key:=game+str(edge)
	if _wood_mats.has(key):return _wood_mats[key]
	var m:=StandardMaterial3D.new()
	m.albedo_texture=BOARD_WOOD["dai_shogi" if edge else game]
	m.albedo_color=Color("#b9a692") if edge else Color.WHITE
	m.roughness=.58 if game=="xiangqi" else .76
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.normal_texture=_guard_normal()
	m.normal_enabled=m.normal_texture!=null
	m.normal_scale=.26 if edge else .18
	_wood_mats[key]=m
	return m

static func _ring_board(e:Vector2,inset:float,y:float)->Array[Vector3]:
	var x:=e.x*.5-inset;var z:=e.y*.5-inset;var cut:=.006
	return [Vector3(-x+cut,y,-z),Vector3(x-cut,y,-z),Vector3(x,y,-z+cut),Vector3(x,y,z-cut),Vector3(x-cut,y,z),Vector3(-x+cut,y,z),Vector3(-x,y,z-cut),Vector3(-x,y,-z+cut)]

static func _board_tri(st:SurfaceTool,points:Array,e:Vector2,normal:Vector3)->void:
	for p:Vector3 in points:
		st.set_normal(normal)
		st.set_uv(Vector2(p.x/e.x+.5,p.z/e.y+.5))
		st.add_vertex(p)

static func _board_mesh(e:Vector2,game:String)->ArrayMesh:
	var key:="board:"+str(e)+":"+game
	if _mesh_cache.has(key):return _mesh_cache[key]
	var mesh:=ArrayMesh.new()
	var inner:=_ring_board(e,.004,0.)
	var top:=_ring_board(e,.001,0.)
	var shoulder:=_ring_board(e,0.,-.003)
	var lower:=_ring_board(e,.002,-.026)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in inner.size():
		var j:=(i+1)%inner.size()
		_board_tri(st,[Vector3.ZERO,inner[i],inner[j]],e,Vector3.UP)
	st.index();st.commit(mesh);mesh.surface_set_material(0,_wood_material(game,false))
	st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in top.size():
		var j:=(i+1)%top.size()
		for t in [[inner[i],top[i],top[j]],[inner[i],top[j],inner[j]],[top[i],shoulder[i],top[j]],[top[j],shoulder[i],shoulder[j]],[shoulder[i],lower[i],shoulder[j]],[shoulder[j],lower[i],lower[j]],[Vector3(0,-.026,0),lower[j],lower[i]]]:
			var normal:Vector3=(t[2]-t[0]).cross(t[1]-t[0]).normalized()
			_board_tri(st,t,e,normal)
	st.index();st.commit(mesh);mesh.surface_set_material(1,_wood_material(game,true))
	_mesh_cache[key]=mesh;return mesh

static func _wood_board(parent:Node3D,e:Vector2,game:String)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=_board_mesh(e,game);parent.add_child(n);return n
