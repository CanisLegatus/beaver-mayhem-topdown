extends Node3D
## A real opened book. +Y up, +Z toward reader. Only four page textures exist.
signal changed
const Book=preload("res://scripts/cards/library/book_data.gd")
const Page=preload("res://scripts/cards/spatial/book_page.gd")
var page_index:int=0
var book_id:String=""
var reading:Dictionary={}
var camera:Camera3D
var extent:=Vector2(.58,.42)
var font_scale:=1.0
var _book:Dictionary={}
var _index:Array=[]
var _pages:Array=[]
var _slots:Array=[]
var _surfaces:Array=[]
var _leaf:Node3D
var _ribbon:MeshInstance3D
var _moving=false
var _base_y:float=.022
var _turn:Tween
var _size_half:Vector2
var _curl_shader:Shader
var _cover_hinge:Node3D
var _left_parts:Array=[]
var _closed=false
func setup(id:String,progress:Dictionary,cam:Camera3D,dim:Vector2)->bool:
	var found=Book.read(id)
	if found.is_empty():return false
	book_id=id;reading=progress;camera=cam;extent=Vector2(maxf(.12,dim.x),maxf(.10,dim.y))
	_book=found;_index=Book.make_index(found)
	font_scale=clampf(float(reading.get("font_px",20))/20.,.75,1.35)
	_repaginate()
	var record:Dictionary=_record()
	page_index=_locate(str(record.get("chapter","__toc")),int(record.get("page",0)),int(record.get("sub",0)))
	_build();_display(page_index);_save()
	return true
func _font_px()->int:return roundi(28.*font_scale)
func page_count()->int:return _pages.size()
func _record()->Dictionary:
	return reading.get("books",{}).get(book_id,{})
func _locate(chapter:String,local:int,sub:int)->int:
	var closest=0
	for i in _pages.size():
		var p=_pages[i]
		if p.chapter==chapter and int(p.local)==local:
			closest=i
			if int(p.sub)==sub:return i
	return closest
func _repaginate():_pages=Page.paginate(_book,_index,_font_px())
func _mark_key(i:int)->String:
	var p=_pages[i]
	return "%s:%d"%[p.chapter,p.local]
func _save():
	if _pages.is_empty():return
	var p=_pages[page_index]
	var records:Dictionary=reading.get("books",{})
	var rec:Dictionary=_record()
	rec.chapter=p.chapter;rec.page=p.local;rec.sub=p.sub
	records[book_id]=rec;reading.books=records;reading.font_px=roundi(font_scale*20.)
	changed.emit()
func _mat(c:Color)->StandardMaterial3D:
	var m=StandardMaterial3D.new();m.albedo_color=c;m.roughness=.91
	return m
## Real rounded rectangles with beveled top/bottom edges; no BoxMesh shells.
func _rounded(dim:Vector3)->ArrayMesh:
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius=minf(dim.x,dim.z)*.034
	var bevel=minf(dim.y*.30,radius*.45)
	var rings=[]
	for level in [Vector2(-dim.y*.5,bevel),Vector2(-dim.y*.5+bevel,0),Vector2(dim.y*.5-bevel,0),Vector2(dim.y*.5,bevel)]:
		var list=[]
		for c in 4:
			var angle=float(c)*PI*.5
			var center=Vector2(signf(cos(angle+PI*.25))*(dim.x*.5-radius),signf(sin(angle+PI*.25))*(dim.z*.5-radius))
			for j in 6:
				var t=angle+float(j)*PI/10.
				var q=center+Vector2(cos(t),sin(t))*(radius-level.y)
				list.append(Vector3(q.x,level.x,q.y))
		rings.append(list)
	for y in range(3):
		for i in 24:
			var j=(i+1)%24
			for v in [rings[y][i],rings[y+1][i],rings[y+1][j],rings[y][i],rings[y+1][j],rings[y][j]]:st.add_vertex(v)
	for i in 24:
		var j=(i+1)%24
		for v in [Vector3(0,dim.y*.5,0),rings[3][i],rings[3][j],Vector3(0,-dim.y*.5,0),rings[0][j],rings[0][i]]:st.add_vertex(v)
	st.generate_normals();return st.commit()
func _block(parent:Node3D,dim:Vector3,pos:Vector3,c:Color)->MeshInstance3D:
	var mesh=MeshInstance3D.new();mesh.mesh=_rounded(dim);mesh.material_override=_mat(c);parent.add_child(mesh);mesh.position=pos;return mesh
func _build():
	_curl_shader=Shader.new()
	_curl_shader.code="""shader_type spatial;
		uniform sampler2D ink : source_color, filter_linear_mipmap;
		uniform float curl=0.0;
		uniform float direction=1.0;
		void vertex(){
			float u=direction>0.0?UV.x:1.0-UV.x;
			float a=sin(u*3.14159265);
			VERTEX.y+=curl*a*direction;
		}
		void fragment(){ALBEDO=texture(ink,UV).rgb;ROUGHNESS=0.94;}
	"""
	if is_instance_valid(_turn):_turn.kill()
	for c in get_children():remove_child(c);c.queue_free()
	_slots.clear();_surfaces.clear();_left_parts.clear();_moving=false;_closed=false
	var x=extent.x*.5;var z=extent.y;var thickness=z*.064
	_base_y=thickness
	_size_half=Vector2(x*.94,z*.94)
	for side in [-1,1]:
		var base_count=get_child_count()
		_block(self,Vector3(x,.007,z),Vector3(x*.5*side,.0035,0),Color("#69342b"))
		_block(self,Vector3(x*.96,thickness-.007,z*.965),Vector3(side*x*.49,(thickness+.007)*.5,0),Color("#d4c39f"))
		# Distinct paper layers, visible on the fore-edge and head/tail.
		for j in 9:
			var height=.008+(thickness-.009)*float(j)/9.
			_block(self,Vector3(x*.96,.00035,z*.967),Vector3(side*x*.49,height,0),Color("#a99b80"))
		if side<0:
			for k in range(base_count,get_child_count()):_left_parts.append(get_child(k))
	var spine=CylinderMesh.new();spine.top_radius=thickness*.43;spine.bottom_radius=spine.top_radius;spine.height=z;spine.radial_segments=24
	var binding=MeshInstance3D.new();binding.mesh=spine;binding.material_override=_mat(Color("#59332c"));add_child(binding);binding.rotation.x=PI*.5;binding.position.y=thickness*.42
	for i in 4:
		var vp=SubViewport.new();vp.size=Vector2i(Page.W,Page.H);vp.disable_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(vp)
		var painter=Page.new();vp.add_child(painter);painter.size=Vector2(Page.W,Page.H)
		_slots.append({"viewport":vp,"page":painter})
	# Each leaf is physically a separate surface from the page block.
	_surfaces.append(_plane(self,Vector3(-x*.49,thickness+.0007,0),0))
	_surfaces.append(_plane(self,Vector3(x*.49,thickness+.0007,0),0))
	_leaf=Node3D.new();add_child(_leaf);_leaf.position.y=thickness+.002
	_surfaces.append(_plane(_leaf,Vector3(x*.49,0,0),0))
	_surfaces.append(_plane(_leaf,Vector3(x*.49,-.0006,0),PI))
	_leaf.hide()
	_left_parts.append(_surfaces[0])
	_cover_hinge=Node3D.new();add_child(_cover_hinge);_cover_hinge.position.y=thickness+.004
	_block(_cover_hinge,Vector3(x,.007,z),Vector3(x*.5,.0035,0),Color("#69342b"))
	var cover=PlaneMesh.new();cover.size=Vector2(x*.99,z*.99)
	var cover_node=MeshInstance3D.new();cover_node.mesh=cover;_cover_hinge.add_child(cover_node);cover_node.position=Vector3(x*.5,.0072,0)
	var cover_mat=_mat(Color("#8e5344"))
	var path="res://assets/cards/book_covers/%s.svg"%book_id
	if ResourceLoader.exists(path):
		cover_mat.albedo_color=Color.WHITE;cover_mat.albedo_texture=load(path)
	cover_node.material_override=cover_mat
	_cover_hinge.hide()
	_ribbon=_block(self,Vector3(.013,.0015,z*.13),Vector3(x*.86,thickness+.003,-z*.43),Color("#982e29"))
func _plane(parent:Node3D,pos:Vector3,angle:float)->MeshInstance3D:
	var p=PlaneMesh.new();p.size=_size_half;p.subdivide_width=32;p.subdivide_depth=2
	var arrays=p.get_mesh_arrays()
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var sign_side=1. if pos.x>0 else -1.
	for i in verts.size():
		var u=(verts[i].x*_size_half.x/-_size_half.x if sign_side>0 else verts[i].x)/_size_half.x+.5
		verts[i].y+= pow(clampf(u,0.,1.),5.)*.0028
	arrays[Mesh.ARRAY_VERTEX]=verts
	var paper=ArrayMesh.new();paper.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mesh=MeshInstance3D.new();mesh.mesh=paper;parent.add_child(mesh);mesh.position=pos
	# Rotate the back of the turning leaf around its long axis so printing isn't mirrored.
	mesh.rotation.z=angle
	return mesh
func _bind(surface:int,slot:int):
	if surface>=2:
		var sh=ShaderMaterial.new();sh.shader=_curl_shader
		sh.set_shader_parameter("ink",_slots[slot].viewport.get_texture());sh.set_shader_parameter("direction",1. if surface==2 else -1.)
		_surfaces[surface].material_override=sh;return
	var m=StandardMaterial3D.new()
	m.albedo_texture=_slots[slot].viewport.get_texture()
	m.roughness=.96;m.metallic=0.;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_surfaces[surface].material_override=m
func _paint(slot:int,i:int):
	var pg:Dictionary=_pages[i] if i>=0 and i<_pages.size() else {}
	_slots[slot].page.paint(pg,i,_pages.size(),str(_book.title),_font_px(),not pg.is_empty() and _mark_key(i) in _record().get("marks",[]))
	_slots[slot].viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
func _display(i:int):
	var left=i-i%2
	_paint(0,left);_paint(1,left+1);_bind(0,0);_bind(1,1)
	_ribbon.visible=_mark_key(i) in _record().get("marks",[])
	_ribbon.position.x=extent.x*(.43 if i%2 else -.43)
func goto_page(n:int):
	if _moving or n<0 or n>=page_count() or n==page_index:return
	var old=page_index-page_index%2
	var target=n-n%2
	if old==target:
		page_index=n;_display(n);_save();return
	var forward=n>page_index
	page_index=n;_moving=true
	_paint(2,target);_paint(3,target+1)
	_leaf.rotation.z=0. if forward else PI
	if forward:
		_bind(2,1);_bind(3,2);_bind(1,3)
	else:
		_bind(2,3);_bind(3,0);_bind(0,2)
	_leaf.show();_ribbon.hide()
	# Wait until the two pending SubViewports have rendered before moving the physical leaf.
	_turn=create_tween()
	_turn.tween_interval(.055)
	_turn.tween_method(func(p:float):
		_leaf.rotation.z=lerpf(0.,PI,p if forward else 1.-p)
		for j in [2,3]:
			_surfaces[j].material_override.set_shader_parameter("curl",sin(p*PI)*extent.x*.075)
	,0.,1.,.54).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn.finished.connect(func():
		_leaf.hide();_moving=false;_display(page_index);_save())
func next_page():goto_page(mini(page_count()-1,page_index-page_index%2+2))
func prev_page():goto_page(maxi(0,page_index-page_index%2-2))
func goto_chapter(chapter:String)->bool:
	for i in _pages.size():
		if _pages[i].chapter==chapter:goto_page(i);return true
	return false
func goto_bookmark(index:int=0)->bool:
	var marks:Array=_record().get("marks",[])
	if index<0 or index>=marks.size():return false
	for i in _pages.size():
		if _mark_key(i)==marks[index]:goto_page(i);return true
	return false
func toggle_bookmark():
	if _moving or _pages.is_empty():return
	var rec=_record().duplicate(true);var marks:Array=rec.get("marks",[])
	var key=_mark_key(page_index)
	if key in marks:marks.erase(key)
	else:marks.append(key)
	rec.marks=marks
	var records:Dictionary=reading.get("books",{});records[book_id]=rec;reading.books=records
	_display(page_index);_save()
func set_font_scale(factor:float):
	if _moving or _pages.is_empty():return
	var old=_pages[page_index];font_scale=clampf(factor,.75,1.35)
	_repaginate();page_index=_locate(old.chapter,old.local,old.sub);_display(page_index);_save()
func choose_screen(screen:Vector2)->bool:
	if not is_instance_valid(camera) or _pages.is_empty():return false
	var a=to_local(camera.project_ray_origin(screen));var b=to_local(camera.project_ray_origin(screen)+camera.project_ray_normal(screen)*100.)
	var d=b-a
	if absf(d.y)<.00001:return false
	var t=(_base_y-a.y)/d.y
	if t<0:return false
	var p=a+t*d
	if absf(p.x)>extent.x*.5 or absf(p.z)>extent.y*.5:return false
	if _moving:return true
	if _closed:begin_open();return true
	var i=page_index-page_index%2+int(p.x>0)
	var u=(p.x+extent.x*.5) / (extent.x*.5) if p.x<0 else p.x/(extent.x*.5)
	var v=p.z/extent.y+.5
	var pixel=Vector2(u*Page.W,v*Page.H)
	if i<page_count():
		page_index=i
		if pixel.y>=958:
			if pixel.x>Page.W-86:toggle_bookmark()
			elif pixel.x>Page.W-200:set_font_scale(font_scale+.10)
			elif pixel.x>Page.W-320:set_font_scale(font_scale-.10)
			else:_save()
			return true
		for link in _slots[int(p.x>0)].page.links:
			if link.rect.has_point(pixel):goto_chapter(link.target);return true
		if v<.095:
			# Tap title to return to physical contents.
			goto_page(0);return true
		
	if p.x<0:prev_page()
	else:next_page()
	return true


## Optional host transition: the actual printed front cover swings from the right.
func begin_open():
	if _moving:return
	_moving=true;_closed=false;_cover_hinge.show();_cover_hinge.rotation.z=0.
	for c in _left_parts:c.hide()
	_turn=create_tween()
	_turn.tween_property(_cover_hinge,"rotation:z",PI,.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn.finished.connect(func():
		for c in _left_parts:c.show()
		_cover_hinge.hide();_moving=false)
func close_book():
	if _moving or _closed:return
	_moving=true;_cover_hinge.rotation.z=PI;_cover_hinge.show();_ribbon.hide()
	_turn=create_tween()
	_turn.tween_property(_cover_hinge,"rotation:z",0.,.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn.finished.connect(func():
		for c in _left_parts:c.hide()
		_moving=false;_closed=true;_save())
