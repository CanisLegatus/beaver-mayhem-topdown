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
var _multi_page=0
var _last_debug_line=-1
var _wood:ShaderMaterial
var _felt:ShaderMaterial
var _micro:Texture2D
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
var _live_readout:Label
var _last_mem_hash=-1
var _robot_controls_key=-1
var _pose_tween:Tween
var _robot_static_builds=0
var _robot_control_builds=0
var focus_console=false
var _terrain_hash=0
var _mesh_cache={}
var _mats={}
var _previous_chain=0
var _previous_bone=0
var _previous_round=0
var _last_switches=[]
var _last_grip:=-2
var _recorded_pool:Array[AudioStreamPlayer3D]=[]
var _recorded_bank:Dictionary={}
var _recorded_next:=0
var _grip_fingers=[]
var _leds=[]
func _sound(path:String,pos:Vector3):
	if not _recorded_bank.has(path):
		if not ResourceLoader.exists(path):return
		_recorded_bank[path]=load(path)
	if _recorded_pool.is_empty():
		for i in 3:
			var speaker:=AudioStreamPlayer3D.new();speaker.unit_size=.45;speaker.max_distance=5.;speaker.volume_db=-12.;add_child(speaker);_recorded_pool.append(speaker)
	var speaker:=_recorded_pool[_recorded_next%_recorded_pool.size()];_recorded_next+=1
	speaker.stop();speaker.stream=_recorded_bank[path];speaker.position=pos;speaker.play()

func setup(g:String,v:String,e:Vector2,c:Camera3D)->void:
	game=g;variant=v;extent=e;camera=c
	stage=Node3D.new();add_child(stage);dynamic=Node3D.new();add_child(dynamic)
	set_process_unhandled_key_input(true)
	for path in ["res://assets/audio/jobs/guard/raccoon/pressure/wood_knock_a.ogg","res://assets/audio/jobs/guard/foley/drawer_contact.ogg","res://assets/audio/jobs/guard/foley/button_1.ogg","res://assets/audio/jobs/guard/foley/repair_close.ogg"]:
		if ResourceLoader.exists(path):_recorded_bank[path]=load(path)
	for i in 3:
		var speaker:=AudioStreamPlayer3D.new();speaker.unit_size=.45;speaker.max_distance=5.;speaker.volume_db=-12.;add_child(speaker);_recorded_pool.append(speaker)
func _mat(c:Color,metal:float=0.)->StandardMaterial3D:
	var key=str(c)+str(metal)
	if _mats.has(key):return _mats[key]
	var m=StandardMaterial3D.new();m.albedo_color=c;m.metallic=metal;m.roughness=.47 if metal>0 else .79
	if metal>0.15:
		if _micro==null:
			var noise:=FastNoiseLite.new();noise.seed=84;noise.frequency=.29
			var tex:=NoiseTexture2D.new();tex.width=128;tex.height=128;tex.noise=noise;tex.seamless=true;tex.as_normal_map=true;tex.bump_strength=1.6;_micro=tex
		m.normal_enabled=true;m.normal_texture=_micro;m.normal_scale=.16
	_mats[key]=m;return m
func _mesh(parent:Node3D,m:Mesh,pos:Vector3,c:Color,metal:float=0.)->MeshInstance3D:
	var obj=MeshInstance3D.new();obj.mesh=m;obj.material_override=_mat(c,metal);parent.add_child(obj);obj.position=pos;return obj
func _box(parent:Node3D,size:Vector3,pos:Vector3,c:Color,metal:float=0.)->MeshInstance3D:
	var m=BoxMesh.new();m.size=size;return _mesh(parent,m,pos,c,metal)
func _cyl(parent:Node3D,r:float,h:float,pos:Vector3,c:Color)->MeshInstance3D:
	var m=CylinderMesh.new();m.top_radius=r;m.bottom_radius=r;m.height=h;m.radial_segments=24;return _mesh(parent,m,pos,c)
func _label(parent:Node3D,text:String,pos:Vector3,px:int=45,color:Color=Color.WHITE)->Label3D:
	var l=Label3D.new();l.text=text;l.font_size=px;l.pixel_size=.00032;l.modulate=color;l.no_depth_test=false;l.outline_size=4;parent.add_child(l);l.position=pos;l.rotation.x=-PI/2;return l
func _wood_mat()->ShaderMaterial:
	if is_instance_valid(_wood):return _wood
	var shader=Shader.new()
	shader.code="""shader_type spatial;
		varying vec3 local_position;
		float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
		float ns(vec2 p){vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);}
		void vertex(){local_position=VERTEX;}
		void fragment(){
			vec2 p=local_position.xz;float wide=ns(p*vec2(5.,40.));float fine=ns(vec2(p.x*7.+wide*2.,p.y*310.));float knot=ns(p*vec2(8.,13.));
			float f=.84+wide*.12+fine*.12+knot*.07;
			ALBEDO=vec3(.39,.245,.14)*f;ROUGHNESS=.72+fine*.08;
		}"""
	_wood=ShaderMaterial.new();_wood.shader=shader;return _wood
func _felt_mat()->ShaderMaterial:
	if is_instance_valid(_felt):return _felt
	var shader=Shader.new()
	shader.code="""shader_type spatial;
		varying vec3 local_position;
		float hash(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
		float n(vec2 p){vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);}
		void vertex(){local_position=VERTEX;}
		void fragment(){vec2 p=local_position.xz;float weave=n(p*vec2(1200.,500.))*.5+n(p*vec2(430.,1100.))*.5;
			float mottled=n(p*25.);
			ALBEDO=vec3(.09,.135,.11)*(.72+.24*weave+.18*mottled);ROUGHNESS=.97;
		}"""
	_felt=ShaderMaterial.new();_felt.shader=shader;return _felt
func _clear(node:Node):
	for c in node.get_children():node.remove_child(c);c.queue_free()
func _bevel()->ArrayMesh:
	if _mesh_cache.has("domino"):return _mesh_cache.domino
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(-1)
	var rings=[]
	for row in [[0.,.96],[.12,1.],[.88,1.],[1.,.96]]:
		var ring=[];var r=float(row[1])
		for p in [Vector2(-.94,-.5),Vector2(.94,-.5),Vector2(1.,-.44),Vector2(1.,.44),Vector2(.94,.5),Vector2(-.94,.5),Vector2(-1.,.44),Vector2(-1.,-.44)]:ring.append(Vector3(p.x*r,float(row[0]),p.y*r))
		rings.append(ring)
	for j in range(3):
		for i in range(8):
			var k=(i+1)%8
			for v in [rings[j][i],rings[j+1][k],rings[j+1][i],rings[j][i],rings[j][k],rings[j+1][k]]:st.add_vertex(v)
	for j in [0,3]:
		for i in range(1,7):
			var tri=[rings[j][0],rings[j][i],rings[j][i+1]]
			if j==0:tri.reverse()
			for v in tri:st.add_vertex(v)
	st.generate_normals();var mesh=st.commit();_mesh_cache.domino=mesh;return mesh
const PIP_POS={0:[],1:[[0,0]],2:[[-1,-1],[1,1]],3:[[-1,-1],[0,0],[1,1]],4:[[-1,-1],[-1,1],[1,-1],[1,1]],5:[[-1,-1],[-1,1],[0,0],[1,-1],[1,1]],6:[[-1,-1],[-1,0],[-1,1],[1,-1],[1,0],[1,1]]}
func _tile(parent:Node3D,id:int,pos:Vector3,width:float,angle:float=0.,back:=false)->Node3D:
	var node=Node3D.new();parent.add_child(node);node.position=pos;node.rotation.y=angle
	var mesh=_mesh(node,_bevel(),Vector3.ZERO,Color("#b7a88b") if not back else Color("#3d5148"));mesh.scale=Vector3(width*.5,width*.13,width*.5)
	var base=_mesh(node,_bevel(),Vector3(0,-width*.007,0),Color("#614c3a") if not back else Color("#283c33"));base.scale=Vector3(width*.503,width*.026,width*.506)
	if not back and id>=0:
		_box(node,Vector3(width*.017,width*.009,width*.42),Vector3(0,width*.132,0),Color("#49413b"))
		var p=D.pair(id)
		for j in range(2):
			for dot in PIP_POS[p[j]]:
				_cyl(node,width*.042,width*.004,Vector3((-.25 if j==0 else .25)*width+float(dot[0])*width*.108,width*.1305,float(dot[1])*width*.112),Color("#171a18"))
	else:
		_box(node,Vector3(width*.82,width*.01,width*.38),Vector3(0,width*.132,0),Color("#5b7c69"))
	return node
func _target(pos:Vector3,r:float,payload:Dictionary):
	targets.append({"pos":pos,"radius":r,"action":payload})
func _command(text:String,pos:Vector3,action:Dictionary,r=.07):
	_box(dynamic,Vector3(r*2,.012,r*.8),pos,Color("#304c44"))
	_label(dynamic,text,pos+Vector3(0,.01,0),64,Color("#f0e2b9"));_target(pos,r,action)
func show_view(o:Dictionary,animate:bool=false)->void:
	if stage==null:return
	if game=="domino":
		observation=o.duplicate(true);targets.clear();_domino(o,animate)
	else:_robot(o,animate)
func _domino(o:Dictionary,animate:bool):
	_clear(stage);_clear(dynamic)
	var depth=float(extent.y)*(.83 if o.variant in ["classic","block","kozel","sea_kozel"] else 1.)
	var tray=_box(stage,Vector3(extent.x,.032,depth),Vector3(0,-.02,0),Color("#5a4434"));tray.material_override=_wood_mat()
	for side in [-1,1]:
		_box(stage,Vector3(extent.x*.95,.014,.018),Vector3(0,.001,side*depth*.48),Color("#493323"))
		_box(stage,Vector3(.018,.014,depth*.96),Vector3(side*extent.x*.48,.001,0),Color("#493323"))
	var cloth=_box(stage,Vector3(extent.x*.92,.003,depth*.69),Vector3(0,.001,0),Color("#263b30"));cloth.material_override=_felt_mat()
	var w=minf(extent.x/16.,extent.y/12.)
	var center=Vector3(0,.005,0);var side_counts=[0,0,0,0]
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
			if absf(tips[side].x)>extent.x*.40 or absf(tips[side].z)>depth*.31:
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
		var rel=posmod(i-o.seat,o.hands.size())
		var x0=-span*(h.size()-1)*.5;var z=depth*.42 if i==o.seat else -depth*.43
		if o.hands.size()>2 and rel>0:x0+=(-.31+float(rel-1)*.31)*extent.x
		var rack=_box(stage,Vector3(maxf(.04,span*h.size()+w*.3),.007,w*1.03),Vector3(x0+span*(h.size()-1)*.5,.001,z),Color("#68462c"));rack.material_override=_wood_mat()
		for j in range(h.size()):
			var c=int(h[j]);var p=Vector3(x0+j*span,.006,z)
			_tile(stage,c,p,w,PI/2,i!=o.seat)
			if i==o.seat:
				if c==selected:_label(stage,"▲",p+Vector3(0,.018,w*.6),36,Color("#f0bf57"))
				_target(p,w*.48,{"type":"select","tile":c})
	var tray_x=extent.x*.44
	_box(stage,Vector3(w*.67,.009,w*1.1),Vector3(tray_x,.003,-depth*.03),Color("#352a25"))
	for side in [-1,1]:_box(stage,Vector3(.007,.03,w*1.11),Vector3(tray_x+float(side)*w*.35,.016,-depth*.03),Color("#654b35")).material_override=_wood_mat()
	_label(stage,"Базар "+str(o.bone_count),Vector3(tray_x,.012,depth*.10),52)
	for j in range(mini(12,int(o.bone_count))):_tile(stage,-1,Vector3(extent.x*.44,.005+j*w*.135,-depth*.03),w,PI/2,true)
	var multis=[]
	for a in o.actions:
		if a.type=="place" and int(a.tile)==selected:
			var s=int(a.side);var p=center if s<0 else tips[s]+dirs[s]*w*.5
			if a.get("closed",false):p+=Vector3(0,0,w*.7)
			_label(dynamic,"×" if a.get("closed",false) else "↓",p+Vector3(0,.025,0),55,Color("#e4c15c"));_target(p,w*.42,a)
		if a.type=="multi" and selected>=0 and a.moves.any(func(m):return int(m.tile)==selected):multis.append(a)
		if a.type in ["draw","pass","next_round"]:_command(a.label,Vector3(extent.x*.39,.006,depth*.29),a,.09)
	if not multis.is_empty():
		_multi_page=posmod(_multi_page,multis.size());var m:Dictionary=multis[_multi_page]
		var label="Дубли "+str(_multi_page+1)+"/"+str(multis.size())
		_command(label,Vector3(-extent.x*.36,.006,depth*.29),m,.085)
		if multis.size()>1:_command("Другие",Vector3(-extent.x*.36,.006,depth*.17),{"type":"multi_cycle"},.085)
		var descr=[]
		for move_ in m.moves:descr.append("%s-%s →%d%s"%[D.pair(move_.tile)[0],D.pair(move_.tile)[1],int(move_.side)+1,"×" if move_.get("closed",false) else ""])
		_label(dynamic,", ".join(descr),Vector3(-extent.x*.25,.015,depth*.37),40)
	if animate and (o.bone_count<_previous_bone or o.round>_previous_round):_sound("res://assets/audio/jobs/guard/foley/drawer_contact.ogg",Vector3(extent.x*.4,0,0))
	_previous_chain=o.chain.size();_previous_bone=o.bone_count;_previous_round=o.round
	_label(stage,"Сдача "+str(o.round)+"   Счёт "+str(o.scores),Vector3(-extent.x*.22,.012,-depth*.30),58)
func _robot_build(o:Dictionary):
	_robot_static_builds+=1;_robot_controls_key=-1;_last_mem_hash=-1;_last_debug_line=-1
	if is_instance_valid(_pose_tween):_pose_tween.kill()
	_clear(stage);_clear(dynamic);objects.clear();wheels.clear();_grip_fingers.clear();_leds.clear()
	var map:Dictionary=o.map;var unit=minf(extent.x*.65/map.w,extent.y*.92/map.h);var origin=Vector3(-extent.x*.15,0,0)
	_terrain_hash=hash(map.cells)
	_box(stage,Vector3(map.w*unit,.025,map.h*unit),origin-Vector3(0,.026,0),Color("#35494a"),.24)
	var cols={"floor":Color("#b4ad97"),"wall":Color("#626b68"),"line":Color("#272a29"),"red":Color("#a64b37"),"green":Color("#668d5f"),"blue":Color("#4a7898")}
	for z in range(map.h):
		for x in range(map.w):
			var kind=str(map.cells[z*map.w+x]);var p=origin+Vector3((x-map.w*.5+.5)*unit,0,(z-map.h*.5+.5)*unit)
			var floor_obj=_mesh(stage,_bevel(),p-Vector3(0,unit*.07,0),cols.get(kind,Color.GRAY));floor_obj.scale=Vector3(unit*.48,unit*.08,unit*.96)
			if kind=="wall":
				var wall=_mesh(stage,_bevel(),p,cols.wall);wall.scale=Vector3(unit*.47,unit*.7,unit*.94)
				for off in [-.29,.29]:_cyl(stage,unit*.038,unit*.022,p+Vector3(unit*.29,unit*.708,unit*off),Color("#a8aaa4"))
	var goal=origin+Vector3((map.exit[0]-map.w*.5+.5)*unit,.007,(map.exit[1]-map.h*.5+.5)*unit);_label(stage,"EXIT",goal,38,Color("#f9e995"))
	robot=Node3D.new();stage.add_child(robot)
	var alloy=Color("#668689");var dark=Color("#263536");var silver=Color("#999e99");var gold=Color("#b39152")
	var shell=_mesh(robot,_bevel(),Vector3(0,unit*.087,0),alloy,.75);shell.scale=Vector3(unit*.30,unit*.065,unit*.44)
	var upper=_mesh(robot,_bevel(),Vector3(-unit*.015,unit*.29,0),alloy,.75);upper.scale=Vector3(unit*.28,unit*.042,unit*.40)
	# Four turned metal standoffs link the two plates; battery tray sits between.
	for x in [-1,1]:
		for z in [-1,1]:
			var p=Vector3(x*unit*.213,unit*.219,z*unit*.155)
			_cyl(robot,unit*.025,unit*.14,p,silver).material_override=_mat(silver,.85)
			_cyl(robot,unit*.037,unit*.014,p+Vector3(0,unit*.107,0),silver).material_override=_mat(silver,.85)
			_box(robot,Vector3(unit*.049,unit*.003,unit*.009),p+Vector3(0,unit*.116,0),dark)
	var pack=_mesh(robot,_bevel(),Vector3(-unit*.12,unit*.145,0),Color("#45484a"),.15);pack.scale=Vector3(unit*.16,unit*.115,unit*.31)
	_box(robot,Vector3(unit*.17,unit*.008,unit*.26),Vector3(-unit*.12,unit*.265,0),Color("#9a9074"))
	# PCB with mounted motor driver, MCU, headers, capacitors and individual pin legs.
	var pcb=_mesh(robot,_bevel(),Vector3(-unit*.055,unit*.338,0),Color("#245346"));pcb.scale=Vector3(unit*.21,unit*.022,unit*.30)
	_box(robot,Vector3(unit*.13,unit*.045,unit*.13),Vector3(-unit*.08,unit*.382,0),Color("#293336"))
	for k in range(8):
		for z in [-1,1]:_box(robot,Vector3(unit*.009,unit*.011,unit*.028),Vector3(-unit*.132+unit*.015*k,unit*.365,z*unit*.079),silver,.75)
	for j in range(3):
		_cyl(robot,unit*.027,unit*.043,Vector3(unit*.087,unit*.38,(-.08+.08*j)*unit),Color("#242a2d"))
		_cyl(robot,unit*.024,unit*.005,Vector3(unit*.087,unit*.404,(-.08+.08*j)*unit),silver)
	for z in [-1,1]:
		_box(robot,Vector3(unit*.24,unit*.03,unit*.034),Vector3(-unit*.07,unit*.36,z*unit*.13),dark)
		for j in range(9):_cyl(robot,unit*.007,unit*.037,Vector3(-unit*.174+j*unit*.025,unit*.381,z*unit*.13),gold)
	_label(robot,"R16",Vector3(-unit*.18,unit*.369,0),20,Color("#d0d5bd")).pixel_size=unit*.0007
	# Each rotating wheel is a real assembly: tread, tyre, rim, hub and lug nuts.
	for side in [-1,1]:
		var motor=_cyl(robot,unit*.085,unit*.19,Vector3(-unit*.02,unit*.19,float(side)*unit*.127),silver);motor.rotation.x=PI/2;motor.material_override=_mat(silver,.68)
		_box(robot,Vector3(unit*.16,unit*.16,unit*.075),Vector3(0,unit*.19,float(side)*unit*.20),Color("#54615e"),.65)
		var rotor=Node3D.new();robot.add_child(rotor);rotor.position=Vector3(0,unit*.19,float(side)*unit*.254);wheels.append(rotor)
		var tire=_cyl(rotor,unit*.19,unit*.107,Vector3.ZERO,Color("#24282a"));tire.rotation.x=PI/2
		for j in range(24):
			var angle=float(j)*TAU/24.;var tread=_box(rotor,Vector3(unit*.042,unit*.018,unit*.087),Vector3(sin(angle)*unit*.188,cos(angle)*unit*.188,0),Color("#303536"))
			tread.rotation.z=-angle
		var disc=_cyl(rotor,unit*.126,unit*.025,Vector3(0,0,float(side)*unit*.060),Color("#707a77"));disc.rotation.x=PI/2;disc.material_override=_mat(silver,.8)
		var hub=_cyl(rotor,unit*.054,unit*.024,Vector3(0,0,float(side)*unit*.078),Color("#465653"));hub.rotation.x=PI/2;hub.material_override=_mat(alloy,.65)
		for j in range(5):
			var angle=j*TAU/5.;var lug=_cyl(rotor,unit*.014,unit*.011,Vector3(sin(angle)*unit*.088,cos(angle)*unit*.088,float(side)*unit*.079),silver)
			lug.rotation.x=PI/2;lug.material_override=_mat(silver,.9)
	# Ultrasonic sensor PCB and paired metallic cans with dark acoustic wells.
	_box(robot,Vector3(unit*.044,unit*.15,unit*.33),Vector3(unit*.297,unit*.235,0),Color("#245346"))
	for side in [-1,1]:
		var can=_cyl(robot,unit*.061,unit*.066,Vector3(unit*.33,unit*.235,float(side)*unit*.084),silver);can.rotation.z=PI/2;can.material_override=_mat(silver,.88)
		var well=_cyl(robot,unit*.042,unit*.007,Vector3(unit*.369,unit*.235,float(side)*unit*.084),Color("#313b3d"));well.rotation.z=PI/2
	_box(robot,Vector3(unit*.16,unit*.068,unit*.20),Vector3(unit*.22,unit*.098,0),dark)
	for x in [-1,1]:_box(robot,Vector3(unit*.018,unit*.02,unit*.06),Vector3(unit*.22+x*unit*.05,unit*.057,0),Color("#715544"))
	arm=Node3D.new();robot.add_child(arm);arm.position=Vector3(unit*.14,unit*.35,0)
	var servo=_mesh(arm,_bevel(),Vector3(0,-unit*.05,0),Color("#435456"),.3);servo.scale=Vector3(unit*.07,unit*.10,unit*.16)
	var link=_mesh(arm,_bevel(),Vector3(unit*.16,-unit*.035,0),alloy,.68);link.scale=Vector3(unit*.19,unit*.07,unit*.12)
	for k in [0,1]:_cyl(arm,unit*.033,unit*.015,Vector3(unit*(.052+.22*k),unit*.041,0),silver).material_override=_mat(silver,.8)
	claw=Node3D.new();arm.add_child(claw);claw.position=Vector3(unit*.35,0,0)
	for side in [-1,1]:
		var finger=Node3D.new();claw.add_child(finger);finger.position=Vector3(unit*.055,0,float(side)*unit*.12);_grip_fingers.append(finger)
		var jaw=_mesh(finger,_bevel(),Vector3(0,-unit*.019,0),silver,.7);jaw.scale=Vector3(unit*.105,unit*.041,unit*.07)
		_box(finger,Vector3(unit*.115,unit*.037,unit*.024),Vector3(unit*.04,0,-float(side)*unit*.028),Color("#252c2a"))
		for j in range(4):_box(finger,Vector3(unit*.012,unit*.043,unit*.027),Vector3(unit*.005+j*unit*.026,0,-float(side)*unit*.032),Color("#46504a"))
	for x in [-1,1]:
		for z in [-1,1]:_cyl(robot,unit*.027,unit*.017,Vector3(x*unit*.225,unit*.314,z*unit*.15),Color("#b9c1c4"))
	for j in range(4):_leds.append(_cyl(robot,unit*.029,unit*.022,Vector3(-unit*.17+j*unit*.08,unit*.421,0),Color("#3b5147")))
	robot.set_meta("unit",unit);robot.set_meta("origin",origin)
	for obj in map.objects:
		var cargo=_mesh(stage,_bevel(),Vector3.ZERO,cols[["red","green","blue"][int(obj.color)-2]]);cargo.scale=Vector3(unit*.17,unit*.34,unit*.34);objects[int(obj.id)]=cargo
	_build_terminal(o)
func _build_terminal(o:Dictionary):
	var p=Vector3(extent.x*.34,.02,0)
	_box(stage,Vector3(extent.x*.26,.03,extent.y*.76),p,Color("#404744"),.35)
	monitor=SubViewport.new();monitor.size=Vector2i(640,760);monitor.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE;monitor.disable_3d=true;stage.add_child(monitor)
	var ui=VBoxContainer.new();monitor.add_child(ui);ui.size=Vector2(640,760)
	var lbl=Label.new();lbl.text="BEAVER ROBOT CONTROLLER / R16";lbl.add_theme_font_size_override("font_size",26);ui.add_child(lbl)
	editor=TextEdit.new();editor.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY;editor.text=str(o.program);editor.custom_minimum_size=Vector2(640,430);editor.add_theme_font_size_override("font_size",24);ui.add_child(editor)
	_live_readout=Label.new();_live_readout.custom_minimum_size.y=95.;_live_readout.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;_live_readout.add_theme_font_size_override("font_size",20);ui.add_child(_live_readout)
	readout=TextEdit.new();readout.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY;readout.editable=false;readout.custom_minimum_size=Vector2(640,170);readout.add_theme_font_size_override("font_size",20);ui.add_child(readout)
	var mesh=PlaneMesh.new();mesh.size=Vector2(extent.x*.24,extent.y*.66);console_screen=MeshInstance3D.new();stage.add_child(console_screen);console_screen.mesh=mesh;console_screen.position=p+Vector3(0,.018,-extent.y*.015)
	var mat=StandardMaterial3D.new();mat.albedo_texture=monitor.get_texture();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;console_screen.material_override=mat
func _robot(o:Dictionary,animate:bool):
	if not is_instance_valid(robot) or _terrain_hash!=hash(o.map.cells):_robot_build(o)
	var u=float(robot.get_meta("unit"));var origin:Vector3=robot.get_meta("origin");var map=o.map
	var target=origin+Vector3((float(o.x)-map.w*.5)*u,.003,(float(o.z)-map.h*.5)*u)
	if is_instance_valid(_pose_tween):_pose_tween.kill()
	if animate and (robot.position.distance_squared_to(target)>0.00000001 or absf(wrapf(-float(o.angle)-robot.rotation.y,-PI,PI))>.0005):
		_pose_tween=create_tween();_pose_tween.tween_property(robot,"position",target,.085);_pose_tween.parallel().tween_property(robot,"rotation:y",robot.rotation.y+wrapf(-float(o.angle)-robot.rotation.y,-PI,PI),.085)
	else:robot.position=target;robot.rotation.y=-float(o.angle)
	for i in range(wheels.size()):wheels[i].rotation.z=float(o.left_odometer if i==0 else o.right_odometer)/.19
	arm.rotation.z=float(o.arm)*.75-.25
	for i in range(_grip_fingers.size()):_grip_fingers[i].position.z=(-1. if i==0 else 1.)*u*lerpf(.13,.054,float(o.io.GRIP)/100.)
	for i in range(_leds.size()):
		var desired=_mat(Color("#7fff82") if int(o.io["LED"+str(i)]) else Color("#385344"))
		if _leds[i].material_override!=desired:_leds[i].material_override=desired
	var switches=[]
	for i in range(4):switches.append(o.io["SWITCH"+str(i)])
	if not _last_switches.is_empty() and switches!=_last_switches:_sound("res://assets/audio/jobs/guard/foley/button_1.ogg",target)
	_last_switches=switches
	var grip:=int(o.get("grip",-1))
	if _last_grip!=-2 and grip!=_last_grip:_sound("res://assets/audio/jobs/guard/foley/repair_close.ogg",target)
	_last_grip=grip
	for obj in map.objects:
		if objects.has(int(obj.id)):objects[int(obj.id)].position=origin+Vector3((float(obj.x)-map.w*.5)*u,u*(.35 if obj.held else .02),(float(obj.z)-map.h*.5)*u)
	if is_instance_valid(readout):
		var dbg=int(o.get("debug_line",-1))
		if not focus_console and editor.text!=str(o.program):editor.text=str(o.program);_last_debug_line=-1
		if dbg!=_last_debug_line:
			if _last_debug_line>=0 and _last_debug_line<editor.get_line_count():editor.set_line_background_color(_last_debug_line,Color(0,0,0,0))
			if dbg>=0 and dbg<editor.get_line_count() and editor.text==str(o.program):editor.set_line_background_color(dbg,Color("#4c715d"))
			_last_debug_line=dbg
		var registers=[]
		for j in range(16):registers.append("R%d=%d"%[j,int(o.registers["R"+str(j)])])
		var text="PC %s / CLK %s / I %s\nDIST %s COLOR %s BUMP %s\n%s\nSTACK %s %s"%[o.pc,o.clock,o.instructions,o.io.DIST,o.io.COLOR,o.io.BUMPER," ".join(registers),str(o.stack),o.fault]
		if _live_readout.text!=text:_live_readout.text=text
		var ms=hash(o.memory)
		if _last_mem_hash!=ms:
			var lines=[]
			for j in range(0,256,8):lines.append("%03d: %s"%[j,str(o.memory.slice(j,j+8))])
			var scroll=readout.scroll_vertical;readout.text="RAM 0…255\n"+"\n".join(lines);readout.scroll_vertical=scroll;_last_mem_hash=ms
	var key=hash([o.actions.map(func(a):return a.id),switches,_terrain_hash])
	if key==_robot_controls_key:return
	_robot_controls_key=key;_robot_control_builds+=1
	_clear(dynamic);targets.clear()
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
		selected=int(picked.tile);_multi_page=0;show_view(observation,false)
	elif picked.type=="multi_cycle":
		_multi_page+=1;show_view(observation,false)
	else:
		var a=picked.duplicate()
		if a.type=="program" and is_instance_valid(editor):a.text=editor.text
		selected=-1;action_requested.emit(a)
	return true
func _unhandled_key_input(event:InputEvent)->void:
	if focus_console and is_instance_valid(monitor) and game=="programmable_robot":
		monitor.push_input(event,true);get_viewport().set_input_as_handled()

