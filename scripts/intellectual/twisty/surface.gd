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

func setup(id:String,v:String,e:Vector2,cam:Camera3D):
	game=id;variant=v;extent=e;camera=cam
	if is_instance_valid(holder):holder.queue_free()
	holder=Node3D.new();holder.name="PhysicalPuzzle";add_child(holder)
	parts.clear();meshes.clear()
	holder.position.y=minf(e.x,e.y)*.50
	holder.rotation=Vector3(.62,0,0) if game=="hypercube4" else Vector3(.20,.35,0)
	_scale=minf(e.x,e.y)*.51
	if not is_instance_valid(_sound):
		_sound=AudioStreamPlayer3D.new();add_child(_sound)
		for p in ["res://assets/audio/jobs/guard/foley/button_1.ogg","res://assets/audio/jobs/guard/foley/button_2.ogg","res://assets/audio/jobs/guard/foley/drawer_contact.ogg"]:
			if ResourceLoader.exists(p):_sound.stream=load(p);break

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
				var dest:=Vector3(xx,float(q[1]),float(q[2]))*unit*2.7*f
				if animate and node.has_meta("made"):active.parallel().tween_property(node,"position",dest,.24)
				else:node.position=dest
				node.scale=Vector3.ONE*unit*f*.47;node.set_meta("made",true)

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
				node.scale=Vector3.ONE*unit*.86;node.set_meta("made",true)

	_clear_unused(seen)
	_labels(not projected,unit)
	_projection_frame(unit,projected)
func _labels(visible_:bool,unit:float):
	for cell in 8:
		var key:="CellAxis%d"%cell
		var text:Label3D=holder.get_node_or_null(key)
		if text==null:
			text=Label3D.new();text.name=key;holder.add_child(text);text.text="XYZW"[cell/2]+("+" if cell%2 else "−");text.font_size=40;text.pixel_size=.00055;text.modulate=FACE_COLORS[cell];text.billboard=BaseMaterial3D.BILLBOARD_ENABLED;text.outline_size=4
		text.position=Vector3((float(cell%4)-1.5)*unit*3.4,unit*1.6,(float(cell/4)-.5)*unit*3.5)
		text.visible=visible_
	# Open instrument carriage: low chamfered supports keep the eight 3D
	# cells readable, physically situated, without hiding their bottom stickers.
	for j in 2:
		var key:="Rail%d"%j
		var rail:MeshInstance3D=holder.get_node_or_null(key)
		if rail==null:
			rail=MeshInstance3D.new();rail.name=key;holder.add_child(rail)
			rail.mesh=Geo.cubie([0,0,0],3,false);rail.material_override=Geo.material(Color("#394752"),.7,.34)
		rail.position=Vector3(0,-unit*1.72,(float(j)-.5)*unit*3.5)
		rail.scale=Vector3(unit*13.4,unit*.24,unit*2.8)
		rail.visible=visible_
func _project_vertex(q:Array,unit:float)->Vector3:
	var x:float=q[0];var w:float=q[3]
	var xx:=cos(_projection_angle)*x-sin(_projection_angle)*w
	var ww:=sin(_projection_angle)*x+cos(_projection_angle)*w
	return Vector3(xx,float(q[1]),float(q[2]))*unit*2.7*5./(5.-ww)
func _projection_frame(unit:float,visible_:bool):
	var frame:MeshInstance3D=holder.get_node_or_null("4DProjectionFrame")
	if frame==null:
		frame=MeshInstance3D.new();frame.name="4DProjectionFrame";holder.add_child(frame)
		frame.material_override=Geo.material(Color("#a7c7c9"),.4,.4)
	frame.visible=visible_
	if not visible_:return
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
func _dot_mesh(index:int)->Mesh:
	var key:="dot"+str(index%8)
	if not meshes.has(key):
		var box:=BoxMesh.new();box.size=Vector3(.88,.88,.88);box.material=Geo.material(FACE_COLORS[index%8]);meshes[key]=box
	return meshes[key]
func show_view(v:Dictionary,animate:=false):
	if not is_instance_valid(holder) or v.is_empty():return
	if is_instance_valid(active):active.custom_step(1.0);active.kill()
	active=create_tween();active.set_parallel(true);active.tween_interval(.01)
	shown=v.duplicate(true)
	match game:
		"rubik","ghost_cube":_cubes(v,animate)
		"square1":_square(v,animate)
		"hypercube4":_four(v,animate)
	if animate and is_instance_valid(_sound) and _sound.stream!=null:_sound.play()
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
func pointer_press(px:Vector2)->bool:
	if not is_instance_valid(holder) or shown.is_empty():return false
	pressed=true;press_px=px;last_px=px;picked=_pick(px);orbit_only=picked.is_empty()
	return true
func pointer_drag(px:Vector2,delta:Vector2)->bool:
	if not pressed:return false
	last_px=px
	if orbit_only:
		if game=="hypercube4" and projected:
			_projection_angle+=delta.x*.008;_four(shown)
		else:
			holder.rotate_y(delta.x*.009);holder.rotate_object_local(Vector3.RIGHT,delta.y*.008)
	return true
func pointer_release(px:Vector2,duration_ms:int)->bool:
	if not pressed:return false
	pressed=false
	var d:=px-press_px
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
