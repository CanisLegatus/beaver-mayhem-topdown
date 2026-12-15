extends SceneTree
const World=preload("res://scripts/world/world_data.gd")
const Network=preload("res://scripts/transit/network.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL transit: ",label)
func _initialize()->void:
 for sample in [[42,1],[42,8],[77,8],[149,8]]:
  var world:=World.new()
  world.generate(sample[0],sample[1])
  var graph:=Network.new()
  var t:=Time.get_ticks_msec()
  graph.setup(world)
  print("network ",sample," ",Time.get_ticks_msec()-t," ms, ",graph.stops.size()," stops")
  var bus:=graph.stops.filter(func(a):return a.mode=="bus")
  var metro:=graph.stops.filter(func(a):return a.mode=="metro")
  check(bus.size()==world.bases.size(),"a bus stop in each province, %s: %s vs %s"%[sample,bus.size(),world.bases.size()])
  check(metro.size()>=4 and metro.size()<bus.size(),"smaller metro grid "+str(sample))
  if bus.is_empty() or metro.is_empty():continue
  for s:Dictionary in graph.stops:
   check(graph.near_stop(s.position,1.0,s.mode).get("id","")==s.id,"stop spatial lookup "+s.id)
   check(not world.flooded(Rect2(s.position-Vector2.ONE*10,Vector2.ONE*20)),"dry exit "+s.id)
  for service in [bus,metro]:
   check(graph.destinations(service[0].id).size()==service.size()-1,"whole network connected")
   var trip:=graph.itinerary(service[0].id,service[-1].id)
   check(not trip.is_empty(),"cross-network ticket")
   if not trip.is_empty():
    check(trip.seconds>=6.0 and trip.seconds<=65.0 and trip.distance>0.0,"compressed travel time")
    check(trip.points.size()>2 and trip.exit==service[-1].position and trip.stop_ids[0]==service[0].id,"usable ride trace and exit")
  check(graph.itinerary(bus[0].id,metro[-1].id).is_empty(),"mixed service rejected")
  var repeated:=Network.new();repeated.setup(world)
  check(repeated.stops==graph.stops and repeated.lines==graph.lines,"repeatable network")
 print("Transit network: ",checks," checks, ",failures," failures.")
 quit(1 if failures>0 else 0)
