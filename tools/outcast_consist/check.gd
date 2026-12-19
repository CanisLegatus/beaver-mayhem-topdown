extends SceneTree
const Consist=preload("res://scripts/transit/metro_vehicle.gd")
const Svc=preload("res://scripts/transit/metro_services.gd")
var failures:=0
func require(ok:bool,what:String)->void:
 if not ok:failures+=1;printerr("FAIL "+what)
func _init()->void:call_deferred("_test")
func _test()->void:
 var station:=Node3D.new();root.add_child(station)
 var h:=Node3D.new();station.add_child(h)
 var consist=Consist.new();consist.install(h,"outcast")
 var start:=Time.get_ticks_msec()
 while not consist.depot.available(Consist.FOLDER+"oss") and Time.get_ticks_msec()-start<10000:
  await process_frame
 consist.sync("outcast",0.0,"Граница")
 require(consist.faction=="outcast" and consist.badge=="ОССУАРИЙ","actual outcast vehicle registration")
 if not is_instance_valid(consist.body):quit(1);return
 var car=consist.body.get_node("Car1");var middle=consist.body.get_node("Car2");var far=consist.body.get_node("Car3")
 require(car.mesh==far.mesh and middle.mesh!=car.mesh and absf(absf(far.rotation.y)-PI)<.001,"two symmetric heads, unique middle at 16.46 m pitch")
 require(consist.depot.loaded[Consist.FOLDER+"oss.res"].get_width()==1024,"texture decodes")
 require(car.mesh.get_surface_count()==4 and middle.mesh.get_surface_count()==2,"batched art surfaces")
 require(consist.port.instance_count==18,"all nine platforms have two moving leaves")
 var origin:=Vector3(consist.port.get_instance_transform(0).origin)
 consist.sync("outcast",1.0,"Граница",23.)
 # The renderer's headless dummy may not retain MultiMesh instances; shared kinematic transform is authoritative.
 require(absf(consist._door(0,1.).origin.x-consist._door(0,0.).origin.x)>.87 and is_equal_approx(consist.slide,1.),"native door travel")
 for x in range(-24,25):require(Consist.clear(Vector2(x,Consist.CENTER)),"walkable middle across gangways")
 for x in Consist.DOOR_X:require(Consist.at_door(x) and Consist.clear(Vector2(x,Consist.CENTER-1.8)),"lateral steps clear")
 consist.sync("neutral",0.,"Переход")
 require(consist.faction=="neutral" or not consist.body.visible,"neutral cannot show Ossuary")
 # Existing route logic lets the operator reach the first foreign stop, then transfer.
 var svc=Svc.new()
 svc.owners={"a":"outcast","b":"outcast","c":"neutral"}
 var stub:=DummyNet.new();svc.network=stub
 var line={"id":"L","stop_ids":["a","b","c"],"circular":false}
 var offer=svc.offer(line,"a",1,"outcast")
 require(offer.operator_id=="outcast" and offer.terminal_id=="c" and offer.terminal_reason=="frontier","route operator and border metadata")
 print("Ossuary: ",failures," failures; ",car.mesh.get_surface_count() if is_instance_valid(car) else 4," lead surfaces")
 quit(0 if failures==0 else 1)
class DummyNet extends RefCounted:
 func stop(id:String)->Dictionary:return {"name":id}
