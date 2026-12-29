extends SceneTree
## Runs in the full repository against the original production kitchen Stage,
## including its real generated/modeled geometry, table, Camera3D and props.
## The shell only supplies the small existing room adapter API. It does NOT
## create a substitute table, camera, or any of the original kitchen assets.
const Venue=preload("res://scripts/intellectual/shared/portable_venue.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
class KitchenShell extends Control:
	var stage:Node3D
	var scene:TextureRect
	var inactive:=false
var checks:=0
var bad:=0
func ck(ok:bool,what:String):
	checks+=1
	if not ok:bad+=1;printerr(what)
func _initialize():call_deferred("_start")
func _start():
	var source:=load("res://scripts/kitchen/stage.gd") as Script
	if source==null or not source.can_instantiate():
		printerr("Full repository's production kitchen Stage is required");quit(2);return
	var room:=KitchenShell.new();root.add_child(room)
	var viewport:=SubViewport.new();viewport.size=Vector2i(1280,720);viewport.own_world_3d=true;room.add_child(viewport)
	room.scene=TextureRect.new();room.add_child(room.scene);room.scene.size=Vector2(1280,720);room.scene.texture=viewport.get_texture()
	room.stage=source.new();viewport.add_child(room.stage)
	await process_frame
	var table:Node3D=room.stage.anchors.get("table")
	if not is_instance_valid(table) or not is_instance_valid(room.stage.camera):
		printerr("Production kitchen did not initialize");quit(3);return
	ck(str(table.get_meta("role",""))=="table","actual game table")
	ck(is_equal_approx(table.position.y,.79),"actual production anchor")
	var data:=Store.fresh();var record:=Store.create(data,"guard","cabinet:rubik","rubik",23)
	Store.move(data,record.id,"inventory","")
	var venue=Venue.new();room.add_child(venue)
	ck(venue.bind_kitchen(room,data,"home:kitchen:owned"),"bind real stage/camera")
	ck(venue.surfaces.dining_table.support==table and venue.camera==room.stage.camera,"same actual anchor and camera")
	# Stay physically out of reach, then walk to the table. The item must
	# not move out of inventory until authorized and the space is clear.
	room.stage.player.position=Vector3(-2,.82,-1)
	ck(not venue.place_from_inventory(record.id,"dining_table_left"),"far-away placement refused")
	room.stage.player.position=Vector3(1.75,.82,1.3)
	var before:Variant=record.state
	ck(not venue.place_from_inventory(record.id,"dining_table"),"fixed recipe folio blocks full-table placement")
	# Test fixture moves only loose original props out of the work area, just
	# as the actual kitchen permits. Static folio is untouched and not hidden.
	for prop:Node3D in room.stage.props.values():prop.position=Vector3(-2.2,1.05,-2.5)
	ck(venue.place_from_inventory(record.id,"dining_table_left"),"clear left side fits")
	for i in 300:
		await process_frame
		if is_instance_valid(venue.host) and not venue.host.busy() and not venue.host.observation.is_empty():break
		await create_timer(.004).timeout
	ck(is_instance_valid(venue.host.surface) and venue.anchor.get_parent()==table,"real puzzle attached to original table")
	ck(absf(venue.anchor.global_position.y-.843)<.002,"physical top contact")
	ck(room.stage.anchors.recipe.visible and room.stage.camera.current,"recipe and original camera survive")
	ck(record.location=="home:kitchen:owned" and record.anchor=="dining_table_left" and record.state!=before,"same canonical instance")
	ck(venue.take("dining_table_left") and record.location=="inventory","same puzzle retaken")
	room.queue_free();await process_frame
	print("production kitchen portable venue: ",checks-bad,"/",checks)
	quit(1 if bad else 0)
