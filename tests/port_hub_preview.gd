extends SceneTree
const Scene=preload("res://scenes/port_hub_preview.tscn")
const Econ=preload("res://scripts/jobs/port_hub/economy.gd")
const Link=preload("res://scripts/jobs/port_hub/city_link.gd")
var h
var checks:=0
var bad:=0
class City:
 extends RefCounted
 var territories:Dictionary={"zone-3-3":{"stock":19.0,"supplied":true}}
func _initialize()->void:_test.call_deferred()
func verify(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL PORT: ",msg)
func wait(s:float)->void:
 await create_timer(s,false,true).timeout
func aim_at(world_pos:Vector3)->void:
 var d:Vector3=(world_pos-(h.body.position+Vector3.UP*1.60)).normalized()
 h.yaw=atan2(-d.x,-d.z);h.pitch=asin(d.y)
func gesture(d:Vector2,s:float)->void:
 var a:=InputEventScreenTouch.new()
 a.index=5;a.position=Vector2(74,441);a.pressed=true
 h.surface.gui_input.emit(a)
 var dr:=InputEventScreenDrag.new()
 dr.index=5;dr.position=a.position+d
 h.surface.gui_input.emit(dr)
 await wait(s)
 a.pressed=false;h.surface.gui_input.emit(a)
 await wait(.08)
func _test()->void:
 var preview:=Scene.instantiate();root.add_child(preview);await process_frame
 h=preview.get_child(0)
 await wait(.25)
 verify(h.floor_no==1 and h.body.is_on_floor(),"fresh physical lobby spawn")
 verify(h.door_rows.size()==6 and h.collision_total>=40,"six rooms and bounded floor geometry")
 # Cross actual floor/pier seam via the gameplay touch movement route.
 await gesture(Vector2(0,-65),.9)
 verify(h.body.position.z< -11.75 and h.body.is_on_floor(),"touch movement crosses runway/pier seam")
 await gesture(Vector2(0,65),.9)
 verify(h.body.position.z> -9.83 and h.body.is_on_floor(),"return to terminal without a scene cut")
 h.body.position=Vector3(-1.07,h.HEIGHT+.02,-6.0)
 aim_at(Vector3(-2.46,h.HEIGHT+1.6,-6.0))
 await wait(.14)
 verify(h.contextual.get("key")=="door" and h.contextual.row.purpose=="market","known physical market door targeting")
 h.action.pressed.emit();await wait(.58)
 verify(h.door_rows[0].open and absf(h.door_rows[0].door.rotation.y-PI*.5)>1.4,"both visible leaves swing by contact")
 await gesture(Vector2(0,-62),.79)
 verify(h.body.position.x< -2.80 and h.body.is_on_floor(),"walk through open leaves into market")
 await wait(.14)
 verify(h.contextual.get("key")=="trade" and h.contextual.get("purpose")=="market","market counter interaction only within room")
 h.action.pressed.emit()
 verify(is_instance_valid(h.pane),"market controls mount through contextual action")
 h._close_pane()
 # Accelerate to elevator vestibule without teleporting between floors.
 h.body.position=Vector3(0,h.HEIGHT+.015,9.2);h.yaw=PI;h.pitch=0.
 await wait(.1)
 await gesture(Vector2(0,-65),.97)
 verify(h.body.position.z>11.4 and h.body.is_on_floor(),"board physical cab from floor with touch")
 var prior_y:float=h.body.position.y
 for target in [8,7,6,5,4,3,2,0,1]:
  var ok:bool=await h.travel(target)
  verify(ok and h.floor_no==target and absf(h.body.position.y-target*h.HEIGHT)<.12 and h.cab_open and h.door_rows.size()==6,"real cab travel and geometry on level "+str(target))
  if target==8:verify(h.body.position.y-prior_y>26.7,"cab moved body over seven floor heights")
  if target==0:
   var mesh_vertices:=0
   for m:MeshInstance3D in h.stage.find_children("*","MeshInstance3D",true,false):
    for surface_id in m.mesh.get_surface_count():mesh_vertices+=m.mesh.surface_get_arrays(surface_id)[Mesh.ARRAY_VERTEX].size()
   verify(mesh_vertices>12000 and h.actor_rows.size()==8,"dense batched basement and actual animated cast loaded")
 verify(h.door_rows[0].open,"door state retained when streamed floor rebuilt")
 h.yaw=0.
 await gesture(Vector2(0,-65),1.)
 verify(h.body.position.z<9.5 and h.body.is_on_floor(),"alight back onto first floor")
 var wet:=Econ.new()
 var city:=City.new();var bridge:=Link.new()
 verify(bridge.bind(city,"zone-3-3"),"bind explicit valid metropolis zone")
 wet.city_reader=bridge.stock;wet.city_settler=bridge.settle;wet.route_id="zone-3-3"
 wet.tick(0.)
 var original:=wet.quote("fish")
 var v:Dictionary=wet.depart()
 verify(v.port_id==Econ.PORT_ID and v.fuel_capacity==160. and wet.depart().is_empty(),"one active voyage with vessel configuration")
 verify(wet.return_voyage({"voyage_id":v.voyage_id,"fuel":38.0,"hull":72.0,"catch_kg":49.0,"catch_by_species":{"cod":36.0,"crab":13.0}}),"returned physical boat received into hold")
 verify(not wet.return_voyage({"fuel":38.,"hull":72.,"catch_kg":49.}),"no duplicate voyage cash/catch")
 verify(wet.sell("fish",24.)>0 and wet.quote("fish")<=original and wet.hold.fish==12.,"physical inventory sale reduces market scarcity")
 verify(wet.order_contract("crab") and wet.complete_contract() and wet.hold.crab==7.,"real contract reserves an earned payout and consumes catch")
 verify(wet.ship_cargo("fish",24.),"real depletion of exchange fish inventory on cargo dispatch")
 wet.tick(34.)
 verify(city.territories["zone-3-3"].stock==19.0,"no city deposit before arrival")
 wet.tick(2.)
 verify(city.territories["zone-3-3"].stock>21.8,"completed cargo actually adds authoritative district stock")
 verify(wet.refuel(20.) and wet.fuel==58. and wet.repair() and wet.hull==100. and wet.tank_upgrade() and wet.capacity()==195.,"fuel, repair, hull/price and capacity mutate the same ship")
 verify(wet.buy_equipment("pots") and wet.gear.pots==1,"equipment purchase")
 verify(wet.sell("fish",INF)==0 and not wet.ship_cargo("fish",INF),"invalid amounts cannot mint funds or stock")
 verify(ResourceLoader.exists("res://assets/jobs/port_hub/harbor.ogg") and ResourceLoader.exists("res://assets/jobs/port_hub/elevator-door.ogg"),"recording assets import")
 h.stop_audio();await wait(.18)
 preview.queue_free();await process_frame;await process_frame
 print("PORT_HUB_PREVIEW ",checks-bad,"/",checks)
 quit(int(bad>0))
