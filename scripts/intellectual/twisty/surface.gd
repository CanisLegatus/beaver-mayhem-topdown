extends Node3D
## Physical handheld puzzle surface. Public state only, all modifications
## are requested from the exact rules provider. Drag outside model or on an
## unoccupied frame rotates the entire object, never changes the puzzle.
signal action_requested(action:Dictionary)
const Rules=preload("res://scripts/intellectual/twisty/provider.gd")
const Geo=preload("res://scripts/intellectual/twisty/geometry.gd")
const FACE_COLORS=[Color("#ef4136"),Color("#e79a25"),Color("#f8d429"),Color("#eeeade"),Color("#286bc5"),Color("#27904d"),Color("#913fbb"),Color("#45c9c6")]
var camera:Camera3D
var extent:=Vector2(.6,.4)
var game:=""
var variant:=""
var shown:Dictionary={}
var holder:Node3D
var parts:Dictionary={}
var meshes:Dictionary={}
var pressed:=false
var press_px:=Vector2.ZERO
var last_px:=Vector2.ZERO
var picked:Dictionary={}
var orbit_only:=false
var active:Tween
var _scale:=1.0
var projected:=false
var _projection_angle:=0.
var _sound:AudioStreamPlayer3D
var _turn_sounds:Array[AudioStream]=[]
var _status:Label3D
var _status_plate:MeshInstance3D
var _elapsed:=0.
var _moves:=0
var _best:Variant={}
var _held:=false
var _bounds:=AABB()
var _bounds_valid:=false
var _project_materials:Dictionary={}
var _timer_pressed:=false
var _history_page:=0
var _timer_width:=.22


func setup(id:String,v:String,e:Vector2,cam:Camera3D):
	game=id;variant=v;extent=e;camera=cam
	if is_instance_valid(holder):holder.queue_free()
	holder=Node3D.new();holder.name="PhysicalPuzzle";add_child(holder)
	parts.clear();meshes.clear();_project_materials.clear();_bounds_valid=false
	_held=get_parent()!=null and get_parent().get_parent() is Camera3D
	holder.position.y=minf(e.x,e.y)*.50
	holder.rotation=Vector3(.62,0,0) if game=="hypercube4" else Vector3(.20,.35,0)
	_scale=minf(e.x,e.y)*.51
	if not is_instance_valid(_sound):
		_sound=AudioStreamPlayer3D.new();add_child(_sound);_sound.unit_size=.45;_sound.max_distance=2.;_sound.volume_db=-17.
		for p in ["res://assets/audio/jobs/guard/foley/button_1.ogg","res://assets/audio/jobs/guard/foley/button_2.ogg","res://assets/audio/jobs/guard/foley/drawer_contact.ogg"]:
			if ResourceLoader.exists(p):_turn_sounds.append(load(p))
	_build_status()

func _build_status():
	if is_instance_valid(_status_plate):_status_plate.queue_free()
	if is_instance_valid(_status):_status.queue_free()
	var w:=minf(extent.x*.78,.31);var d:=minf(extent.y*.23,.064)
	_timer_width=w
	_status_plate=MeshInstance3D.new();_status_plate.name="PhysicalTimer";add_child(_status_plate)
	_status_plate.mesh=Geo.hardware_box(Vector3(1.,.10,.36),.035,Color("#26383c"))
	_status_plate.scale=Vector3(w,d*2.7,d/.36)
	_status_plate.position=Vector3(0,.009,extent.y*.37)
	_status=Label3D.new();_status.name="TimerLCD";add_child(_status)
	_status.font_size=42;_status.pixel_size=w/570.;_status.outline_size=0
	_status.modulate=Color("#b8e4d1");_status.no_depth_test=false;_status.rotation.x=-PI*.5
	_status.position=_status_plate.position+Vector3(0,d*.15,0)
	set_held_view(_held)
	_update_status()

func set_held_view(held:bool)->void:
	_held=held
	if not is_instance_valid(holder) or not is_instance_valid(_status_plate) or not is_instance_valid(_status):return
	var d:=minf(extent.y*.23,.064)
	# In the camera-local +90 degree pose, local +Z projects downward.
	# Keep LCD physically below the object and slightly towards the eye;
	# elevate the hand-held body to reserve separate touchable space.
	if held:
		holder.position=Vector3(0,minf(extent.x,extent.y)*.36,-extent.y*.14)
		_status_plate.position=Vector3(0,extent.y*.18,extent.y*.65)
	else:
		holder.position=Vector3(0,minf(extent.x,extent.y)*.50,0)
		_status_plate.position=Vector3(0,.009,extent.y*.37)
		_fit_floor()
	_status.position=_status_plate.position+Vector3(0,d*.15,0)

func set_session_metrics(elapsed:float,moves:int,best:Variant={})->void:
	_elapsed=maxf(0.,elapsed);_moves=maxi(0,moves);_best=best
	_update_status()
func _time_string(seconds:float)->String:
	var tenths:=int(maxf(0.,seconds)*10.)
	return "%02d:%02d.%d"%[tenths/600,(tenths/10)%60,tenths%10]
func _update_status()->void:
	if not is_instance_valid(_status):return
	var notation:Array=shown.get("notation",[])
	var pages:=maxi(1,ceili(float(notation.size())/3.))
	_history_page=clampi(_history_page,0,pages-1)
	var end:=maxi(0,notation.size()-_history_page*3)
	var trail:String=" ".join(notation.slice(maxi(0,end-3),end))
	var best_seconds:float=float(_best.get("best_seconds",-1.)) if _best is Dictionary else (float(_best) if _best is int or _best is float else -1.)
	var outcome:=trail
	if _history_page>0:outcome="H%d/%d "%[_history_page+1,pages]+outcome
	elif shown.get("status","")=="won":outcome="СОБРАН · "+trail
	elif best_seconds>=0.:outcome=trail+(" · " if not trail.is_empty() else "")+"B "+_time_string(best_seconds)
	if outcome.is_empty():outcome="ГОТОВ"
	_status.pixel_size=_timer_width/maxf(570.,float(outcome.length())*25.)
	var text:="%s   ·   %03d
%s"%[_time_string(_elapsed),_moves,outcome]
	if _status.text!=text:_status.text=text
func _calculate_bounds()->void:
	_bounds_valid=false
	for node:MeshInstance3D in parts.values():
		var aabb:AABB=node.transform*node.get_aabb()
		if not _bounds_valid:_bounds=aabb;_bounds_valid=true
		else:_bounds=_bounds.merge(aabb)
	if game=="hypercube4":
		var casing:Node3D=holder.get_node_or_null("Instrument")
		if is_instance_valid(casing):
			for child in casing.get_children():
				if child is MeshInstance3D and child.visible:
					_bounds=_bounds.merge(casing.transform*child.transform*child.get_aabb())
func _fit_floor()->void:
	if _held or not _bounds_valid:return
	# Maintain actual table contact even when player rotates the object.
	var lower:=INF
	for i in 8:
		var v:=_bounds.position+Vector3(_bounds.size.x if i&1 else 0.,_bounds.size.y if i&2 else 0.,_bounds.size.z if i&4 else 0.)
		lower=minf(lower,(holder.basis*v).y)
	holder.position.y=-lower+.003

func _basis(b:Array)->Basis:
	var axes=[]
	for i in 3:
		var v:=Vector3.ZERO;v[absi(int(b[i]))-1]=signi(int(b[i]));axes.append(v)
	return Basis(axes[0],axes[1],axes[2])

func _mesh(home:Array,n:int)->Mesh:
	var signature=home if game=="ghost_cube" else home.map(func(x):return signi(x) if absi(x)==n-1 else 0)
	var k=str([signature,game])
	if not meshes.has(k):meshes[k]=Geo.cubie(home,n,game=="ghost_cube")
	return meshes[k]

func _node(key:String,mesh:Mesh,meta:Dictionary)->MeshInstance3D:
	var node:MeshInstance3D=parts.get(key)
	if not is_instance_valid(node):
		node=MeshInstance3D.new();node.name=key;holder.add_child(node);parts[key]=node
	node.mesh=mesh
	node.set_meta("pick",meta)
	return node

func _clear_unused(seen:Dictionary):
	for key in parts.keys():
		if not seen.has(key):parts[key].queue_free();parts.erase(key)

func _cubes(v:Dictionary,animate:bool):
	var seen={}
	var unit:=_scale/float(v.n)
	for p in v.pieces:
		var key:="p"+str(p.id);seen[key]=true
		var node=_node(key,_mesh(p.home,v.n),{"pos":p.pos,"piece":p.id})
		var target:=Vector3(p.pos[0],p.pos[1],p.pos[2])*.5*unit
		var orientation:=_basis(p.basis)
		var fresh:bool=not node.has_meta("made")
		if fresh or not animate:
			node.transform=Transform3D(orientation.scaled(Vector3.ONE*unit),target)
		else:
			var before:Transform3D=node.transform
			# Derive exact quarter-turn from the public latest action.
			var hist:Array=v.get("history",[])
			var bits:=str(hist.back()).split(":") if not hist.is_empty() else PackedStringArray()
			if bits.size()==6 and bits[0]=="turn":
				var a:=int(bits[1]);var b:=int(bits[2]);var layer:=int(bits[3]);var q:=int(bits[4]);var c:=int(bits[5])
				if int(p.pos[c])==layer:
					var ax:=Vector3.ZERO;ax[c]=1. if ((a+1)%3==b) else -1.
					if not is_equal_approx(before.basis.determinant(),0.):
						active.parallel().tween_method(func(t:float):
							var rot:=Basis(ax,t*float(q)*PI*.5)
							node.transform=Transform3D(rot*before.basis,rot*before.origin),0.,1.,.22)
			else:node.transform=Transform3D(orientation.scaled(Vector3.ONE*unit),target)
		node.set_meta("made",true)
	_clear_unused(seen)

static func _start_of(id:int)->int:
	return (id%8)/2*3+(2 if id%2==1 else 0)

func _square(v:Dictionary,animate:bool):
	var seen={};var unit:=_scale*.43
	for row in ["top","bottom"]:
		var p:Array=v[row]
		for i in 12:
			var id:int=p[i]
			if p[posmod(i-1,12)]==id:continue
			var key:="s"+str(id);seen[key]=true
			var home:=float(_start_of(id))*PI/6.-PI*5./12.
			if not meshes.has(key):meshes[key]=Geo.wedge(2 if id%2==0 else 1,id<8,home)
			var node=_node(key,meshes[key],{"row":row,"unit":i,"piece":id})
			var current:=float(i)*PI/6.-PI*5./12.
			var flipped:bool=(row=="top")!=(id<8)
			var ang:float=home-current if not flipped else -(current+home+(PI/3. if id%2==0 else PI/6.))
			var basis:=Basis(Vector3.UP,ang)
			if flipped:basis=Basis(Vector3.UP,ang)*Basis(Vector3.RIGHT,PI)
			var target:=Transform3D(basis.scaled(Vector3.ONE*unit),Vector3(0,unit*(.42 if row=="top" else -.42),0))
			if animate and node.has_meta("made"):
				var before:Transform3D=node.transform
				var previous:Dictionary=node.get_meta("last_pick",{})
				var hist:Array=v.get("history",[])
				var cmd:String=str(hist.back()) if not hist.is_empty() else ""
				if cmd=="slice" and previous.get("row","")==("bottom" if row=="top" else "top"):
					var axis:=Vector3(cos(PI/12.),0,sin(PI/12.))
					active.parallel().tween_method(func(t:float):
						var rot:=Basis(axis,PI*t)
						node.transform=Transform3D(rot*before.basis,rot*before.origin),0.,1.,.24)
				elif cmd.begins_with(row+":"):
					var steps:=int(cmd.get_slice(":",1))
					active.parallel().tween_method(func(t:float):
						var rot:=Basis(Vector3.UP,-float(steps)*PI/6.*t)
						node.transform=Transform3D(rot*before.basis,rot*before.origin),0.,1.,.22)
				else:node.transform=target
			else:node.transform=target
			node.set_meta("last_pick",{"row":row,"unit":i})
			# Snap exact numerical orientation after the arc.
			if animate:active.finished.connect(func():node.transform=target,CONNECT_ONE_SHOT)
			node.set_meta("made",true)
	# Two central half blocks, free to turn about the cut diameter.
	for j in 2:
		var key:="middle"+str(j);seen[key]=true
		if not meshes.has(key):
			meshes[key]=Geo.square_middle(j)
		var node=_node(key,meshes[key],{"row":"middle"})
		node.scale=Vector3.ONE*unit;node.position=Vector3.ZERO
		node.basis=Basis(Vector3(cos(PI/12.),0,sin(PI/12.)),PI*int(v.middle) if j==0 else 0.).scaled(Vector3.ONE*unit)
	_clear_unused(seen)

func _four(v:Dictionary,animate:=false):
	var seen={}
	var unit:=_scale*.10
	if projected:
		# Apply actual 4D X-W rotation and perspective to every exposed
		# sticker, not a random RGB assignment on a 3D cloud.
		for p in v.pieces:
			for j in 4:
				if absi(int(p.home[j]))!=2:continue
				var norm:int=int(p.basis[j])*signi(p.home[j])
				var c:=absi(norm)-1;var sg:=signi(norm)
				var q:Array=p.pos.map(func(x):return float(x)*.5)
				q[c]+=.46*sg
				var x:float=q[0];var w:float=q[3]
				var xx:=cos(_projection_angle)*x-sin(_projection_angle)*w
				var ww:=sin(_projection_angle)*x+cos(_projection_angle)*w
				var f:=5./(5.-ww)
				var key:="q%d_%d"%[p.id,j];seen[key]=true
				var col:=j*2+(1 if p.home[j]>0 else 0)
				var node=_node(key,_dot_mesh(col),{"pos":p.pos,"piece":p.id,"cell":c,"layer":p.pos[c]})
				var dest:=Vector3(xx,float(q[1]),float(q[2]))*unit*2.05*f
				if animate and node.has_meta("made"):active.parallel().tween_property(node,"position",dest,.24)
				else:node.position=dest
				node.scale=Vector3.ONE*unit*f*.47;node.set_meta("made",true)
				if not _project_materials.has(col):
					var m:=Geo.material(FACE_COLORS[col].lightened(.10),0.,.35)
					m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.albedo_color.a=.77
					m.emission_enabled=true;m.emission=FACE_COLORS[col];m.emission_energy_multiplier=.24
					_project_materials[col]=m
				node.material_override=_project_materials[col];node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	else:
		# Eight cells separately visible; a cubie belongs to each boundary
		# cell it touches, with the colour obtained from its oriented normal.
		for p in v.pieces:
			for j in 4:
				if absi(int(p.home[j]))!=2:continue
				var norm:int=int(p.basis[j])*signi(p.home[j])
				var c:=absi(norm)-1;var sg:=signi(norm)
				var cell:=c*2+(1 if sg>0 else 0)
				var key:="q%d_%d"%[p.id,j];seen[key]=true
				var col:=j*2+(1 if p.home[j]>0 else 0)
				var coords=[]
				for axis in 4:
					if axis!=c:coords.append(float(p.pos[axis])*.5)
				var node=_node(key,_dot_mesh(col),{"pos":p.pos,"piece":p.id,"cell":c,"layer":p.pos[c]})
				var offset:=Vector3((float(cell%4)-1.5)*unit*3.4,0,(float(cell/4)-.5)*unit*3.5)
				var dest:=offset+Vector3(coords[0],coords[1],coords[2])*unit*.88
				if animate and node.has_meta("made"):active.parallel().tween_property(node,"position",dest,.24)
				else:node.position=dest
				node.scale=Vector3.ONE*unit*.86;node.set_meta("made",true);node.material_override=null;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	_clear_unused(seen)
	_labels(not projected,unit)
	_projection_frame(unit,projected)
	_instrument(unit,projected)
	_calculate_bounds();_fit_floor()
func _labels(visible_:bool,unit:float):
	for cell in 8:
		var key:="CellAxis%d"%cell
		var text:Label3D=holder.get_node_or_null(key)
		if text==null:
			text=Label3D.new();text.name=key;holder.add_child(text);text.text="XYZW"[cell/2]+("+" if cell%2 else "−");text.font_size=40;text.pixel_size=.00055;text.modulate=FACE_COLORS[cell];text.billboard=BaseMaterial3D.BILLBOARD_ENABLED;text.outline_size=4
		text.position=Vector3((float(cell%4)-1.5)*unit*3.4,unit*1.6,(float(cell/4)-.5)*unit*3.5)
		text.visible=visible_
func _hardware(parent:Node3D,key:String,size:Vector3,pos:Vector3,color:Color,unit:float,metal:=0.)->MeshInstance3D:
	var node:MeshInstance3D=parent.get_node_or_null(key)
	if node==null:
		node=MeshInstance3D.new();node.name=key;parent.add_child(node)
		var signature:="hard"+str([size,color])
		if not meshes.has(signature):meshes[signature]=Geo.hardware_box(size,minf(.085,minf(size.x,minf(size.y,size.z))*.24),color)
		node.mesh=meshes[signature]
		if metal>0.:
			var m:=Geo.material(color,metal,.39);node.material_override=m
	node.scale=Vector3.ONE*unit;node.position=pos*unit
	return node
func _instrument(unit:float,hologram:bool)->void:
	var stand:Node3D=holder.get_node_or_null("Instrument")
	if stand==null:stand=Node3D.new();stand.name="Instrument";holder.add_child(stand)
	var y:=-4.85 if hologram else -1.86
	_hardware(stand,"Chassis",Vector3(14.2,.65,7.8),Vector3(0,y-.20,0),Color("#28333a"),unit,.55)
	_hardware(stand,"Inset",Vector3(13.8,.12,7.4),Vector3(0,y+.18,0),Color("#384d50"),unit,.10)
	for side in [-1,1]:
		_hardware(stand,"Side"+str(side),Vector3(.32,.43,7.65),Vector3(6.88*side,y+.03,0),Color("#899b9e"),unit,.82)
		for z in [-3.35,3.35]:
			var bolt:=_hardware(stand,"Bolt%d_%d"%[0 if side<0 else 1,0 if z<0 else 1],Vector3(.18,.15,.18),Vector3(6.85*side,y+.16,z),Color("#b5c3c4"),unit,.86)
			bolt.visible=not hologram
	for cell in 8:
		var px:=(float(cell%4)-1.5)*3.4;var pz:=(float(cell/4)-.5)*3.5
		var bay:=_hardware(stand,"CellBay"+str(cell),Vector3(3.12,.24,3.12),Vector3(px,-1.49,pz),Color("#202e33"),unit,.35)
		bay.visible=not hologram
		var rim:=_hardware(stand,"CellRim"+str(cell),Vector3(2.90,.12,.20),Vector3(px,-1.34,pz+1.40),FACE_COLORS[cell].darkened(.28),unit,.14)
		rim.visible=not hologram
	# Projector optical block, lens and amber state lights mounted to the
	# same chassis. Each mathematical cell exists in the computation in
	# either display mode; projection elements never become separate games.
	var projector:=_hardware(stand,"OpticalHead",Vector3(3.42,.84,3.42),Vector3(0,y+.53,0),Color("#495e65"),unit,.65)
	projector.visible=hologram
	var aperture:=_hardware(stand,"OpticalGlass",Vector3(2.9,.12,2.9),Vector3(0,y+1.00,0),Color("#213b41"),unit,.45)
	aperture.visible=hologram
	for j in 5:
		var indicator:=_hardware(stand,"Status"+str(j),Vector3(.24,.08,.23),Vector3(float(j)*.42- .84,y+.25,3.35),Color("#81bdab") if j<3 else Color("#bc7132"),unit)
		indicator.visible=true
	var label:Label3D=stand.get_node_or_null("Serial")
	if label==null:
		label=Label3D.new();label.name="Serial";stand.add_child(label);label.font_size=34;label.pixel_size=.0005;label.rotation.x=-PI*.5;label.modulate=Color("#dce8df");label.outline_size=1
	label.position=Vector3(-4.3,y+.26,3.28)*unit
	label.text="4D · OPTICAL" if hologram else "4D · CELL LAB"
func _project_vertex(q:Array,unit:float)->Vector3:
	var x:float=q[0];var w:float=q[3]
	var xx:=cos(_projection_angle)*x-sin(_projection_angle)*w
	var ww:=sin(_projection_angle)*x+cos(_projection_angle)*w
	return Vector3(xx,float(q[1]),float(q[2]))*unit*2.05*5./(5.-ww)
func _projection_frame(unit:float,visible_:bool):
	var frame:MeshInstance3D=holder.get_node_or_null("4DProjectionFrame")
	if frame==null:
		frame=MeshInstance3D.new();frame.name="4DProjectionFrame";holder.add_child(frame)
		frame.material_override=Geo.material(Color("#a7c7c9"),.4,.4)
	frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;frame.visible=visible_
	if not visible_:
		var old:MeshInstance3D=holder.get_node_or_null("4DCellLattice")
		if old!=null:old.hide()
		return
	var mesh:=ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var points=[]
	for i in 16:
		var q=[]
		for j in 4:q.append((1.5 if i&(1<<j) else -1.5))
		points.append(q)
	for i in 16:
		for j in 4:
			var other:=i^(1<<j)
			if other<i:continue
			mesh.surface_add_vertex(_project_vertex(points[i],unit));mesh.surface_add_vertex(_project_vertex(points[other],unit))
	mesh.surface_end();frame.mesh=mesh
	var lattice:MeshInstance3D=holder.get_node_or_null("4DCellLattice")
	if lattice==null:
		lattice=MeshInstance3D.new();lattice.name="4DCellLattice";holder.add_child(lattice)
		var grid_material:=Geo.material(Color(.4,.77,.80,.19),0.,.6)
		grid_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;grid_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		lattice.material_override=grid_material
	lattice.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;lattice.visible=visible_
	var grid:=ImmediateMesh.new();grid.surface_begin(Mesh.PRIMITIVE_LINES)
	# Exact projected 3×3×3 cell boundaries. Eight 3D lattices share
	# geometric seams, so draw each unique 4D edge once.
	var visited={}
	for fixed in 4:
		for sign_ in [-1,1]:
			for axis in 4:
				if axis==fixed:continue
				var others=[]
				for j in 4:
					if j!=fixed and j!=axis:others.append(j)
				for i in 4:
					for j in 4:
						var p=[0.,0.,0.,0.];p[fixed]=1.5*sign_;p[others[0]]=float(i)-1.5;p[others[1]]=float(j)-1.5
						var q=p.duplicate();p[axis]=-1.5;q[axis]=1.5
						var key:=str([p,q])
						if visited.has(key):continue
						visited[key]=true;grid.surface_add_vertex(_project_vertex(p,unit));grid.surface_add_vertex(_project_vertex(q,unit))
	grid.surface_end();lattice.mesh=grid
func _dot_mesh(index:int)->Mesh:
	var key:="dot"+str(index%8)
	if not meshes.has(key):
		meshes[key]=Geo.hardware_box(Vector3(.88,.88,.88),.075,FACE_COLORS[index%8])
	return meshes[key]
func show_view(v:Dictionary,animate:=false):
	if not is_instance_valid(holder) or v.is_empty():return
	if is_instance_valid(active):active.custom_step(1.0);active.kill()
	active=create_tween();active.set_parallel(true);active.tween_interval(.01)
	var moved:=int(v.get("moves",0))!=_moves
	if moved:_history_page=0
	shown=v.duplicate(true);_elapsed=maxf(_elapsed,float(v.get("elapsed_ms",0))/1000.);_moves=int(v.get("moves",0));_update_status()
	match game:
		"rubik","ghost_cube":_cubes(v,animate)
		"square1":_square(v,animate)
		"hypercube4":_four(v,animate)
	if animate and moved and is_instance_valid(_sound) and not _turn_sounds.is_empty():
		_sound.stream=_turn_sounds[(_moves%mini(2,_turn_sounds.size())) if game!="hypercube4" else mini(2,_turn_sounds.size()-1)];_sound.play()
	if animate:
		active.finished.connect(func():_calculate_bounds();_fit_floor(),CONNECT_ONE_SHOT)
	else:_calculate_bounds();_fit_floor()
func _pick(px:Vector2)->Dictionary:
	if not is_instance_valid(camera):return {}
	var near:=INF;var result={}
	for node:MeshInstance3D in parts.values():
		var aabb:=node.get_aabb()
		var local_from:=node.to_local(camera.project_ray_origin(px))
		var local_dir:=node.global_basis.inverse()*camera.project_ray_normal(px)
		var hit:Variant=aabb.intersects_ray(local_from,local_dir)
		if hit==null:continue
		var world:=node.to_global(hit);var distance:=camera.global_position.distance_squared_to(world)
		if distance>=near:continue
		near=distance;result=node.get_meta("pick",{}).duplicate();result["point"]=holder.to_local(world)
	return result
func _hit_timer(px:Vector2)->bool:
	if not is_instance_valid(_status_plate) or not is_instance_valid(camera):return false
	var origin:=_status_plate.to_local(camera.project_ray_origin(px))
	var direction:=_status_plate.global_basis.inverse()*camera.project_ray_normal(px)
	return _status_plate.get_aabb().intersects_ray(origin,direction)!=null
func pointer_press(px:Vector2)->bool:
	if not is_instance_valid(holder) or shown.is_empty():return false
	pressed=true;press_px=px;last_px=px;_timer_pressed=_hit_timer(px);picked=_pick(px) if not _timer_pressed else {};orbit_only=picked.is_empty() and not _timer_pressed
	return true
func pointer_drag(px:Vector2,delta:Vector2)->bool:
	if not pressed:return false
	last_px=px
	if _timer_pressed:return true
	if orbit_only:
		if game=="hypercube4" and projected:
			_projection_angle+=delta.x*.008;_four(shown)
		else:
			holder.rotate_y(delta.x*.009);holder.rotate_object_local(Vector3.RIGHT,delta.y*.008);_fit_floor()
	return true
func pointer_release(px:Vector2,duration_ms:int)->bool:
	if not pressed:return false
	pressed=false
	var d:=px-press_px
	if _timer_pressed:
		_timer_pressed=false
		var pages:=maxi(1,ceili(float(shown.get("notation",[]).size())/3.))
		_history_page=posmod(_history_page+(-1 if d.x>25. else 1),pages)
		_update_status();return true
	if orbit_only:
		if game=="hypercube4" and d.length()<8. and duration_ms>450:
			projected=not projected;_four(shown)
		return true
	if d.length()<12.:
		if game=="square1" and picked.get("row")=="middle":_emit_id("slice")
		return true
	var acts:Array=shown.get("actions",[])
	if game=="square1":
		if picked.get("row")=="middle":_emit_id("slice")
		else:
			var step:=clampi(roundi(d.length()/55.),1,5)*signi(roundi(d.x if absf(d.x)>absf(d.y) else -d.y))
			_emit_id("%s:%d"%[picked.row,step])
		return true
	# Compare the screen-space displacement a legal signed quarter-turn would
	# induce at the picked point; choose the layer whose tangent best fits drag.
	var best:=-INF;var action={}
	var pos:Array=picked.get("pos",[])
	for a in acts:
		if a.type!="turn" or pos.size()<=a.cell_axis or pos[a.cell_axis]!=a.layer:continue
		if game=="hypercube4" and not projected and a.cell_axis!=picked.get("cell",-1):continue
		var local:Vector3=picked.point;var displacement:=Vector3.ZERO
		if game=="hypercube4":
			var axes=[]
			for j in 4:
				if j!=a.cell_axis:axes.append(j)
			var ai:=axes.find(a.a);var bi:=axes.find(a.b)
			displacement[ai]=-float(pos[a.b]*a.q);displacement[bi]=float(pos[a.a]*a.q)
		else:
			displacement[a.a]=-local[a.b]*a.q;displacement[a.b]=local[a.a]*a.q
		if displacement.length_squared()<.000001:continue
		var first:=camera.unproject_position(holder.to_global(local));var second:=camera.unproject_position(holder.to_global(local+displacement.normalized()*.06))
		var delta:=second-first
		if delta.length_squared()<.01:continue
		var score:=delta.normalized().dot(d.normalized())
		if score>best:best=score;action=a
	if not action.is_empty() and best>.22:action_requested.emit(action.duplicate())
	return true
func _emit_id(id:String):
	for a in shown.get("actions",[]):
		if a.id==id:action_requested.emit(a.duplicate());return
