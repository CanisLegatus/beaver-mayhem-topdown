extends Node3D
## Shared physical puzzle table. All moves go through provider and are committed
## by action_requested; this node owns only gesture and presentation state.
signal action_requested(action:Dictionary)
const NumberInk=preload("res://scripts/intellectual/mechanical/number_ink.gd")
const Rules=preload("res://scripts/intellectual/mechanical/provider.gd")
var camera:Camera3D
var extent:=Vector2(.65,.52)
var game=""
var variant=""
var observation={}
var _world:Node3D
var _moving_parts:Dictionary={}
var _press_pos:=Vector2.ZERO
var _pressed=""
var _selected=-1
var _selected_rot=0
var _selected_layer=0
var _target_z=-.12
var _preview:Node3D
var _dragging=false
var _last_world:=Vector3.ZERO
var _selected_rods=-1
var _board_cell=.08
var _origin:=Vector2.ZERO
var _materials={}
var _mesh_cache={}
var _numbers:Dictionary={}
var _foley:AudioStreamPlayer3D
var _clicks:Array=[]
var _drag_positions:Dictionary={}
var _selected_disk=""
var _number_view:SubViewport
var _number_texture:Texture2D
var _number_shader:Shader
var _wood_shader:Shader
var _wood_color:Texture2D
var _wood_normal:Texture2D
const WOOD_COLOR="res://assets/jobs/guard/keeper-furnishings-r11_wood.png"
const WOOD_NORMAL="res://assets/jobs/guard/keeper-furnishings-r11_wood_normal.png"
var _layout_key=""
var _destinations:Dictionary={}
var _tweens:Dictionary={}
var _removed_pegs:Array=[]
var _soma_meshes:Dictionary={}
var _soma_picks:Dictionary={}
var _goal_floor:Array=[]
var _soma_cache=""
var _soma_piece_cache:Dictionary={}
const COLORS=[Color("#ac5339"),Color("#e2af55"),Color("#527557"),Color("#6585a4"),Color("#935b87"),Color("#c1a47d"),Color("#53645c")]
func setup(g:String,v:String,dim:Vector2,cam:Camera3D):
	game=g;variant=v;extent=Vector2(maxf(.28,dim.x),maxf(.25,dim.y));camera=cam
	_world=Node3D.new();add_child(_world)
	_wood_color=load(WOOD_COLOR) if ResourceLoader.exists(WOOD_COLOR) else null
	_wood_normal=load(WOOD_NORMAL) if ResourceLoader.exists(WOOD_NORMAL) else null
	if g in ["fifteen","soma"]:
		_number_view=SubViewport.new();_number_view.size=Vector2i(640,640);_number_view.transparent_bg=true;_number_view.disable_3d=true;_number_view.render_target_update_mode=SubViewport.UPDATE_ONCE;add_child(_number_view)
		var ink=NumberInk.new();_number_view.add_child(ink);ink.size=Vector2(640,640);_number_texture=_number_view.get_texture()
	_foley=AudioStreamPlayer3D.new();add_child(_foley);_foley.unit_size=.6;_foley.max_distance=2.
	# Reuse licensed contact recording already shipped for physical wooden props.
	for path in ["res://assets/audio/jobs/guard/foley/drawer_contact.ogg","res://assets/audio/jobs/guard/foley/button_1.ogg","res://assets/audio/jobs/guard/foley/repair_close.ogg"]:
		if ResourceLoader.exists(path):_clicks.append(load(path))
func _material(kind:String,color:Color)->Material:
	var key=kind+str(color)
	if _materials.has(key):return _materials[key]
	if kind=="wood":
		if _wood_shader==null:
			_wood_shader=Shader.new();_wood_shader.code="""shader_type spatial;
			uniform vec4 tone:source_color=vec4(.45,.24,.13,1.);
			uniform sampler2D grain:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
			uniform sampler2D bump:hint_normal,repeat_enable,filter_linear_mipmap;
			uniform bool has_grain=false;
			varying vec3 model_pos;
			varying vec3 model_normal;
			varying vec3 vx;varying vec3 vy;varying vec3 vz;
			void vertex(){model_pos=VERTEX;model_normal=NORMAL;vx=normalize(MODELVIEW_MATRIX[0].xyz);vy=normalize(MODELVIEW_MATRIX[1].xyz);vz=normalize(MODELVIEW_MATRIX[2].xyz);}
			void fragment(){
				vec3 n=abs(model_normal);vec2 uv=model_pos.xz*vec2(4.,4.)+vec2(.5);
				if(n.x>n.y&&n.x>n.z)uv=model_pos.zy*4.+vec2(.5);
				else if(n.z>n.y)uv=model_pos.xy*4.+vec2(.5);
				float l=.5;vec3 sample_n=vec3(0.,0.,1.);
				if(has_grain){vec3 rgb=texture(grain,uv).rgb;l=dot(rgb,vec3(.299,.587,.114));sample_n=texture(bump,uv).xyz*2.-1.;}
				ALBEDO=tone.rgb*clamp(.38+.85*l,.38,.91);
				ROUGHNESS=clamp(.53+.24*(1.-l),.52,.79);
				// Face projection uses the already transformed local wood axes.
				vec3 perturb=vx*sample_n.x+vz*sample_n.y;
				if(n.x>n.y&&n.x>n.z)perturb=vz*sample_n.x+vy*sample_n.y;
				else if(n.z>n.y)perturb=vx*sample_n.x+vy*sample_n.y;
				NORMAL=normalize(NORMAL+.14*(perturb-NORMAL*dot(NORMAL,perturb)));
			}"""
		var m=ShaderMaterial.new();m.shader=_wood_shader;m.set_shader_parameter("tone",color)
		m.set_shader_parameter("has_grain",_wood_color!=null and _wood_normal!=null)
		if _wood_color!=null:m.set_shader_parameter("grain",_wood_color)
		if _wood_normal!=null:m.set_shader_parameter("bump",_wood_normal)
		_materials[key]=m;return m
	var mat=StandardMaterial3D.new();mat.albedo_color=color;mat.roughness=.29 if kind=="ball_metal" else (.37 if kind=="metal" else .85);mat.metallic=.82 if kind=="ball_metal" else (.63 if kind=="metal" else 0.)
	if kind=="ghost":mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_materials[key]=mat;return mat
# Beveled rounded prism, actual 3D rail and tile geometry, not plane icons.
func _bevel(size:Vector3)->ArrayMesh:
	var sk=str(size)
	if _mesh_cache.has(sk):return _mesh_cache[sk]
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r=minf(size.x,size.z)*.10
	var edge=minf(size.y*.25,r*.35)
	var rings=[]
	for q in [Vector2(-size.y*.5,edge),Vector2(-size.y*.5+edge,0),Vector2(size.y*.5-edge,0),Vector2(size.y*.5,edge)]:
		var list=[]
		for c in 4:
			var a=c*PI*.5;var center=Vector2(signf(cos(a+PI*.25))*(size.x*.5-r),signf(sin(a+PI*.25))*(size.z*.5-r))
			for j in 5:
				var t=a+j*PI/8.
				var p=center+Vector2(cos(t),sin(t))*(r-q.y);list.append(Vector3(p.x,q.x,p.y))
		rings.append(list)
	for y in 3:
		for i in 20:
			var j=(i+1)%20
			for v in [rings[y][i],rings[y+1][j],rings[y+1][i],rings[y][i],rings[y][j],rings[y+1][j]]:st.add_vertex(v)
	for i in 20:
		var j=(i+1)%20
		for v in [Vector3(0,size.y*.5,0),rings[3][i],rings[3][j],Vector3(0,-size.y*.5,0),rings[0][j],rings[0][i]]:st.add_vertex(v)
	st.generate_normals();var mesh=st.commit();_mesh_cache[sk]=mesh;return mesh
func _shape(parent:Node3D,size:Vector3,at:Vector3,color:Color,kind:String="wood")->MeshInstance3D:
	var m=MeshInstance3D.new();m.mesh=_bevel(size);m.material_override=_material(kind,color);parent.add_child(m);m.position=at;return m
# Turned annular geometry; hole is physically absent, not a black decal.
func _ring(parent:Node3D,outer:float,inner:float,height:float,at:Vector3,color:Color,kind:String="wood")->MeshInstance3D:
	var key="%f/%f/%f"%[outer,inner,height]
	var mesh
	if _mesh_cache.has(key):mesh=_mesh_cache[key]
	else:
		var surf=SurfaceTool.new();surf.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings=[[outer*.94,-height*.5],[outer,-height*.32],[outer,height*.32],[outer*.94,height*.5],[inner,height*.5],[inner,-height*.5]]
		for q in rings.size():
			var r0=rings[q];var r1=rings[(q+1)%rings.size()]
			for i in 40:
				var a=i*TAU/40.;var b=(i+1)*TAU/40.
				var v0=Vector3(cos(a)*r0[0],r0[1],sin(a)*r0[0]);var v1=Vector3(cos(b)*r0[0],r0[1],sin(b)*r0[0])
				var v2=Vector3(cos(a)*r1[0],r1[1],sin(a)*r1[0]);var v3=Vector3(cos(b)*r1[0],r1[1],sin(b)*r1[0])
				for v in [v0,v3,v2,v0,v1,v3]:surf.add_vertex(v)
		surf.generate_normals();mesh=surf.commit();_mesh_cache[key]=mesh
	var m=MeshInstance3D.new();m.mesh=mesh;m.material_override=_material(kind,color);parent.add_child(m);m.position=at;return m
func _cyl(parent:Node3D,r:float,h:float,at:Vector3,color:Color,kind:String="wood")->MeshInstance3D:
	var mesh=CylinderMesh.new();mesh.top_radius=r;mesh.bottom_radius=r;mesh.height=h;mesh.radial_segments=32
	var m=MeshInstance3D.new();m.mesh=mesh;m.material_override=_material(kind,color);parent.add_child(m);m.position=at;return m
func _number(parent:Node3D,num:int,cell:float,_y:float):
	var mesh:MeshInstance3D
	for child in parent.get_children():
		if child is MeshInstance3D:mesh=child;break
	if mesh==null:return
	var key="%d/%f"%[num,cell]
	if _numbers.has(key):mesh.material_override=_numbers[key];return
	if _number_shader==null:
		_number_shader=Shader.new();_number_shader.code="""shader_type spatial;
		uniform sampler2D ink : source_color, filter_linear;
		uniform vec2 stamp;
		uniform float width=.08;
		uniform vec4 tone:source_color=vec4(.76,.60,.39,1.);
		varying vec3 model_pos;
		varying vec3 model_normal;
		uniform sampler2D grain:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
		uniform sampler2D bump:hint_normal,repeat_enable,filter_linear_mipmap;
		uniform bool has_grain=false;
		varying vec3 vx;varying vec3 vy;varying vec3 vz;
			void vertex(){model_pos=VERTEX;model_normal=NORMAL;vx=normalize(MODELVIEW_MATRIX[0].xyz);vy=normalize(MODELVIEW_MATRIX[1].xyz);vz=normalize(MODELVIEW_MATRIX[2].xyz);}
		void fragment(){
			vec2 local=model_pos.xz/width+vec2(.5);
			vec2 uv=model_pos.xz*4.+vec2(.5)+stamp*.113;
			vec3 n=abs(model_normal);
			if(n.x>n.y&&n.x>n.z)uv=model_pos.zy*4.+vec2(.5)+stamp*.113;
			else if(n.z>n.y)uv=model_pos.xy*4.+vec2(.5)+stamp*.113;
			float l=.5;vec3 sample_n=vec3(0.,0.,1.);
			if(has_grain){vec3 rgb=texture(grain,uv).rgb;l=dot(rgb,vec3(.299,.587,.114));sample_n=texture(bump,uv).xyz*2.-1.;}
			vec3 wood=tone.rgb*clamp(.38+.85*l,.38,.91);
			float letter=texture(ink,(stamp+local)/5.).a*smoothstep(.35,.8,model_normal.y);
			ALBEDO=mix(wood,vec3(.11,.065,.028),letter);
			ROUGHNESS=mix(clamp(.53+.24*(1.-l),.52,.79),.88,letter);
			vec3 perturb=vx*sample_n.x+vz*sample_n.y;
			if(n.x>n.y&&n.x>n.z)perturb=vz*sample_n.x+vy*sample_n.y;
			else if(n.z>n.y)perturb=vx*sample_n.x+vy*sample_n.y;
			NORMAL=normalize(NORMAL+.14*(perturb-NORMAL*dot(NORMAL,perturb)));
		}"""
	var mat=ShaderMaterial.new();mat.shader=_number_shader;mat.set_shader_parameter("ink",_number_texture)
	mat.set_shader_parameter("stamp",Vector2((num-1)%5,(num-1)/5));mat.set_shader_parameter("width",cell)
	mat.set_shader_parameter("has_grain",_wood_color!=null and _wood_normal!=null)
	if _wood_color!=null:mat.set_shader_parameter("grain",_wood_color)
	if _wood_normal!=null:mat.set_shader_parameter("bump",_wood_normal)
	mat.set_shader_parameter("tone",Color("#cfb080") if num%2 else Color("#bc9966"));mesh.material_override=mat;_numbers[key]=mat
func _node(id:String,at:Vector3)->Node3D:
	var n=Node3D.new();_world.add_child(n);n.position=at;n.set_meta("pick",id);_moving_parts[id]=n;return n
func _pickbox(parent:Node3D,id:String,dim:Vector3,offset:Vector3=Vector3.ZERO):
	parent.set_meta("pick",id);parent.set_meta("box",AABB(offset-dim*.5,dim))
func _board(w:float,d:float,rails:bool=true,gate:float=0.,deck:bool=true):
	_shape(_world,Vector3(w+.035,.026,d+.035),Vector3(0,-.013,0),Color("#70472c"))
	if deck:_shape(_world,Vector3(w,.008,d),Vector3(0,.001,0),Color("#bd986b"))
	if rails:
		for side in [-1,1]:
			_shape(_world,Vector3(.013,.023,d+.022),Vector3(side*(w*.5+.006),.012,0),Color("#5e3826"))
			if side>0 and gate>0.:
				var lip=(w-gate)*.5
				for e in [-1,1]:_shape(_world,Vector3(lip,.023,.013),Vector3(e*(gate*.5+lip*.5),.012,d*.5+.006),Color("#5e3826"))
			else:_shape(_world,Vector3(w,.023,.013),Vector3(0,.012,side*(d*.5+.006)),Color("#5e3826"))
func _center(x:float,y:float,w:int,h:int)->Vector3:return Vector3((x-(w-1)*.5)*_board_cell,.015,(y-(h-1)*.5)*_board_cell)
func _geometry_key(v:Dictionary)->String:
	var key=[game,v.variant,extent.x,extent.y]
	match game:
		"fifteen","hanoi":key.append(v.n)
		"klotski":
			key.append([v.w,v.h,v.goal])
			for b in v.blocks:key.append([b.w,b.h])
		"peg_solitaire":key.append([v.holes,v.get("ball_material","wood")])
		"soma":key.append(v.target)
	return str(key)
func _cancel(id:String):
	var tween=_tweens.get(id)
	if tween!=null and tween.is_valid():tween.kill()
	_tweens.erase(id)
func _move(id:String,pos:Vector3,animate:bool,arc:float=0.):
	var node:Node3D=_moving_parts.get(id)
	if not is_instance_valid(node):return
	if _destinations.get(id,Vector3.INF).distance_to(pos)<.00001:return
	_cancel(id);_destinations[id]=pos
	var start=node.position
	if not animate or start.distance_to(pos)<.00001:node.position=pos;return
	# Bound to actual node lifetime: a reset/free cannot leave a method
	# running with a deleted capture. A fresh revision cancels any prior move.
	var tween=node.create_tween();_tweens[id]=tween
	if arc>0.:
		tween.tween_method(func(t:float):
			if not is_instance_valid(node):return
			if game=="hanoi":
				var top=maxf(.19,maxf(start.y,pos.y)+.04)
				if t<.25:node.position=Vector3(start.x,lerpf(start.y,top,t*4.),start.z)
				elif t>.75:node.position=Vector3(pos.x,lerpf(top,pos.y,(t-.75)*4.),pos.z)
				else:node.position=Vector3(lerpf(start.x,pos.x,(t-.25)*2.),top,lerpf(start.z,pos.z,(t-.25)*2.))
			else:node.position=start.lerp(pos,t)+Vector3(0,sin(t*PI)*arc,0)
		,0.,1.,.46 if game=="hanoi" else .28)
	else:tween.tween_property(node,"position",pos,.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
func show_view(v:Dictionary,animate:bool=false):
	if _world==null:return
	var previous=observation
	observation=v.duplicate(true)
	var key=_geometry_key(v)
	if key!=_layout_key:
		for id in _tweens.keys():_cancel(id)
		for c in _world.get_children():_world.remove_child(c);c.queue_free()
		_moving_parts.clear();_destinations.clear();_removed_pegs.clear();_soma_meshes.clear();_soma_picks.clear();_goal_floor.clear();_soma_cache="";_soma_piece_cache.clear()
		_preview=null;_layout_key=key
		match game:
			"fifteen":_fifteen()
			"klotski":_klotski()
			"peg_solitaire":_peg()
			"hanoi":_hanoi()
			"soma":_soma()
		for id in _moving_parts:_destinations[id]=_moving_parts[id].position
		return
	match game:
		"fifteen":
			var n=int(v.n)
			for i in v.tiles.size():
				if int(v.tiles[i])!=0:_move("tile:%d"%int(v.tiles[i]),_center(i%n,i/n,n,n),animate)
		"klotski":
			for i in v.blocks.size():
				var b=v.blocks[i];_move("block:%d"%i,_center(b.x+(b.w-1)*.5,b.y+(b.h-1)*.5,int(v.w),int(v.h)),animate)
		"hanoi":
			var stride=extent.x*.27
			for r in 3:
				var y=.015
				for disk in v.rods[r]:
					var id="disk:%d"%int(disk)
					_moving_parts[id].set_meta("rod",r);_move(id,Vector3((r-1)*stride,y,0),animate,.19);y+=.016
		"peg_solitaire":_update_pegs(previous,animate)
		"soma":_update_soma()
	if animate and not _clicks.is_empty() and previous.get("moves",0)!=v.get("moves",0):
		var cue:=2 if game=="peg_solitaire" and v.get("ball_material","wood")!="wood" else 0
		_foley.stream=_clicks[mini(cue,_clicks.size()-1)]
		_foley.volume_db=-18.;_foley.play()
func _fifteen():
	var n=int(observation.n);_board_cell=minf(extent.x,extent.y)*.86/n;_board(_board_cell*n,_board_cell*n)
	for i in observation.tiles.size():
		var a=int(observation.tiles[i])
		if a==0:continue
		var node=_node("tile:%d"%a,_center(i%n,i/n,n,n));var w=_board_cell*.95
		_shape(node,Vector3(w,.017,w),Vector3.ZERO,Color("#d3b88b") if a%2 else Color("#c4a372"))
		_number(node,a,w,.00865);_pickbox(node,"tile:%d"%a,Vector3(w,.026,w))
func _klotski():
	var w=int(observation.w);var h=int(observation.h);_board_cell=minf(extent.x/w,extent.y/h)*.83
	_board(w*_board_cell,h*_board_cell,true,_board_cell*2)
	# Cut-out exit marker is a recessed metal lip below the target cell.
	_shape(_world,Vector3(_board_cell*2,.004,.014),Vector3((observation.goal[0]+1-w*.5)*_board_cell,.014,h*_board_cell*.5),Color("#b09a68"),"metal")
	for i in observation.blocks.size():
		var b=observation.blocks[i];var node=_node("block:%d"%i,_center(b.x+(b.w-1)*.5,b.y+(b.h-1)*.5,w,h))
		var dim=Vector3(b.w*_board_cell-.003,.023,b.h*_board_cell-.003)
		_shape(node,dim,Vector3.ZERO,COLORS[0] if i==0 else (Color("#b49665") if b.w*b.h==2 else Color("#d0b281")))
		_pickbox(node,"block:%d"%i,dim+Vector3(0,.012,0))
func _peg_deck(span:int,triangle:bool):
	var surf=SurfaceTool.new();surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half=_board_cell*.5;var top=.011
	if triangle:
		# Triangle uses a circular ring board around each actual playable hole.
		for p in observation.holes:
			var at=_center(float(p[0])+(4-float(p[1]))*.5,float(p[1]),span,span)
			_ring(_world,_board_cell*.45,_board_cell*.16,.011,Vector3(at.x,.006,at.z),Color("#a97c4a"))
		return
	for y in span:
		for x in span:
			var center=_center(x,y,span,span);center.y=top
			if not [x,y] in observation.holes:
				var a=center+Vector3(-half,0,-half);var b=center+Vector3(half,0,-half)
				var c=center+Vector3(half,0,half);var d=center+Vector3(-half,0,half)
				for v in [a,b,c,a,c,d]:surf.add_vertex(v)
				continue
			for i in 32:
				var t=i*TAU/32.;var u=(i+1)*TAU/32.
				var a=Vector3(cos(t),0,sin(t));var b=Vector3(cos(u),0,sin(u))
				var outer_a=center+a*half/maxf(absf(a.x),absf(a.z))
				var outer_b=center+b*half/maxf(absf(b.x),absf(b.z))
				var inner_a=center+a*_board_cell*.16;var inner_b=center+b*_board_cell*.16
				for v in [inner_a,outer_a,outer_b,inner_a,outer_b,inner_b]:surf.add_vertex(v)
	surf.generate_normals()
	var node=MeshInstance3D.new();node.mesh=surf.commit();node.material_override=_material("wood",Color("#a97c4a"));_world.add_child(node)
func _peg_position(i:int)->Vector3:
	var triangle=Rules.peg_shape(observation.variant)=="triangle";var span=5 if triangle else 7
	var p=observation.holes[i];var x=float(p[0]);var y=float(p[1])
	if triangle:x+=(4-y)*.5
	var at=_center(x,y,span,span);at.y=.011;return at
func _ball_y()->float:return .014+_board_cell*.15
func _ball(parent:Node3D):
	var radius=_board_cell*.235
	var key="ball/%f"%radius
	if not _mesh_cache.has(key):
		# Revolved smooth sphere: same shared lathed geometry for either finish.
		var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for y in 14:
			var a=PI*float(y)/14.;var b=PI*float(y+1)/14.
			for x in 24:
				var p=TAU*float(x)/24.;var q=TAU*float(x+1)/24.
				var u=Vector3(sin(a)*cos(p),cos(a),sin(a)*sin(p));var v=Vector3(sin(a)*cos(q),cos(a),sin(a)*sin(q))
				var w=Vector3(sin(b)*cos(q),cos(b),sin(b)*sin(q));var z=Vector3(sin(b)*cos(p),cos(b),sin(b)*sin(p))
				for n in [u,w,v,u,z,w]:st.set_normal(n);st.add_vertex(n*radius)
		_mesh_cache[key]=st.commit()
	var piece=MeshInstance3D.new();piece.mesh=_mesh_cache[key]
	var finish=str(observation.get("ball_material","brass" if str(observation.variant).ends_with("_metal") else "wood"))
	piece.material_override=_material("wood",Color("#d2a475")) if finish=="wood" else _material("ball_metal",Color("#b8c2c6") if finish=="steel" else Color("#d9ac64"))
	parent.add_child(piece)
func _peg():
	var triangle=Rules.peg_shape(observation.variant)=="triangle";var span=5 if triangle else 7
	_board_cell=minf(extent.x,extent.y)*.8/span;_board(_board_cell*span,_board_cell*span,false,0.,false);_peg_deck(span,triangle)
	# Recessed collection tray with rounded wooden lips, never floating pieces.
	var width=_board_cell*span;var tray_depth=_board_cell*1.78
	var tray_z=width*.5+tray_depth*.5+.006
	_shape(_world,Vector3(width,.015,tray_depth),Vector3(0,-.001,tray_z),Color("#8b6340"))
	_shape(_world,Vector3(width+.006,.021,.009),Vector3(0,.01,tray_z+tray_depth*.5),Color("#755034"))
	for side in [-1,1]:
		_shape(_world,Vector3(.009,.021,tray_depth+.009),Vector3(side*width*.5,.01,tray_z),Color("#755034"))
	for i in observation.holes.size():
		var at=_peg_position(i)
		_ring(_world,_board_cell*.25,_board_cell*.16,.008,at-Vector3(0,.003,0),Color("#805a38"))
		_cyl(_world,_board_cell*.164,.002,Vector3(at.x,.002,at.z),Color("#39271b"),"flat")
		var peg=_node("peg:%d"%i,Vector3(at.x,_ball_y(),at.z))
		_ball(peg)
		peg.rotation.y=float(i)*2.399963
		_pickbox(peg,"peg:%d"%i,Vector3.ONE*_board_cell*.48);peg.visible=bool(observation.pegs[i])
		var spot=_node("hole:%d"%i,at);_pickbox(spot,"hole:%d"%i,Vector3(_board_cell*.64,.012,_board_cell*.64));spot.visible=not bool(observation.pegs[i])
	# Discard objects are prewarmed as part of board build and reused.
	var cols=span*2
	for i in observation.holes.size()-2:
		var x=(i%cols-(cols-1)*.5)*_board_cell*.48
		var discarded=Node3D.new();_world.add_child(discarded)
		discarded.position=Vector3(x,.007+_board_cell*.235,width*.5+.006+_board_cell*(.32+.49*(i/cols)))
		_ball(discarded);_removed_pegs.append(discarded)
	_discard_pegs()
func _discard_pegs():
	var removed=observation.holes.size()-1-observation.pegs.count(true)
	for i in _removed_pegs.size():_removed_pegs[i].visible=i<removed

func _update_pegs(previous:Dictionary,animate:bool):
	var removed=[];var added=[]
	for i in observation.pegs.size():
		var before=bool(previous.pegs[i]);var now=bool(observation.pegs[i])
		if before and not now:removed.append(i)
		elif now and not before:added.append(i)
	var src=-1
	if removed.size()==2 and added.size()==1:
		var dst=observation.holes[added[0]]
		for i in removed:
			var a=observation.holes[i];var mid=observation.holes[removed[1] if i==removed[0] else removed[0]]
			if a[0]+dst[0]==2*mid[0] and a[1]+dst[1]==2*mid[1]:src=i;break
	for i in removed:
		var id="peg:%d"%i;_cancel(id);_moving_parts[id].hide()
		_moving_parts["hole:%d"%i].show()
	for i in added:
		var id="peg:%d"%i;var node:Node3D=_moving_parts[id];var at=_peg_position(i);at.y=_ball_y()
		_moving_parts["hole:%d"%i].hide();node.show()
		if animate and src>=0:
			var start=_peg_position(src);start.y=_ball_y();node.position=start
			_destinations.erase(id);_move(id,at,true,.032)
		else:_cancel(id);node.position=at;_destinations[id]=at
	_discard_pegs()
func _hanoi():
	var stride=extent.x*.27;var max_r=stride*.42
	_board(extent.x*.91,extent.y*.53,false)
	for rod in 3:
		var x=(rod-1)*stride;var tower=_node("rod:%d"%rod,Vector3(x,.012,0))
		_cyl(tower,.006,.15,Vector3(0,.075,0),Color("#9b8353"),"metal")
		_ring(tower,max_r*.99,.007,.006,Vector3(0,.003,0),Color("#6c4a31"))
		var y=.015
		for disk in observation.rods[rod]:
			var r=lerpf(max_r*.36,max_r,float(disk)/int(observation.n));var node=_node("disk:%d"%disk,Vector3(x,y,0))
			_ring(node,r,.008,.015,Vector3.ZERO,COLORS[(int(disk)-1)%COLORS.size()])
			_pickbox(node,"disk:%d"%disk,Vector3(r*2,.018,r*2));node.set_meta("rod",rod);y+=.016
		_pickbox(tower,"rod:%d"%rod,Vector3(stride*.7,.19,stride*.7),Vector3(0,.07,0))
func _cell3(p:Array,step:float)->Vector3:return Vector3((float(p[0])-1.5)*step,.025+(float(p[1])+.5)*step,(float(p[2])-1.)*step+_target_z)
func _goal_wire(offset:int,start_y:int,layers:int):
	var minimum=_cell3([offset,start_y,0],_board_cell)-Vector3.ONE*_board_cell*.5
	var maximum=minimum+Vector3(3,layers,3)*_board_cell
	var mesh=ImmediateMesh.new()
	var mat=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color(.37,.45,.37,.45);mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.surface_begin(Mesh.PRIMITIVE_LINES,mat)
	for axis in 3:
		for a in [0,1]:
			for b in [0,1]:
				var v=minimum;var w=maximum
				var j=(axis+1)%3;var k=(axis+2)%3
				v[j]=lerpf(minimum[j],maximum[j],float(a));w[j]=v[j]
				v[k]=lerpf(minimum[k],maximum[k],float(b));w[k]=v[k]
				mesh.surface_add_vertex(v);mesh.surface_add_vertex(w)
	mesh.surface_end()
	var node=MeshInstance3D.new();node.mesh=mesh;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;_world.add_child(node)
func _soma():
	_board(extent.x*.96,extent.y*.94,false);_board_cell=minf(extent.x,extent.y)*.095;_target_z=-extent.y*.24
	if observation.variant=="stair":
		_goal_wire(0,0,2);_goal_wire(1,2,1)
	else:_goal_wire(0,0,3)
	for j in 9:
		_goal_floor.append(_shape(_world,Vector3(_board_cell*.92,.003,_board_cell*.92),Vector3.ZERO,Color("#a3a68a"),"flat"))
	for i in 7:
		var node=_node("piece:%d"%i,Vector3.ZERO)
		var meshes=[];var picks=[]
		for j in Rules.SHAPES[i].size():
			meshes.append(_shape(node,Vector3.ONE*_board_cell*.974,Vector3.ZERO,COLORS[i]))
			var bit=_node("cell:%d:%d"%[i,j],Vector3.ZERO);_pickbox(bit,"piece:%d"%i,Vector3.ONE*_board_cell);picks.append(bit)
		_soma_meshes[i]=meshes;_soma_picks[i]=picks
	for layer in 3:
		var at=Vector3(extent.x*.42,.013,_target_z+(-1+layer)*.06);var control=_node("layer:%d"%layer,at)
		_shape(control,Vector3(.035,.015,.045),Vector3.ZERO,Color("#d8ad67") if layer==_selected_layer else Color("#825837"))
		_number(control,layer+1,.04,.008);_pickbox(control,"layer:%d"%layer,Vector3(.041,.025,.048))
	for axis in 3:
		var at=Vector3(-extent.x*.43,.012,_target_z+(-1+axis)*.06);var control=_node("rotate:%d"%axis,at)
		_ring(control,.018,.006,.007,Vector3.ZERO,Color("#a38347"),"metal")
		_number(control,axis+1,.037,.005);_pickbox(control,"rotate:%d"%axis,Vector3(.048,.025,.048))
	_update_soma()
func _update_soma():
	var key=str([observation.pieces,_selected,_selected_rot,_selected_layer])
	if key==_soma_cache:return
	_soma_cache=key
	var j=0
	for q in observation.target:
		if int(q[1])!=_selected_layer:continue
		var at=_cell3(q,_board_cell);at.y=.007
		if j<_goal_floor.size():_goal_floor[j].position=at;_goal_floor[j].show();j+=1
	for k in range(j,_goal_floor.size()):_goal_floor[k].hide()
	for i in 7:
		var piece=observation.pieces[i]
		var piece_key=str([piece,_selected_rot if i==_selected else 0])
		if _soma_piece_cache.get(i,"")==piece_key:continue
		_soma_piece_cache[i]=piece_key
		var row=i/4;var col=i%4
		var at=Vector3((float(col)-1.5 if row==0 else float(col)-1.)*extent.x*.233,.024,extent.y*(.11+float(row)*.235))
		var node:Node3D=_moving_parts["piece:%d"%i]
		node.position=Vector3.ZERO if piece.placed else at
		var rs=observation.get("orientations",[])[i] if observation.get("orientations",[]).size()==7 else Rules.orientations(i)
		var rot=int(piece.rot) if piece.placed else (_selected_rot if i==_selected else 0)
		var cs=rs[rot].duplicate(true)
		if piece.placed:
			for q in cs:
				for axis in 3:q[axis]+=int(piece.at[axis])
		var xmax=0;var zmax=0
		for q in cs:xmax=maxi(xmax,q[0]);zmax=maxi(zmax,q[2])
		var scale=_board_cell
		for k in cs.size():
			var q=cs[k]
			var pos=_cell3(q,scale) if piece.placed else Vector3(q[0]*scale,q[1]*scale+scale*.5,q[2]*scale)-Vector3(scale*xmax*.5,0.,scale*zmax*.5)
			_soma_meshes[i][k].position=pos;_soma_picks[i][k].position=node.position+pos
	for layer in 3:
		_moving_parts["layer:%d"%layer].scale=Vector3.ONE*(1.12 if layer==_selected_layer else 1.)
func _ray(px:Vector2)->Array:
	if not is_instance_valid(camera):return []
	var a=to_local(camera.project_ray_origin(px));var b=to_local(camera.project_ray_origin(px)+camera.project_ray_normal(px)*20.)
	return [a,b]
func _hit(px:Vector2)->Dictionary:
	var ray=_ray(px)
	if ray.is_empty():return {}
	var near=INF;var out={}
	for id in _moving_parts:
		var node=_moving_parts[id]
		if not node.visible or not node.has_meta("box"):continue
		var start=node.to_local(to_global(ray[0]));var end=node.to_local(to_global(ray[1]));var box:AABB=node.get_meta("box")
		var intersection=box.intersects_segment(start,end)
		if intersection==null:continue
		var at=node.to_global(intersection);var dist=at.distance_to(camera.project_ray_origin(px))
		if dist<near:near=dist;out={"id":str(node.get_meta("pick",id)),"node":node}
	return out
func _floor(px:Vector2,y:float=.02)->Vector3:
	var r=_ray(px)
	if r.is_empty():return Vector3.INF
	var d=r[1]-r[0]
	if absf(d.y)<.00001:return Vector3.INF
	return r[0]+d*((y-r[0].y)/d.y)
func pointer_press(px:Vector2)->bool:
	for id in _tweens.keys():
		_cancel(id)
		if _moving_parts.has(id) and _destinations.has(id):_moving_parts[id].position=_destinations[id]
	var hit=_hit(px);_pressed=str(hit.get("id",""));_press_pos=px;_dragging=false;_last_world=_floor(px)
	_drag_positions.clear()
	for id in _moving_parts:_drag_positions[id]=_moving_parts[id].position
	_selected_disk=""
	if game=="hanoi" and _pressed.begins_with("disk:"):
		var id=int(_pressed.get_slice(":",1));var disk=_moving_parts.get(_pressed)
		if disk!=null:
			var r=int(disk.get_meta("rod",-1))
			if r>=0 and int(observation.rods[r].back())==id:_selected_disk=_pressed
			else:_pressed=""
	if _pressed.begins_with("piece:"):
		var i=int(_pressed.get_slice(":",1))
		if _selected!=i:_selected=i;_selected_rot=int(observation.pieces[i].rot)
	return not _pressed.is_empty()
func pointer_drag(px:Vector2,delta:Vector2)->bool:
	if _pressed.is_empty():return false
	_dragging=_dragging or px.distance_to(_press_pos)>10.
	if _dragging and game=="hanoi" and not _selected_disk.is_empty():
		var at=_floor(px,.19)
		if at.is_finite():_moving_parts[_selected_disk].position=at
	elif _dragging and game in ["fifteen","klotski"]:
		var at=_floor(px);var start=_floor(_press_pos)
		if at.is_finite() and start.is_finite():
			var d=at-start
			for a in observation.actions:
				if game=="fifteen" and a.args!=[int(_pressed.get_slice(":",1))]:continue
				if game=="klotski" and int(a.args[0])!=int(_pressed.get_slice(":",1)):continue
				var direction=Vector3.ZERO
				if game=="fifteen":
					var blank=observation.tiles.find(0);var tile=observation.tiles.find(a.args[0]);var n=int(observation.n)
					direction=Vector3(signi(blank-tile),0,0) if blank/n==tile/n else Vector3(0,0,signi(blank-tile))
				else:direction=Vector3(a.args[1],0,a.args[2])
				if d.dot(direction)<=0.:continue
				var amount=clampf(d.dot(direction),0.,_board_cell)
				if game=="fifteen":
					var blank=observation.tiles.find(0);var tile=observation.tiles.find(a.args[0]);var step=signi(tile-blank) if blank/int(observation.n)==tile/int(observation.n) else signi(tile-blank)*int(observation.n)
					for i in range(blank+step,tile+step,step):
						var key="tile:%d"%observation.tiles[i]
						_moving_parts[key].position=_drag_positions[key]+direction*amount
				else:_moving_parts[_pressed].position=_drag_positions[_pressed]+direction*amount
				break
	if game=="soma" and _selected>=0 and _pressed.begins_with("piece:"):
		if is_instance_valid(_preview):_preview.queue_free()
		_preview=Node3D.new();_world.add_child(_preview)
		var at=_floor(px,.025+_selected_layer*_board_cell)
		if at.is_finite():
			_preview.position=at
			var rs=Rules.orientations(_selected)
			for q in rs[_selected_rot]:
				_shape(_preview,Vector3.ONE*_board_cell*.96,Vector3(q[0],q[1],q[2])*_board_cell,COLORS[_selected])
	return true
func _apply(type:String,args:Array):
	action_requested.emit(Rules._action(type,args,""))
func pointer_release(px:Vector2,duration_ms:int)->bool:
	if _pressed.is_empty():return false
	var tag=_pressed;_pressed="";var shift=px-_press_pos
	for id in _drag_positions:
		if _moving_parts.has(id):_moving_parts[id].position=_drag_positions[id]
	_drag_positions.clear()
	var target=_hit(px);var dst=str(target.get("id",""))
	if is_instance_valid(_preview):_preview.queue_free();_preview=null
	match game:
		"fifteen":
			var tile=int(tag.get_slice(":",1))
			for a in observation.actions:
				if a.args==[tile]:action_requested.emit(a);break
		"klotski":
			var i=int(tag.get_slice(":",1));var start=_floor(_press_pos);var finish=_floor(px)
			if start.is_finite() and finish.is_finite():
				var d=finish-start
				if d.length()>.012:_apply("slide",[i,signi(roundi(d.x*1000)) if absf(d.x)>absf(d.z) else 0,signi(roundi(d.z*1000)) if absf(d.z)>=absf(d.x) else 0])
		"peg_solitaire":
			if tag.begins_with("peg:"):_selected=int(tag.get_slice(":",1))
			if dst.begins_with("hole:") and _selected>=0:
				var j=int(dst.get_slice(":",1))
				for a in observation.actions:
					if a.args[0]==_selected and a.args[2]==j:action_requested.emit(a);_selected=-1;break
		"hanoi":
			var src=-1
			if tag.begins_with("rod:"):src=int(tag.get_slice(":",1))
			elif tag.begins_with("disk:"):
				var n=_moving_parts.get(tag)
				if n!=null:src=int(n.get_meta("rod",-1))
			if _selected_rods<0:_selected_rods=src
			var d=-1
			if dst.begins_with("rod:"):d=int(dst.get_slice(":",1))
			elif dst.begins_with("disk:"):
				var n=_moving_parts.get(dst)
				if n!=null:d=int(n.get_meta("rod",-1))
			if d>=0 and _selected_rods>=0 and d!=_selected_rods:_apply("lift",[_selected_rods,d]);_selected_rods=-1
		"soma":
			if tag.begins_with("rotate:") and _selected>=0:
				_selected_rot=Rules.rotate_index(_selected,_selected_rot,int(tag.get_slice(":",1)))
				show_view(observation);return true
			if tag.begins_with("layer:"):
				_selected_layer=int(tag.get_slice(":",1));show_view(observation);return true
			if _selected>=0:
				if not _dragging:
					if duration_ms>=650 and observation.pieces[_selected].placed:_apply("remove",[_selected])
					else:_selected_rot=(_selected_rot+1)%Rules.orientations(_selected).size();show_view(observation)
				else:
					var at=_floor(px,.025+(_selected_layer+.5)*_board_cell)
					if at.is_finite():
						var x=roundi(at.x/_board_cell+1.5);var z=roundi((at.z-_target_z)/_board_cell+1.)
						_apply("place",[_selected,_selected_rot,x,_selected_layer,z])
	return true

