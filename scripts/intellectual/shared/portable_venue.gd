extends Node
## Borrow a real venue's scene, camera and surfaces. There is no SubViewport,
## new room, world pause, scene replacement or second copy of item state.
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Host=preload("res://scripts/intellectual/shared/host.gd")
const Catalog=preload("res://scripts/books/catalog.gd")
signal changed(instance_id:String)
signal notice(text:String)
signal ready_for_play(instance_id:String)
signal commands_requested(actions:Array)
signal book_requested(book_id:String)
signal exercise_requested(exercise:Dictionary)
signal focus_changed(focused:bool)
var store:Dictionary={}
var location:=""
var scene:Node3D
var camera:Camera3D
var authorizer:Callable
var screen_mapper:Callable
var wallet:Array=[]
var surfaces:Dictionary={}
var parked:Dictionary={}
var host:Node
var anchor:Node3D
var current_id:=""
var current_spot:=""
var reading_node:Node3D
var book_anchor:Node3D
var inventory
var book_id:=""
var glancing:=false
var _pointer:=false
var _book_start:=Vector2.ZERO
var _book_last:=Vector2.ZERO
var _book_hit:=false
var _focus_before_book:=false
var _generation:=0

static func inventory_rows(data:Dictionary)->Array:
	var out:Array=[]
	for record:Dictionary in Store.held(data):
		var row:=Registry.row(str(record.game))
		if row.is_empty():continue
		out.append({"id":str(record.id),"game":str(record.game),"title":str(row.title),
			"placement":str(row.placement),"variant":str(record.get("variant","")),
			"book_id":str(row.book_id),"started":record.get("state")!=null})
	out.sort_custom(func(a,b):return a.id<b.id)
	return out

func setup(data:Dictionary,venue_id:String,world:Node3D,world_camera:Camera3D,permit:Callable,account:Array=[],coordinate_mapper:Callable=Callable())->bool:
	if not is_instance_valid(world) or not is_instance_valid(world_camera) or not permit.is_valid() or venue_id.is_empty() or venue_id=="inventory":return false
	if not world.is_inside_tree() or not world.is_ancestor_of(world_camera):return false
	if world.get_world_3d()!=world_camera.get_world_3d() or not data.get("instances") is Dictionary:return false
	close()
	store=data;location=venue_id;scene=world;camera=world_camera;authorizer=permit;wallet=account;screen_mapper=coordinate_mapper;surfaces.clear()
	return true

func register_surface(spot:String,support:Node3D,local_pose:Transform3D,extent:Vector2,clearance:Callable=Callable())->bool:
	if spot.is_empty() or spot in surfaces or extent.x<=0. or extent.y<=0. or not extent.is_finite():return false
	if not is_instance_valid(scene) or not is_instance_valid(support) or not scene.is_ancestor_of(support):return false
	if support.get_world_3d()!=camera.get_world_3d() or not local_pose.is_finite():return false
	surfaces[spot]={"support":support,"pose":local_pose,"extent":extent,"clearance":clearance}
	return true

func _permit(op:String,spot:String,id:String)->bool:
	return is_instance_valid(scene) and is_instance_valid(camera) and scene.is_inside_tree() and authorizer.is_valid() and bool(authorizer.call(op,location,spot,id))

func _record(id:String)->Dictionary:return store.get("instances",{}).get(id,{})

func _required(id:String)->Vector2:
	var row:=Registry.row(str(_record(id).get("game","")))
	if row.is_empty():return Vector2.ZERO
	return Vector2(float(row.extent[0]),float(row.extent[1]))

func _surface_ok(spot:String,id:String,check_clear:=true)->bool:
	var spec:Dictionary=surfaces.get(spot,{})
	if spec.is_empty() or not is_instance_valid(spec.support):return false
	var size:=_required(id)
	if size==Vector2.ZERO or size.x>spec.extent.x or size.y>spec.extent.y:return false
	if check_clear and spec.clearance.is_valid() and not bool(spec.clearance.call(spec.support.global_transform*spec.pose,size,id)):return false
	# Named spots may be different regions of the same table. The canonical
	# record prevents duplicates at a single spot; SAT prevents actual overlap
	# even across different names.
	for r:Dictionary in Store.placed(store,location):
		if r.id==id or not surfaces.has(r.anchor):continue
		var other:Dictionary=surfaces[r.anchor]
		if not is_instance_valid(other.support):continue
		if _regions_overlap(spec.support.global_transform*spec.pose,size,other.support.global_transform*other.pose,_required(str(r.id))):return false
	return true

static func _regions_overlap(a:Transform3D,sa:Vector2,b:Transform3D,sb:Vector2)->bool:
	if absf(a.origin.y-b.origin.y)>.25:return false
	var ac:=Vector2(a.origin.x,a.origin.z);var bc:=Vector2(b.origin.x,b.origin.z)
	var ax:=Vector2(a.basis.x.x,a.basis.x.z);var az:=Vector2(a.basis.z.x,a.basis.z.z)
	var bx:=Vector2(b.basis.x.x,b.basis.x.z);var bz:=Vector2(b.basis.z.x,b.basis.z.z)
	for axis:Vector2 in [ax.normalized(),az.normalized(),bx.normalized(),bz.normalized()]:
		if axis.length_squared()<.01:continue
		var ra:float=.5*(absf(ax.dot(axis))*sa.x+absf(az.dot(axis))*sa.y)
		var rb:float=.5*(absf(bx.dot(axis))*sb.x+absf(bz.dot(axis))*sb.y)
		if absf((bc-ac).dot(axis))>=ra+rb+.01:return false
	return true

func place_from_inventory(id:String,spot:String,play:=true)->bool:
	var record:=_record(id)
	if record.is_empty() or record.location!="inventory" or not _permit("place",spot,id) or not _surface_ok(spot,id):
		notice.emit("Нет свободной подходящей поверхности рядом.");return false
	if is_instance_valid(host) and host.busy():return false
	var previous_id:=current_id
	if previous_id==id and is_instance_valid(host):
		if not host.place(location,spot):return false
	else:
		if not Store.move(store,id,location,spot):return false
		changed.emit(id)
	_release_current(true)
	if not mount_placed(spot,play):notice.emit("Предмет размещён и сохранён. Откройте его позже у этого стола.")
	return true

func take(spot:String)->bool:
	var r:=Store.at(store,location,spot)
	if not surfaces.has(spot) or not is_instance_valid(surfaces[spot].support) or r.is_empty() or not _permit("take",spot,str(r.id)):return false
	if is_instance_valid(host) and host.busy():return false
	if current_id==r.id and is_instance_valid(host):
		if not host.take_into_inventory():return false
		_release_current(false)
	elif parked.has(r.id):
		var saved:Dictionary=parked[r.id]
		if not is_instance_valid(saved.host) or saved.host.busy() or not saved.host.take_into_inventory():return false
		parked.erase(r.id);saved.host.queue_free()
		if is_instance_valid(saved.anchor):saved.anchor.queue_free()
	else:
		if not Store.move(store,str(r.id),"inventory",""):return false
		changed.emit(str(r.id))
	return true

func mount_held(id:String)->bool:
	var r:=_record(id)
	if r.is_empty() or r.location!="inventory" or Registry.row(r.game).get("placement")!="held" or not _permit("held","",id):return false
	if is_instance_valid(host) and host.busy():return false
	_release_current(true)
	anchor=Node3D.new();anchor.name="PortableHeldAnchor";camera.add_child(anchor)
	anchor.transform=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,0,-.38))
	return _mount(id,"",_required(id),true)

func mount_placed(spot:String,play:=true)->bool:
	var r:=Store.at(store,location,spot)
	if r.is_empty() or not _permit("mount" if play else "observe",spot,str(r.id)) or not _surface_ok(spot,str(r.id)):return false
	if is_instance_valid(host) and host.busy():return false
	if current_id==str(r.id) and is_instance_valid(host):return set_glancing(not play)
	_release_current(true)
	if parked.has(r.id):
		var saved:Dictionary=parked[r.id];parked.erase(r.id)
		if is_instance_valid(saved.host) and is_instance_valid(saved.anchor) and saved.host.record.id==r.id:
			host=saved.host;anchor=saved.anchor;current_id=str(r.id);current_spot=spot;glancing=not play
			host.set_focus(play);focus_changed.emit(play);ready_for_play.emit(current_id);return true
	var spec:Dictionary=surfaces[spot]
	anchor=Node3D.new();anchor.name="PortableTableAnchor";spec.support.add_child(anchor);anchor.transform=spec.pose
	return _mount(str(r.id),spot,_required(str(r.id)),play)

func _mount(id:String,spot:String,extent:Vector2,play:bool)->bool:
	if Registry.provider_for(str(_record(id).get("game","")))==null or Registry.surface_for(str(_record(id).get("game","")))==null:
		if is_instance_valid(anchor):anchor.queue_free();anchor=null
		return false
	current_id=id;current_spot=spot;glancing=not play
	_generation+=1;var generation:=_generation
	host=Host.new();host.setup(store,id,anchor,camera,extent,wallet)
	host.changed.connect(func(instance):changed.emit(instance))
	host.notice.connect(func(message):notice.emit(message))
	host.ready_for_play.connect(func():
		if generation==_generation and is_instance_valid(host):ready_for_play.emit(id))
	host.commands_requested.connect(func(actions):if current_id==id and not glancing and not is_instance_valid(reading_node):commands_requested.emit(actions))
	host.book_requested.connect(func(book_item):book_requested.emit(book_item))
	host.set_focus(play)
	add_child(host)
	focus_changed.emit(play)
	return true

func set_glancing(value:bool)->bool:
	if not is_instance_valid(host) or is_instance_valid(reading_node):return false
	if not value and not _permit("mount" if not current_spot.is_empty() else "held",current_spot,current_id):return false
	glancing=value;host.set_focus(not value);_pointer=false
	focus_changed.emit(not value)
	return true

func park()->bool:
	# Leave the actual physical object on its table; the owner can walk and
	# look normally. The paused session is still the same durable record.
	if current_spot.is_empty():return false
	return set_glancing(true)

func request_book()->bool:
	if current_id.is_empty():return false
	var item:=Catalog.item_for_intellectual(str(_record(current_id).get("game","")))
	if item.is_empty():return false
	book_requested.emit(item);return true

func open_book(item:String,owner_inventory)->bool:
	if not is_instance_valid(camera) or is_instance_valid(reading_node) or owner_inventory==null or not owner_inventory.has_method("owns_book") or not owner_inventory.owns_book(item):return false
	if not Catalog.is_rich(item) or not _permit("read",current_spot,current_id):return false
	if is_instance_valid(host) and host.busy():return false
	inventory=owner_inventory;book_id=item;_focus_before_book=is_instance_valid(host) and not glancing
	if is_instance_valid(host):host.set_focus(false)
	book_anchor=Node3D.new();book_anchor.name="PortableBookAnchor";camera.add_child(book_anchor)
	book_anchor.transform=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,0,-.70))
	var script:=load("res://scripts/cards/spatial/book_3d.gd") as Script
	if script==null or not script.can_instantiate():close_book();return false
	reading_node=script.new();book_anchor.add_child(reading_node)
	var ok:bool=reading_node.setup(Catalog.rich_id(item),inventory.card_book_progress(),camera,Vector2(.58,.42))
	if not ok:close_book();return false
	reading_node.changed.connect(_save_book)
	reading_node.exercise_requested.connect(func(ex):exercise_requested.emit(ex))
	reading_node.begin_inspection();_save_book();focus_changed.emit(false)
	return true

func _save_book()->void:
	if is_instance_valid(reading_node) and inventory!=null:
		inventory.set_card_book_progress(reading_node.reading)
		inventory.mark_book(book_id,reading_node.legacy_page())

func close_book()->void:
	_save_book()
	if is_instance_valid(book_anchor):book_anchor.queue_free()
	book_anchor=null;reading_node=null;book_id="";inventory=null;_pointer=false
	if is_instance_valid(host):host.set_focus(_focus_before_book and not glancing);focus_changed.emit(_focus_before_book and not glancing)
	_focus_before_book=false

func _process(_dt:float)->void:
	if is_instance_valid(reading_node) and is_instance_valid(camera) and is_instance_valid(book_anchor):
		# Fit existing camera's real frustum; never move the camera or change FOV.
		var pts:PackedVector3Array=reading_node.visual_fit_points()
		var aspect:=float(camera.get_viewport().size.x)/maxf(1.,camera.get_viewport().size.y)
		var t:=tan(deg_to_rad(camera.fov*.5));var need:=.20
		for point in pts:
			var p:=camera.to_local(point)
			need=maxf(need,p.z-book_anchor.position.z+maxf(absf(p.x)/(aspect*t*.91),absf(p.y)/(t*.91)))
		book_anchor.position.z=-maxf(need,.25)
	if not current_id.is_empty() and (not is_instance_valid(scene) or not is_instance_valid(camera) or not is_instance_valid(anchor)):close()

func _screen(px:Vector2)->Vector2:
	return screen_mapper.call(px) if screen_mapper.is_valid() else px

func pointer_press(px:Vector2)->bool:
	var p:=_screen(px)
	if is_instance_valid(reading_node):
		if reading_node.is_transitioning():return false
		_pointer=true;_book_start=p;_book_last=p;_book_hit=reading_node.hit_book(p)
		return true
	return not glancing and is_instance_valid(host) and host.pointer_press(p)

func pointer_drag(px:Vector2,delta:Vector2)->bool:
	var p:=_screen(px);var d:=p-_screen(px-delta)
	if is_instance_valid(reading_node) and _pointer:
		if _book_hit and reading_node.is_inspecting():reading_node.inspect_drag(p-_book_last)
		_book_last=p;return true
	return not glancing and is_instance_valid(host) and host.pointer_drag(p,d)

func pointer_release(px:Vector2,duration_ms:int)->bool:
	var p:=_screen(px)
	if is_instance_valid(reading_node) and _pointer:
		_pointer=false;var d:=p-_book_start
		if reading_node.is_inspecting():reading_node.inspect_release()
		if not _book_hit and d.y>45. and d.y>absf(d.x)*1.25:close_book();return true
		if _book_hit and not reading_node.is_inspecting() and absf(d.x)>40. and absf(d.x)>absf(d.y):reading_node.swipe_book(d)
		elif _book_hit and d.length()<12.:reading_node.choose_screen(p)
		return true
	return not glancing and is_instance_valid(host) and host.pointer_release(p,duration_ms)

func _release_current(retain_placed:bool)->void:
	_generation+=1;close_book()
	var old:=host;host=null
	var r:=_record(current_id)
	if retain_placed and not current_spot.is_empty() and not r.is_empty() and r.location==location and r.anchor==current_spot and is_instance_valid(old) and not old.busy() and is_instance_valid(anchor):
		old.set_focus(false);parked[current_id]={"host":old,"anchor":anchor,"spot":current_spot}
	else:
		if is_instance_valid(old):old.suspend();old.queue_free()
		if is_instance_valid(anchor):anchor.queue_free()
	anchor=null;current_id="";current_spot="";glancing=false;_pointer=false
	focus_changed.emit(false)

func close()->void:
	_release_current(false)
	for saved:Dictionary in parked.values():
		if is_instance_valid(saved.host):saved.host.suspend();saved.host.queue_free()
		if is_instance_valid(saved.anchor):saved.anchor.queue_free()
	parked.clear()

func _exit_tree()->void:close()

## The original house layout is top-down Control/Node2D. Only its actual 3D
## kitchen provides a real table and playable Camera3D. No guessed anchor.
func bind_kitchen(room,data:Dictionary,venue_id:String,account:Array=[])->bool:
	var stage=room.get("stage")
	if not is_instance_valid(stage):return false
	var permit:=func(op:String,_venue:String,spot:String,_id:String)->bool:
		if not is_instance_valid(room) or not room.visible or bool(room.get("inactive")) or not is_instance_valid(stage.camera) or not stage.camera.current:return false
		if op in ["held","read","observe"]:return true
		if not spot.begins_with("dining_table") or not is_instance_valid(stage.player):return false
		var table:Node3D=stage.anchors.get("table")
		# Reach checks use the real walking body, not the held-object anchor.
		var p:Vector3=stage.player.global_position-table.global_position
		return Vector2(p.x,p.z).length()<=1.85
	var mapper:=func(px:Vector2)->Vector2:
		var frame:Control=room.get("scene")
		if not is_instance_valid(frame) or frame.size.x<=0. or frame.size.y<=0.:return px
		return (px-frame.global_position)*Vector2(stage.camera.get_viewport().size)/frame.size
	if not setup(data,venue_id,stage,stage.camera,permit,account,mapper):return false
	var table:Node3D=stage.anchors.get("table")
	if not is_instance_valid(table):return false
	# stage.gd _stations: physical table body (.79 center, .105 height);
	# the crafted dining-table mesh shares this contact plane. Avoid recipe
	# folio and loose ingredients instead of concealing or relocating them.
	var clear:=func(pose:Transform3D,rect:Vector2,_id:String):return _kitchen_clear(stage,pose,rect)
	var result:=register_surface("dining_table",table,Transform3D(Basis.IDENTITY,Vector3(0,.053,0)),Vector2(1.50,.84),clear)
	# Fixed recipe folio at (1.82,.88,.51) must remain physically visible.
	# Side zones let small games fit after loose supplies are moved.
	result=register_surface("dining_table_left",table,Transform3D(Basis.IDENTITY,Vector3(-.48,.053,0)),Vector2(.60,.82),clear) and result
	result=register_surface("dining_table_right",table,Transform3D(Basis.IDENTITY,Vector3(.51,.053,0)),Vector2(.52,.82),clear) and result
	result=register_surface("dining_table_front",table,Transform3D(Basis.IDENTITY,Vector3(0,.053,.27)),Vector2(1.50,.34),clear) and result
	return result

static func _kitchen_clear(stage,pose:Transform3D,rect:Vector2)->bool:
	var objects:Array=stage.props.values()
	var recipe:Node3D=stage.anchors.get("recipe")
	if is_instance_valid(recipe):objects.append(recipe)
	for node in objects:
		if not is_instance_valid(node) or not node.is_visible_in_tree():continue
		var p:Vector3=pose.affine_inverse()*node.global_position
		if absf(p.y)>.36:continue
		var radius:=.13
		if node.has_meta("carry_radius"):radius=maxf(.035,float(node.get_meta("carry_radius")))
		if node==recipe:radius=.19
		if absf(p.x)<rect.x*.5+radius and absf(p.z)<rect.y*.5+radius:return false
	return true
