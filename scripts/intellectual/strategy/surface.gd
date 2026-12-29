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
var _materials:Dictionary={}
var _mesh_cache:Dictionary={}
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
	_mesh_cache.clear()
	_choices.clear()
	_table=Node3D.new();add_child(_table)
	_marks=Node3D.new();add_child(_marks)
	_pieces=Node3D.new();add_child(_pieces)
	var board_color:=Color("#ae7440") if game=="dai_shogi" else (Color("#d3a66d") if game=="xiangqi" else Color("#dcbb80"))
	_block(_table,Vector3(0,-.013,0),Vector3(_step*_w+.015,.026,_step*_h+.015),board_color)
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
		_label(_table,"楚 河     漢 界",Vector3(0,.002,0),_step*.28,Color("#543025"))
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
				_block(_table,Vector3(sx,-.011,0),Vector3(_step*1.1,.022,_step*_h),Color("#8c5a33"))

func _pos(i:int)->Vector3:
	return Vector3((float(i%_w)-float(_w-1)*.5)*_step,.001,(float(i/_w)-float(_h-1)*.5)*_step)
func _mat(c:Color)->StandardMaterial3D:
	if _materials.has(c): return _materials[c]
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=.86;m.cull_mode=BaseMaterial3D.CULL_DISABLED;_materials[c]=m;return m
func _block(parent:Node3D,p:Vector3,s:Vector3,c:Color)->MeshInstance3D:
	var mesh:=BoxMesh.new();mesh.size=s
	var node:=MeshInstance3D.new();node.mesh=mesh;node.material_override=_mat(c);parent.add_child(node);node.position=p;return node
func _line(parent:Node3D,a:Vector3,b:Vector3,c:Color)->void:
	var v:=b-a;var line:=_block(parent,(a+b)*.5+Vector3(0,.002,0),Vector3(.001,.001,v.length()),c)
	line.rotation.y=atan2(v.x,v.z)
func _label(parent:Node3D,caption:String,p:Vector3,size:float,c:Color)->Label3D:
	var label:=Label3D.new();label.text=caption
	if not _glyph_font:
		_glyph_font=SystemFont.new();_glyph_font.font_names=["Noto Sans CJK JP","Noto Sans CJK SC","Noto Sans","sans-serif"]
	label.font=_glyph_font;label.position=p;label.rotation.x=-PI*.5;label.font_size=42;label.pixel_size=size/42.;label.outline_size=0;label.modulate=c
	parent.add_child(label);return label
func _piece_mesh(role:String)->ArrayMesh:
	if _mesh_cache.has(role):return _mesh_cache[role]
	var points:Array[Vector2]=[]
	if _game=="xiangqi":
		for i in 32:
			var a:=TAU*float(i)/32.;points.append(Vector2(cos(a),sin(a))*.39)
	else:
		var scale_piece:=.98 if role in ["K","CP","LN","FK"] else (.84 if role in ["P","GB"] else .91)
		points=[Vector2(-.34,.40)*scale_piece,Vector2(.34,.40)*scale_piece,Vector2(.29,-.25)*scale_piece,Vector2(0,-.44)*scale_piece,Vector2(-.29,-.25)*scale_piece]
		points.reverse()
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		var a:=points[i]
		var b:=points[(i+1)%points.size()]
		# Three-dimensional chamfered rim between upper/lower ring.
		var v0:=Vector3(a.x,0,a.y);var v1:=Vector3(b.x,0,b.y)
		var v2:=Vector3(a.x,.10,a.y);var v3:=Vector3(b.x,.10,b.y)
		var v4:=Vector3(a.x*.90,.15,a.y*.90);var v5:=Vector3(b.x*.90,.15,b.y*.90)
		for t in [[Vector3(0,.15,0),v4,v5],[v0,v2,v1],[v1,v2,v3],[v2,v4,v3],[v3,v4,v5],[Vector3.ZERO,v1,v0]]:
			for p in t:st.add_vertex(p)
	st.generate_normals();var mesh:=st.commit();_mesh_cache[role]=mesh;return mesh
func _make_piece(p:Dictionary)->Node3D:
	var n:=Node3D.new()
	var visual:=MeshInstance3D.new();visual.mesh=_piece_mesh(String(p.role));visual.material_override=_mat(Color("#c69056") if _game=="xiangqi" else Color("#edcd91"));n.add_child(visual);visual.scale=Vector3.ONE*_step
	var red:=Color("#9a2521") if p.promoted or (_game=="xiangqi" and int(p.side)==0) else Color("#231b13")
	var glyph:=String(p.get("label",""))
	if _game=="xiangqi":
		glyph={"K":"帥" if int(p.side)==0 else "將","A":"仕" if int(p.side)==0 else "士","E":"相" if int(p.side)==0 else "象","H":"馬","R":"車","T":"炮","P":"兵" if int(p.side)==0 else "卒"}.get(p.role,String(p.role))
	_label(n,glyph,Vector3(0,_step*.16,-_step*.14),_step*.34,red)
	_label(n,String(p.role),Vector3(0,_step*.161,_step*.19),_step*.27,red)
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
				_label(node,str(amt),Vector3(_step*.35,_step*.17,_step*.34),_step*.24,Color("#6e251e"))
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
