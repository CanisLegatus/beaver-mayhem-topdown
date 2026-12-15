extends SceneTree
const Ride=preload("res://scripts/transit/ride.gd")
const Station=preload("res://scripts/transit/station_view.gd")
var checks:=0
var failures:=0
var arrival_count:=0
var selected:Array[int]=[]
func _initialize()->void:_run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("Transit view: ",msg)
func _run()->void:
 root.size=Vector2i(960,540)
 var station=Station.new();station.setup("Бобровая",[{"name":"Заводская","seconds":45}])
 root.add_child(station);station.destination_selected.connect(func(i:int):selected.append(i))
 await process_frame
 check(station.right_card.visible and station.station_name=="Бобровая","separate station destination board is mounted")
 station._choose(0);station._choose(0)
 check(selected==[0],"boarding accepts one selection only")
 station.queue_free();await process_frame
 var ride=Ride.new();ride.setup(null,{"kind":"metro","from":{"name":"Бобровая"},"to":{"name":"Заводская"},"seconds":.46,"stops":[{"name":"Бобровая"},{"name":"Фабричная"},{"name":"Заводская"}]})
 root.add_child(ride);ride.arrived.connect(func():arrival_count+=1)
 await process_frame
 check(ride.viewport.own_world_3d and ride.camera.current and ride.track.size()==9,"actual isolated 3D subway interior and pooled tunnel scenery")
 check(ride.transit_name.text.contains("Бобровая") and not ride.transit_name.text.contains("name"),"HUD uses human stop names")
 check(ride.rail_stream.playing,"trip has a native filtered travel loop")
 check(ride.display_stops==["Фабричная","Заводская"],"next-stop indicator never treats boarding location as an upcoming station")
 var first_z:float=ride.track[0].position.z
 var finger:=InputEventScreenTouch.new();finger.index=2;finger.pressed=true;ride._gui_input(finger)
 var drag:=InputEventScreenDrag.new();drag.index=2;drag.relative=Vector2(45,-25);ride._gui_input(drag)
 check(ride.yaw<0.0 and ride.pitch>0.0,"drag pans look independent of train movement")
 await create_timer(.11).timeout
 check(ride.track[0].position.z!=first_z and ride.progress.value>0.0,"scenery moves as trip advances")
 ride.set_focused(false);var old:float=ride.elapsed
 await create_timer(.15).timeout
 check(is_equal_approx(ride.elapsed,old) and not ride.rail_stream.playing,"background trip stops, no hidden audio")
 ride.set_focused(true)
 await create_timer(.60).timeout
 check(arrival_count==1 and ride.finished and not ride.rail_stream.playing and is_equal_approx(ride.progress.value,1.0),"arrival emitted once at destination and loop stops")
 ride.queue_free();await process_frame
 var bus=Ride.new();bus.setup(null,{"kind":"bus","from":"Пилорама","to":"Дамба","seconds":4.})
 root.add_child(bus);await process_frame
 check(bus.track.size()==12 and bus.stations.is_empty() and bus.mode=="bus","bus is distinct 3D cabin and road scenery")
 var motion:=InputEventMouseMotion.new();motion.relative=Vector2(-30,60);motion.button_mask=MOUSE_BUTTON_MASK_LEFT
 bus._gui_input(motion)
 check(bus.yaw>0.0 and bus.pitch<0.0,"desktop mouse drag looks around independently")
 bus.queue_free();await process_frame
 print("Transit presentation: %d checks, %d failures."%[checks,failures]);quit(1 if failures>0 else 0)
