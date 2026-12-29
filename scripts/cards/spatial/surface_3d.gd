extends Node3D
## Physical card table. Its local X/Z plane is positioned by the host;
## all hit-testing is performed in mesh-local coordinates without physics bodies.
const Layout=preload("res://scripts/cards/spatial/layout_3d.gd")
const CardVisual=preload("res://scripts/cards/spatial/card_visual_3d.gd")
const MAX_CARDS=104
signal action_requested(action:Dictionary)
signal selection_changed(zone:String,card:int)
var selected_zone:=""
var selected_card:=-2
var _extent:=Vector2(1.0,0.8)
var _camera:Camera3D
var _view:Dictionary={}
var _active:Dictionary={}
var _retiring:Dictionary={}
var _pool:Array[Node3D]=[]
var _motion:Dictionary={}
var _zones:Array=[]
var _epoch:=0
var _slot_mark:MeshInstance3D
var _slot_mesh:ImmediateMesh
var _slot_stamp:=""

func setup(extent:Vector2,camera:Camera3D)->void:
	_extent=Vector2(maxf(extent.x,.1),maxf(extent.y,.1))
	_camera=camera
	if not _view.is_empty(): show_view(_view,false)

func warm(count:int=MAX_CARDS)->void:
	# Explicit host prewarm: make all shared mesh variants and retain a bounded
	# set of hidden card nodes before entering any interactive table.
	CardVisual.warm()
	_ensure_slot_marker()
	var total:int=_pool.size()+_active.size()+_retiring.size()
	for i in range(total,clampi(count,0,MAX_CARDS)):
		var node:Node3D=CardVisual.make(-1,-1,true)
		add_child(node)
		_stash(node)

func clear()->void:
	_epoch+=1
	for t:Tween in _motion.values():
		if is_instance_valid(t):t.kill()
	_motion.clear()
	for node:Node3D in _active.values():_stash(node)
	for node:Node3D in _retiring.values():_stash(node)
	_active.clear()
	_retiring.clear()
	_view.clear()
	_zones.clear()
	_slot_stamp=""
	if is_instance_valid(_slot_mesh):_slot_mesh.clear_surfaces()
	selected_zone=""
	selected_card=-2

func _stash(node:Node3D)->void:
	node.hide()
	_pool.append(node)

func _take(data:Dictionary)->Node3D:
	if not _pool.is_empty():
		var n:Node3D=_pool.pop_back()
		n.show()
		return n
	var node:Node3D=CardVisual.make(int(data.id),int(data.display),bool(data.down))
	add_child(node)
	return node

func _cancel(key:String)->void:
	var t:Tween=_motion.get(key)
	if is_instance_valid(t):t.kill()
	_motion.erase(key)

func _finish_motion(key:String,t:Tween)->void:
	if _motion.get(key)==t:_motion.erase(key)

func _reclaim(key:String,node:Node3D)->void:
	if _retiring.get(key)!=node:return
	_cancel(key)
	_retiring.erase(key)
	_stash(node)

func show_view(view:Dictionary,deal:=false)->void:
	_view=view.duplicate(true)
	selected_zone=""
	selected_card=-2
	var composition:Dictionary=Layout.compose(_view,_extent)
	_zones=composition.get("zones",[])
	_refresh_slot_marks()
	var desired:Dictionary={}
	for data:Dictionary in composition.get("cards",[]):
		var key:=str(data.key)
		if desired.size()<MAX_CARDS:desired[key]=data
	# Match revealed cards to an existing opaque slot from the same zone:
	# preserve the node for a physical flip instead of spawning a second card.
	for key:String in desired:
		if _active.has(key) or _retiring.has(key):continue
		var data:Dictionary=desired[key]
		if bool(data.down):continue
		var candidates:Array=[]
		for old:String in _active.keys():
			var node:Node3D=_active[old]
			if desired.has(old) or not bool(node.get_meta("down",false)):continue
			candidates.append(old)
		# Prefer a reveal in the same slot; otherwise animate the topmost
		# disappearing opaque card to its freshly revealed destination.
		var pick:=""
		var highest:=-INF
		for old:String in candidates:
			var n:Node3D=_active[old]
			var score:=n.position.y+(1.0 if n.get_meta("zone","")==data.zone else 0.0)
			if score>highest:highest=score;pick=old
		if not pick.is_empty():
			var node:Node3D=_active[pick]
			_cancel(pick)
			_active.erase(pick)
			_active[key]=node
	for key:String in _active.keys():
		if desired.has(key):continue
		_cancel(key)
		var node:Node3D=_active[key]
		_active.erase(key)
		_retiring[key]=node
		node.highlight(false)
		var t:=create_tween()
		_motion[key]=t
		t.tween_property(node,"position",Vector3(0,.045,-_extent.y*.42),.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(node,"scale",node.scale*.25,.24)
		t.tween_callback(_reclaim.bind(key,node))
	var idx:=0
	for key:String in desired:
		var data:Dictionary=desired[key]
		var node:Node3D=_active.get(key)
		var fresh:=node==null
		if node==null and _retiring.has(key):
			_cancel(key)
			node=_retiring[key]
			_retiring.erase(key)
			fresh=false
		if node==null:
			# Bound total physical meshes, even on a full new deal while old
			# cards are still collecting: reclaim one departing card early.
			if _active.size()+_retiring.size()+_pool.size()>=MAX_CARDS and _pool.is_empty() and not _retiring.is_empty():
				var retiring_key:String=_retiring.keys()[0]
				_reclaim(retiring_key,_retiring[retiring_key])
			node=_take(data)
		_active[key]=node
		_cancel(key)
		var old_down:bool=node.get_meta("bound_down",bool(data.down))
		var old_id:int=int(node.get_meta("bound_id",-1000))
		var old_display:int=int(node.get_meta("bound_display",-1000))
		node.set_meta("zone",data.zone)
		node.set_meta("id",int(data.id))
		node.set_meta("down",bool(data.down))
		node.set_meta("display",int(data.display))
		node.highlight(false)
		if fresh or (old_down==bool(data.down) and (old_id!=int(data.id) or old_display!=int(data.display))):
			_bind_card(node,int(data.id),int(data.display),bool(data.down))
		var target:Vector3=data.position
		var width:=float(data.width)
		var rotation_y:=float(data.rotation_y)
		var scale_target:=Vector3.ONE*width
		if fresh:
			node.position=Vector3(0,.045,-_extent.y*.42) if deal else target+Vector3(0,.018,0)
			node.rotation=Vector3(0,rotation_y,0)
			node.scale=scale_target
		var t:=create_tween()
		_motion[key]=t
		if deal and fresh:t.tween_interval(minf(.64,idx*.012))
		var rotate_y:=node.rotation.y+wrapf(rotation_y-node.rotation.y,-PI,PI)
		t.tween_property(node,"position",target,.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(node,"rotation:y",rotate_y,.28)
		t.parallel().tween_property(node,"scale",scale_target,.28)
		if not fresh and old_down!=bool(data.down):
			# Tilt the actual card to vertical, change visible binding at its edge,
			# then return to the plane. No fake squash/stretch of the artwork.
			t.parallel().tween_property(node,"rotation:z",PI*.5,.14)
			t.parallel().tween_callback(_bind_card.bind(node,int(data.id),int(data.display),bool(data.down))).set_delay(.14)
			t.tween_property(node,"rotation:z",0.,.14)
		else:
			t.parallel().tween_property(node,"rotation:z",0.,.14)
		t.tween_callback(_finish_motion.bind(key,t))
		idx+=1

func available_actions()->Array:
	var out:Array=[]
	for a in _view.get("actions",[]):
		if not a is Dictionary:continue
		if selected_zone.is_empty() or String(a.get("from","")).is_empty() or (String(a.get("from",""))==selected_zone and (selected_card<0 or int(a.get("card",selected_card))==selected_card)):out.append(a)
	return out

func choose_zone(id:String,card:int)->void:
	if not selected_zone.is_empty():
		var matches:Array=[]
		for a in available_actions():
			if String(a.get("to",""))==id and not String(a.get("from","")).is_empty():matches.append(a)
		if matches.size()==1:action_requested.emit(matches[0]);return
	var source:Array=[]
	for a:Dictionary in _view.get("actions",[]):
		if String(a.get("from",""))==id and (card<0 or int(a.get("card",card))==card):source.append(a)
	# One tap for unambiguous actions that naturally play/draw a card.
	# Two taps remain necessary for a move between multiple possible
	# solitaire destinations and ambiguous Durak defense targets.
	if source.size()==1:
		var action:Dictionary=source[0]
		var kind:=String(action.get("type",""))
		if String(action.get("to","")).is_empty() or kind in ["draw","deal","recycle","take","play","discard","attack","transfer","defend"] or String(action.get("id","")).begins_with("play:"):
			action_requested.emit(action);return
	if selected_zone==id and selected_card==card:
		selected_zone=""
		selected_card=-2
	else:
		selected_zone=id
		selected_card=card
	for node:Node3D in _active.values():
		node.highlight(node.get_meta("zone","")==selected_zone and int(node.get_meta("id",-2))==selected_card)
	selection_changed.emit(selected_zone,selected_card)

func choose_screen(screen:Vector2)->bool:
	if not is_instance_valid(_camera) or not _camera.is_inside_tree() or not is_visible_in_tree() or _view.is_empty():return false
	var origin:=_camera.project_ray_origin(screen)
	var direction:=_camera.project_ray_normal(screen)
	var best:=INF
	var found:Node3D
	# Test actual moving card transforms, not cached target positions.
	for node:Node3D in _active.values():
		if not node.is_visible_in_tree():continue
		var local_origin:=node.to_local(origin)
		var local_dir:=node.global_transform.basis.inverse()*direction
		if absf(local_dir.y)<1e-7:continue
		var d:=-local_origin.y/local_dir.y
		var at:=local_origin+d*local_dir
		if d>=0. and d<best and absf(at.x)<=.5 and absf(at.z)<=.7:
			best=d
			found=node
	if is_instance_valid(found):
		var card:int=int(found.get_meta("id",-2))
		if bool(found.get_meta("down",false)):card=-1
		choose_zone(String(found.get_meta("zone","")),card)
		return true
	# Empty zones use the local table coordinate system, including rotation.
	var local_origin:=to_local(origin)
	var local_dir:=global_transform.basis.inverse()*direction
	if absf(local_dir.y)<1e-7:return false
	var chosen:=""
	for zone:Dictionary in _zones:
		var pos:Vector3=zone.position
		var d:=(pos.y-local_origin.y)/local_dir.y
		if d<0. or d>=best:continue
		var at:=(local_origin+d*local_dir-pos).rotated(Vector3.UP,-float(zone.rotation_y))
		var bounds:Vector2=zone.size
		if absf(at.x)<=bounds.x*.5 and absf(at.z)<=bounds.y*.5:
			best=d
			chosen=String(zone.id)
	if chosen.is_empty():return false
	choose_zone(chosen,-2)
	return true


func _bind_card(node:Node3D,id:int,display:int,down:bool)->void:
	node.bind(id,display,down)
	node.set_meta("bound_down",down)
	node.set_meta("bound_id",id)
	node.set_meta("bound_display",display)

# Empty stock/foundation/freecell/column locations are subtle physical
# markings on the felt, not screen-space controls or floating labels.
# One pooled mesh, only changed when emptiness or table geometry changes.
func _ensure_slot_marker()->void:
	if is_instance_valid(_slot_mark):return
	_slot_mesh=ImmediateMesh.new()
	_slot_mark=MeshInstance3D.new();_slot_mark.name="Empty card places"
	_slot_mark.mesh=_slot_mesh;_slot_mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("#b2ad7c");material.roughness=1.
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	_slot_mark.material_override=material
	add_child(_slot_mark)
func _refresh_slot_marks()->void:
	var empty:Dictionary={}
	for zone:Dictionary in _view.get("zones",[]):
		if zone.has("seat") or zone.get("layout")=="grid":continue
		if zone.get("cards",[]).is_empty():empty[String(zone.id)]=true
	var marks:Array=[]
	for zone:Dictionary in _zones:
		if empty.has(String(zone.id)):marks.append(zone)
	var stamp:=str(marks)
	if stamp==_slot_stamp:return
	_slot_stamp=stamp;_ensure_slot_marker();_slot_mesh.clear_surfaces()
	if marks.is_empty():return
	_slot_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for zone:Dictionary in marks:
		var half:Vector2=zone.size*.474
		var thick:=maxf(.0009,half.x*.055)
		var short:=half.x*.50
		var long:=half.y*.38
		# Four L-shaped corner stitches; empty missing pyramid cards are
		# deliberately NOT outlined to avoid making removed cards look present.
		for x:float in [-1.,1.]:
			for z:float in [-1.,1.]:
				var c:=Vector2(x*half.x,z*half.y)
				_slot_strip(zone,c,c-Vector2(x*short,0),thick)
				_slot_strip(zone,c,c-Vector2(0,z*long),thick)
	_slot_mesh.surface_end()
func _slot_strip(zone:Dictionary,a:Vector2,b:Vector2,thick:float)->void:
	var side:=(b-a).normalized().orthogonal()*thick*.5
	var yaw:=float(zone.rotation_y)
	var origin:Vector3=zone.position
	origin.y=.0012
	for p:Vector2 in [a-side,a+side,b+side,a-side,b+side,b-side]:
		_slot_mesh.surface_set_normal(Vector3.UP)
		_slot_mesh.surface_add_vertex(origin+Vector3(p.x,0.,p.y).rotated(Vector3.UP,yaw))
