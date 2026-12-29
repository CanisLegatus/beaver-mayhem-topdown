extends SceneTree
const Venue=preload("res://scripts/intellectual/shared/portable_venue.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Inventory=preload("res://scripts/systems/inventory.gd")
var checks:=0
var bad:=0
var denied:=false
var clear:=true
func ck(ok:bool,what:String):
	checks+=1
	if not ok:bad+=1;printerr(what)
func wait_for(v:Node)->void:
	for i in 300:
		await process_frame
		if not is_instance_valid(v.host):return
		if not v.host.busy() and not v.host.observation.is_empty():return
		await create_timer(.004).timeout
func _initialize():call_deferred("_start")
func _start():
	var world=Node3D.new();root.add_child(world)
	var camera=Camera3D.new();world.add_child(camera);camera.position=Vector3(0,1.4,1.6);camera.look_at(Vector3(0,.8,0));camera.make_current()
	var table=Node3D.new();world.add_child(table);table.position.y=.80
	var data:=Store.fresh()
	var record:=Store.create(data,"guard","cabinet:rubik","rubik",23)
	var other:=Store.create(data,"guard","cabinet:ghost_cube","ghost_cube",24)
	var board:=Store.create(data,"guard","cabinet:hypercube4","hypercube4",25)
	var id:String=record.id;var other_id:String=other.id
	for r in [record,other,board]:Store.move(data,r.id,"inventory","")
	var permit:=func(_op:String,_venue:String,_spot:String,_id:String):return not denied
	var venue:=Venue.new();root.add_child(venue)
	ck(venue.setup(data,"home:kitchen:test",world,camera,permit),"setup real existing Node3D camera")
	ck(venue.register_surface("table",table,Transform3D.IDENTITY,Vector2(1.4,.85),func(_pose,_rect,_id):return clear),"actual support")
	ck(venue.register_surface("overlap",table,Transform3D.IDENTITY,Vector2(.50,.45)),"overlap spot")
	ck(venue.register_surface("tiny",table,Transform3D(Basis.IDENTITY,Vector3(.62,0,0)),Vector2(.15,.16)),"tiny spot")
	ck(Venue.inventory_rows(data).size()==3,"all canonical IDs visible")
	denied=true;ck(not venue.mount_held(id),"denied held action");denied=false
	ck(not venue.mount_held(board.id),"no handheld fabricated tabletop board")
	ck(venue.mount_held(id),"take same item into actual camera anchor")
	await wait_for(venue)
	ck(is_instance_valid(venue.host.surface) and venue.anchor.get_parent()==camera,"physical held mount in current world")
	var state_before:Dictionary=record.state.duplicate(true)
	var a:Dictionary=Registry.provider_for("rubik").legal_actions(record.state)[0]
	ck(venue.host.action_requested(a),"real host legal move")
	await wait_for(venue)
	var state_after:Dictionary=record.state.duplicate(true);ck(state_before!=state_after,"state changed")
	ck(venue.set_glancing(true) and not venue.pointer_press(Vector2(50,50)),"glance leaves actual game untouched")
	ck(record.state==state_after,"glance preserves state")
	ck(not venue.place_from_inventory(id,"tiny"),"physical fit rejects")
	clear=false;ck(not venue.place_from_inventory(id,"table"),"occupied physical surface rejects");clear=true
	ck(venue.place_from_inventory(id,"table"),"place same ID")
	await wait_for(venue)
	ck(record.location=="home:kitchen:test" and record.anchor=="table" and record.state==state_after,"same state and exact ID")
	ck(venue.anchor.get_parent()==table and venue.anchor.get_world_3d()==camera.get_world_3d(),"same physical table world")
	ck(not venue.place_from_inventory(other_id,"overlap"),"overlapping region cannot duplicate/trespass")
	ck(venue.park() and record.state==state_after,"park without destroying board")
	var inventory:=Inventory.new()
	var book_item:="b.int.rubik"
	inventory.take_book(book_item)
	ck(venue.open_book(book_item,inventory),"existing in-world physical book")
	await process_frame
	ck(venue.book_anchor.get_parent()==camera and venue.reading_node.get_viewport()==camera.get_viewport(),"book uses original real viewport")
	venue.close_book();await process_frame
	ck(not inventory.card_book_progress().is_empty() and record.state==state_after,"canonical book progress, same game")
	ck(venue.mount_held(other_id),"second item")
	await wait_for(venue)
	ck(venue.parked.has(id) and is_instance_valid(venue.parked[id].host.surface),"placed game remains rendered while held item opens")
	ck(venue.mount_placed("table"),"resume parked host")
	ck(venue.current_id==id and venue.host.record.state==state_after,"same placed host and record")
	venue.close()
	await process_frame
	var saved:=Store.restore(bytes_to_var(var_to_bytes(data)))
	ck(saved.instances[id].state==state_after,"durable save & restore")
	var resumed:=Venue.new();root.add_child(resumed)
	resumed.setup(saved,"home:kitchen:test",world,camera,permit)
	resumed.register_surface("table",table,Transform3D.IDENTITY,Vector2(1.4,.85))
	ck(resumed.mount_placed("table"),"resume same placed item")
	await wait_for(resumed)
	ck(resumed.host.record.id==id and resumed.host.record.state==state_after,"restored physical host")
	ck(resumed.take("table"),"retake durable item")
	await process_frame
	ck(saved.instances[id].location=="inventory" and saved.instances[id].state==state_after and Venue.inventory_rows(saved).size()==3,"same ID in inventory, no duplicate")
	resumed.queue_free();venue.queue_free();world.queue_free()
	await process_frame
	print("portable venue: ",checks-bad,"/",checks)
	quit(1 if bad else 0)
