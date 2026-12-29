extends Node3D
signal action_requested(action:Dictionary)
const D=preload("res://scripts/intellectual/robot_domino/domino.gd")
var game=""
var variant=""
var extent=Vector2(1.4,.9)
var camera:Camera3D
var observation={}
var stage:Node3D
var dynamic:Node3D
var targets=[]
var selected=-1
var press=Vector2.ZERO
var pressed=false
var robot:Node3D
var wheels=[]
var arm:Node3D
var claw:Node3D
var objects={}
var editor:TextEdit
var monitor:SubViewport
var console_screen:MeshInstance3D
var readout:TextEdit
var focus_console=false
var _terrain_hash=0
var _mesh_cache={}
var _mats={}
var _previous_chain=0
var _previous_bone=0
var _previous_round=0
var _last_switches=[]
var _grip_fingers=[]
var _leds=[]
func _sound(path:String,pos:Vector3):
	if not ResourceLoader.exists(path):return
	var node=AudioStreamPlayer3D.new();node.stream=load(path);node.unit_size=.45;node.max_distance=5.;node.volume_db=-12.;add_child(node);node.position=pos;node.finished.connect(node.queue_free);node.play()

func setup(g:String,v:String,e:Vector2,c:Camera3D)->void:
	game=g;variant=v;extent=e;camera=c
	stage=Node3D.new();add_child(stage);dynamic=Node3D.new();add_child(dynamic)
	set_process_unhandled_key_input(true)
func _mat(c:Color,metal:float=0.)->StandardMaterial3D:
	var key=str(c)+str(metal)
	if _mats.has(key):return _mats[key]
	var m=StandardMaterial3D.new();m.albedo_color=c;m.metallic=metal;m.roughness=.51 if metal>0 else .7;_mats[key]=m;return m
func _mesh(parent:Node3D,m:Mesh,pos:Vector3,c:Color,metal:float=0.)->MeshInstance3D:
	var obj=MeshInstance3D.new();obj.mesh=m;obj.material_override=_mat(c,metal);parent.add_child(obj);obj.position=pos;return obj
func _box(parent:Node3D,size:Vector3,pos:Vector3,c:Color,metal:float=0.)->MeshInstance3D:
	var m=BoxMesh.new();m.size=size;return _mesh(parent,m,pos,c,metal)
func _cyl(parent:Node3D,r:float,h:float,pos:Vector3,c:Color)->MeshInstance3D:
	var m=CylinderMesh.new();m.top_radius=r;m.bottom_radius=r;m.height=h;m.radial_segments=24;return _mesh(parent,m,pos,c)
func _label(parent:Node3D,text:String,pos:Vector3,px:int=45,color:Color=Color.WHITE)->Label3D:
	var l=Label3D.new();l.text=text;l.font_size=px;l.pixel_size=.00032;l.modulate=color;l.no_depth_test=false;l.outline_size=4;parent.add_child(l);l.position=pos;l.rotation.x=-PI/2;return l
func _clear(node:Node):
	for c in node.get_children():node.remove_child(c);c.queue_free()
func _bevel()->ArrayMesh:
	if _mesh_cache.has("domino"):return _mesh_cache.domino
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings=[]
	for row in [[0.,.9],[.14,1.],[.86,1.],[1.,.9]]:
		var ring=[];var r=float(row[1])
		for p in [Vector2(-.82,-.5),Vector2(.82,-.5),Vector2(1.,-.32),Vector2(1.,.32),Vector2(.82,.5),Vector2(-.82,.5),Vector2(-1.,.32),Vector2(-1.,-.32)]:ring.append(Vector3(p.x*r,float(row[0]),p.y*r))
		rings.append(ring)
	for j in range(3):
		for i in range(8):
			var k=(i+1)%8
			for v in [rings[j][i],rings[j+1][i],rings[j+1][k],rings[j][i],rings[j+1][k],rings[j][k]]:st.add_vertex(v)
	for j in [0,3]:
		for i in range(1,7):
			var tri=[rings[j][0],rings[j][i],rings[j][i+1]]
			if j==0:tri.reverse()
			for v in tri:st.add_vertex(v)
	st.generate_normals();var mesh=st.commit();_mesh_cache.domino=mesh;return mesh
const PIP_POS={0:[],1:[[0,0]],2:[[-1,-1],[1,1]],3:[[-1,-1],[0,0],[1,1]],4:[[-1,-1],[-1,1],[1,-1],[1,1]],5:[[-1,-1],[-1,1],[0,0],[1,-1],[1,1]],6:[[-1,-1],[-1,0],[-1,1],[1,-1],[1,0],[1,1]]}
func _tile(parent:Node3D,id:int,pos:Vector3,width:float,angle:float=0.,back:=false)->Node3D:
	var node=Node3D.new();parent.add_child(node);node.position=pos;node.rotation.y=angle
	var mesh=_mesh(node,_bevel(),Vector3.ZERO,Color("#d7cdb5") if not back else Color("#37584e"));mesh.scale=Vector3(width*.5,width*.13,width*.5)
	if not back and id>=0:
		_box(node,Vector3(width*.017,width*.009,width*.42),Vector3(0,width*.132,0),Color("#49413b"))
		var p=D.pair(id)
		for j in range(2):
			for dot in PIP_POS[p[j]]:
				_cyl(node,width*.046,width*.013,Vector3((-.25 if j==0 else .25)*width+float(dot[0])*width*.108,width*.132,float(dot[1])*width*.112),Color("#171a18"))
	else:
		_box(node,Vector3(width*.82,width*.01,width*.38),Vector3(0,width*.132,0),Color("#5b7c69"))
	return node
func _target(pos:Vector3,r:float,payload:Dictionary):
	targets.append({"pos":pos,"radius":r,"action":payload})
func _command(text:String,pos:Vector3,action:Dictionary,r=.07):
	_box(dynamic,Vector3(r*2,.012,r*.8),pos,Color("#304c44"))
	_label(dynamic,text,pos+Vector3(0,.01,0),40,Color("#f0e2b9"));_target(pos,r,action)
func show_view(o:Dictionary,animate:bool=false)->void:
	if stage==null:return
	observation=o.duplicate(true);targets.clear()
	if game=="domino":_domino(o,animate)
	else:_robot(o,animate)
func _domino(o:Dictionary,animate:bool):
	_clear(stage);_clear(dynamic)
	_box(stage,Vector3(extent.x,.038,extent.y),Vector3(0,-.02,0),Color("#5a4434"))
	var w=minf(extent.x/19.,extent.y/13.)
	var center=Vector3(0,.003,0);var side_counts=[0,0,0,0]
	var dirs=[Vector3(-1,0,0),Vector3(1,0,0),Vector3(0,0,-1),Vector3(0,0,1)]
	var tips=[center+dirs[0]*w*.51,center+dirs[1]*w*.51,center+dirs[2]*w*.3,center+dirs[3]*w*.3]
	for idx in range(o.chain.size()):
		var row=o.chain[idx]
		var side=int(row.side);var angle=0.;var p=center
		if side>=0:
			var dir:Vector3=dirs[side];var count=int(side_counts[side]);angle=atan2(-dir.z,dir.x)
			if D.pair(row.tile)[0]!=row.match:angle+=PI
			p=tips[side]+dir*w*.5;tips[side]+=dir*w*1.03;side_counts[side]+=1
			# Physical chain turns inwards at limits, preserving the end contact.
			if absf(tips[side].x)>extent.x*.40 or absf(tips[side].z)>extent.y*.31:
				dirs[side]=Vector3(-dir.z,0,dir.x)
		if idx==int(o.get("spinner",-1)):
			var along=Vector3(cos(angle),0,-sin(angle))
			dirs[2]=Vector3(-along.z,0,along.x);dirs[3]=-dirs[2]
			tips[2]=p+dirs[2]*w*.27;tips[3]=p+dirs[3]*w*.27
		var tile=_tile(stage,int(row.tile),p,w,angle,bool(row.get("closed",false)))
		if animate and idx==o.chain.size()-1 and o.chain.size()>_previous_chain:_sound("res://assets/audio/jobs/guard/raccoon/pressure/wood_knock_a.ogg",p)
		if animate and row==o.chain.back():
			tile.position+=Vector3(0,.045,.02);create_tween().tween_property(tile,"position",p,.18)
	for i in range(o.hands.size()):
		var h:Array=o.hands[i];var span=minf(w*.83,extent.x*.77/maxi(1,h.size()))
		var x0=-span*(h.size()-1)*.5;var z=extent.y*.42 if i==o.seat else -extent.y*.43+float(posmod(i-o.seat,o.hands.size())-1)*w*.55
		for j in range(h.size()):
			var c=int(h[j]);var p=Vector3(x0+j*span,.006,z)
			_tile(stage,c,p,w,PI/2,i!=o.seat)
			if i==o.seat:
				if c==selected:_label(stage,"▲",p+Vector3(0,.018,w*.6),36,Color("#f0bf57"))
				_target(p,w*.48,{"type":"select","tile":c})
	for j in range(mini(12,int(o.bone_count))):_tile(stage,-1,Vector3(extent.x*.44,.005+j*w*.135,-extent.y*.03),w,PI/2,true)
	for a in o.actions:
		if a.type=="place" and int(a.tile)==selected:
			var s=int(a.side);var p=center if s<0 else tips[s]+dirs[s]*w*.5
			if a.get("closed",false):p+=Vector3(0,0,w*.7)
			_label(dynamic,"×" if a.get("closed",false) else "↓",p+Vector3(0,.025,0),55,Color("#e4c15c"));_target(p,w*.42,a)
		if a.type=="multi" and selected>=0 and a.moves.any(func(m):return int(m.tile)==selected):_command("Дубли",Vector3(-extent.x*.39,.006,extent.y*.29),a,.09)
		if a.type in ["draw","pass","next_round"]:_command(a.label,Vector3(extent.x*.39,.006,extent.y*.29),a,.09)
	if animate and (o.bone_count<_previous_bone or o.round>_previous_round):_sound("res://assets/audio/jobs/guard/foley/drawer_contact.ogg",Vector3(extent.x*.4,0,0))
	_previous_chain=o.chain.size();_previous_bone=o.bone_count;_previous_round=o.round
	_label(stage,"Сдача "+str(o.round)+"   Счёт "+str(o.scores),Vector3(-extent.x*.22,.012,-extent.y*.30),40)
func _robot_build(o:Dictionary):
	_clear(stage);_clear(dynamic);objects.clear();wheels.clear();_grip_fingers.clear();_leds.clear()
	var map:Dictionary=o.map;var unit=minf(extent.x*.65/map.w,extent.y*.92/map.h);var origin=Vector3(-extent.x*.15,0,0)
	_terrain_hash=hash(map.cells)
	var cols={"floor":Color("#b4ad97"),"wall":Color("#626b68"),"line":Color("#272a29"),"red":Color("#a64b37"),"green":Color("#668d5f"),"blue":Color("#4a7898")}
	for z in range(map.h):
		for x in range(map.w):
			var kind=str(map.cells[z*map.w+x]);var p=origin+Vector3((x-map.w*.5+.5)*unit,0,(z-map.h*.5+.5)*unit)
			var floor_obj=_box(stage,Vector3(unit*.96,unit*.12,unit*.96),p-Vector3(0,unit*.05,0),cols.get(kind,Color.GRAY))
			if kind=="wall":_box(stage,Vector3(unit*.94,unit*.72,unit*.94),p+Vector3(0,unit*.36,0),cols.wall)
	var goal=origin+Vector3((map.exit[0]-map.w*.5+.5)*unit,.007,(map.exit[1]-map.h*.5+.5)*unit);_label(stage,"EXIT",goal,38,Color("#f9e995"))
	robot=Node3D.new();stage.add_child(robot)
	var shell=_mesh(robot,_bevel(),Vector3(0,unit*.09,0),Color("#d8a547"),.25);shell.scale=Vector3(unit*.31,unit*.21,unit*.45)
	_box(robot,Vector3(unit*.38,unit*.12,unit*.35),Vector3(-unit*.06,unit*.35,0),Color("#354149"),.3)
	for side in [-1,1]:
		var wheel=_cyl(robot,unit*.19,unit*.105,Vector3(0,unit*.19,float(side)*unit*.24),Color("#262a2b"));wheel.rotation.x=PI/2;wheels.append(wheel)
		_cyl(robot,unit*.095,unit*.025,Vector3(0,unit*.19,float(side)*unit*.304),Color("#b0b9be")).rotation.x=PI/2
	for side in [-1,1]:_cyl(robot,unit*.065,unit*.07,Vector3(unit*.31,unit*.20,float(side)*unit*.13),Color("#91cacd")).rotation.z=PI/2
	arm=Node3D.new();robot.add_child(arm);arm.position=Vector3(unit*.14,unit*.35,0)
	_box(arm,Vector3(unit*.37,unit*.077,unit*.11),Vector3(unit*.16,0,0),Color("#b98c45"),.4)
	claw=Node3D.new();arm.add_child(claw);claw.position=Vector3(unit*.35,0,0)
	for side in [-1,1]:_grip_fingers.append(_box(claw,Vector3(unit*.18,unit*.05,unit*.052),Vector3(unit*.055,0,float(side)*unit*.12),Color("#545c60"),.5))
	for x in [-1,1]:
		for z in [-1,1]:_cyl(robot,unit*.027,unit*.017,Vector3(x*unit*.225,unit*.314,z*unit*.15),Color("#b9c1c4"))
	for j in range(4):_leds.append(_cyl(robot,unit*.029,unit*.022,Vector3(-unit*.17+j*unit*.08,unit*.421,0),Color("#3b5147")))
	robot.set_meta("unit",unit);robot.set_meta("origin",origin)
	for obj in map.objects:objects[int(obj.id)]=_box(stage,Vector3.ONE*unit*.34,Vector3.ZERO,cols[["red","green","blue"][int(obj.color)-2]])
	_build_terminal(o)
func _build_terminal(o:Dictionary):
	var p=Vector3(extent.x*.34,.02,0)
	_box(stage,Vector3(extent.x*.26,.03,extent.y*.76),p,Color("#404744"),.35)
	monitor=SubViewport.new();monitor.size=Vector2i(640,760);monitor.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE;monitor.disable_3d=true;stage.add_child(monitor)
	var ui=VBoxContainer.new();monitor.add_child(ui);ui.size=Vector2(640,760)
	var lbl=Label.new();lbl.text="BEAVER ROBOT CONTROLLER / R16";lbl.add_theme_font_size_override("font_size",26);ui.add_child(lbl)
	editor=TextEdit.new();editor.text=str(o.program);editor.custom_minimum_size=Vector2(640,430);editor.add_theme_font_size_override("font_size",24);ui.add_child(editor)
	readout=TextEdit.new();readout.editable=false;readout.custom_minimum_size=Vector2(640,265);readout.add_theme_font_size_override("font_size",20);ui.add_child(readout)
	var mesh=PlaneMesh.new();mesh.size=Vector2(extent.x*.24,extent.y*.66);console_screen=MeshInstance3D.new();stage.add_child(console_screen);console_screen.mesh=mesh;console_screen.position=p+Vector3(0,.018,-extent.y*.015)
	var mat=StandardMaterial3D.new();mat.albedo_texture=monitor.get_texture();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;console_screen.material_override=mat
func _robot(o:Dictionary,animate:bool):
	if not is_instance_valid(robot) or _terrain_hash!=hash(o.map.cells):_robot_build(o)
	_clear(dynamic)
	var u=float(robot.get_meta("unit"));var origin:Vector3=robot.get_meta("origin");var map=o.map
	var target=origin+Vector3((float(o.x)-map.w*.5)*u,.003,(float(o.z)-map.h*.5)*u)
	if animate:
		var tween=create_tween();tween.tween_property(robot,"position",target,.085);tween.parallel().tween_property(robot,"rotation:y",-float(o.angle),.085)
	else:robot.position=target;robot.rotation.y=-float(o.angle)
	for i in range(wheels.size()):wheels[i].rotation.z=float(o.left_odometer if i==0 else o.right_odometer)/.19
	arm.rotation.z=float(o.arm)*.75-.25
	for i in range(_grip_fingers.size()):_grip_fingers[i].position.z=(-1. if i==0 else 1.)*u*lerpf(.13,.054,float(o.io.GRIP)/100.)
	for i in range(_leds.size()):_leds[i].material_override=_mat(Color("#7fff82") if int(o.io["LED"+str(i)]) else Color("#385344"))
	var switches=[]
	for i in range(4):switches.append(o.io["SWITCH"+str(i)])
	if not _last_switches.is_empty() and switches!=_last_switches:_sound("res://assets/audio/jobs/guard/foley/button_1.ogg",target)
	_last_switches=switches
	for obj in map.objects:
		if objects.has(int(obj.id)):objects[int(obj.id)].position=origin+Vector3((float(obj.x)-map.w*.5)*u,u*(.35 if obj.held else .17),(float(obj.z)-map.h*.5)*u)
	if is_instance_valid(readout):
		if not focus_console and editor.text!=str(o.program):editor.text=str(o.program)
		var registers=[]
		for j in range(16):registers.append("R%d=%d"%[j,int(o.registers["R"+str(j)])])
		var lines=[]
		for j in range(0,256,8):lines.append("%03d: %s"%[j,str(o.memory.slice(j,j+8))])
		var text="PC %s / CLK %s / I %s\nDIST %s COLOR %s BUMP %s\n%s\nSTACK %s\n%s\n%s"%[o.pc,o.clock,o.instructions,o.io.DIST,o.io.COLOR,o.io.BUMPER," ".join(registers),str(o.stack),"\n".join(lines),o.fault]
		if readout.text!=text:
			var scroll=readout.scroll_vertical;readout.text=text;readout.scroll_vertical=scroll
	var j=0
	for a in o.actions:
		if a.type=="edit_cell":
			var origin_:Vector3=robot.get_meta("origin")
			for mz in range(o.map.h):
				for mx in range(o.map.w):
					var p=origin_+Vector3((mx-map.w*.5+.5)*u,0,(mz-map.h*.5+.5)*u)
					var kind_=str(map.cells[mz*map.w+mx])
					var k=["floor","wall","line","red","green","blue"];var edit=a.duplicate();edit.x=mx;edit.z=mz;edit.kind=k[(k.find(kind_)+1)%k.size()]
					_target(p,u*.42,edit)
		elif a.type in ["program","run","pause","step","reset"]:
			_command({"program":"Загрузить","run":"ПУСК","pause":"ПАУЗА","step":"ТАКТ","reset":"СБРОС"}[a.type],Vector3(-extent.x*.38+j*extent.x*.117,.006,extent.y*.47),a,extent.x*.052);j+=1
		elif a.type=="switch":_command("S"+str(a.index)+" "+str(o.io["SWITCH"+str(a.index)]),Vector3(-extent.x*.38+float(a.index)*extent.x*.117,.006,-extent.y*.48),a,extent.x*.052)
func _plane(px:Vector2)->Variant:
	if not is_instance_valid(camera):return null
	var a=to_local(camera.project_ray_origin(px));var b=to_local(camera.project_ray_origin(px)+camera.project_ray_normal(px)*100.)
	var d=b-a
	if absf(d.y)<.00001:return null
	var t=-a.y/d.y
	return a+d*t if t>=0 else null
func _console_point(px:Vector2)->Variant:
	if not is_instance_valid(console_screen):return null
	var a=console_screen.to_local(camera.project_ray_origin(px));var b=console_screen.to_local(camera.project_ray_origin(px)+camera.project_ray_normal(px)*100.)
	var d=b-a
	if absf(d.y)<.00001:return null
	var t=-a.y/d.y
	if t<0:return null
	var p=a+d*t;var dim=console_screen.mesh.size
	if absf(p.x)>dim.x*.5 or absf(p.z)>dim.y*.5:return null
	return Vector2((p.x/dim.x+.5)*monitor.size.x,(p.z/dim.y+.5)*monitor.size.y)
func pointer_press(px:Vector2)->bool:
	press=px;pressed=true
	if game=="programmable_robot":
		var q=_console_point(px)
		if q!=null:
			focus_console=true
			var e=InputEventMouseButton.new();e.position=q;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true;monitor.push_input(e,true);return true
	focus_console=false
	var p=_plane(px)
	return p!=null and absf(p.x)<=extent.x*.5 and absf(p.z)<=extent.y*.52
func pointer_drag(px:Vector2,delta:Vector2)->bool:
	if not pressed:return false
	if focus_console:
		var q=_console_point(px)
		if q!=null:
			var e=InputEventMouseMotion.new();e.position=q;e.relative=delta;e.button_mask=MOUSE_BUTTON_MASK_LEFT;monitor.push_input(e,true)
	return true
func pointer_release(px:Vector2,duration_ms:int)->bool:
	if not pressed:return false
	pressed=false
	if focus_console:
		var q=_console_point(px)
		if q!=null:
			var e=InputEventMouseButton.new();e.position=q;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=false;monitor.push_input(e,true)
		return true
	var p=_plane(px)
	if p==null:return false
	var best=INF;var picked={}
	for target in targets:
		var d=Vector2(p.x-target.pos.x,p.z-target.pos.z).length()
		if d<float(target.radius) and d<best:best=d;picked=target.action
	if picked.is_empty():return false
	if picked.type=="select":
		selected=int(picked.tile);show_view(observation,false)
	else:
		var a=picked.duplicate()
		if a.type=="program" and is_instance_valid(editor):a.text=editor.text
		selected=-1;action_requested.emit(a)
	return true
func _unhandled_key_input(event:InputEvent)->void:
	if focus_console and is_instance_valid(monitor) and game=="programmable_robot":
		monitor.push_input(event,true);get_viewport().set_input_as_handled()

