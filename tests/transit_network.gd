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
   check(graph.station_off_road(s.position),"station walls/shelter clear every nearby road: "+s.id)
  for service in [bus,metro]:
   check(graph.destinations(service[0].id).size()==service.size()-1,"whole network connected")
   var trip:=graph.itinerary(service[0].id,service[-1].id)
   check(not trip.is_empty(),"cross-network ticket")
   if not trip.is_empty():
    check(trip.distance>0.0,"positive trip distance")
    if trip.mode=="bus":
     check(trip.seconds>=6.0 and trip.seconds<=65.0,"compressed surface travel time")
    else:
     check(trip.leg_seconds.size()==trip.stop_ids.size()-1,"every metro leg is individually timed")
     for t_leg:float in trip.leg_seconds:
      check(t_leg>=34.0 and t_leg<=78.0,"metro runs for tens of seconds, not teleport")
    check(trip.points.size()>2 and trip.exit==service[-1].position and trip.stop_ids[0]==service[0].id,"usable ride trace and exit")
  var distinct_lines:Dictionary={}
  for stop:Dictionary in bus:
   var outgoing:=graph.bus_choices(stop.id)
   check(not outgoing.is_empty(),"every bus station has generated departures")
   for option:Dictionary in outgoing:
    distinct_lines[option.line_id]=true
    var ride:=graph.itinerary(stop.id,option.id,option.line_id)
    check(not ride.is_empty() and not ride.line.is_empty() and ride.stop_ids.front()==stop.id and ride.stop_ids.back()==option.id,"named departure follows its own road route")
   var heading:=graph.bus_parking_heading(stop)
   check(absf(heading.length()-1.0)<.001 and Vector2(-heading.y,heading.x).dot(Vector2(stop.position)-Vector2(stop.road_position))>=-.01,"oriented bus platforms face correct curb")
  check(distinct_lines.size()>=4,"not one bus line for the whole map")
  var first_line:Dictionary=graph.lines.filter(func(line):return line.mode=="bus")[0]
  var different:Dictionary=bus.filter(func(s):return s.id not in first_line.stop_ids)[0]
  check(graph.itinerary(first_line.stop_ids[0],different.id,first_line.id).is_empty(),"single service cannot jump onto another line")
  if world.province_count>=7:
   check(metro.size()<=9,"sparse metro distinct from the bus grid")
   for line:Dictionary in graph.lines:
    if line.mode!="metro":continue
    for i in range(1,line.stop_ids.size()):
     var a:=graph.stop(line.stop_ids[i-1])
     var b:=graph.stop(line.stop_ids[i])
     check(Vector2(a.position).distance_to(Vector2(b.position))>1800,"substantial geographical metro spacing")
  check(graph.itinerary(bus[0].id,metro[-1].id).is_empty(),"mixed service rejected")
  var repeated:=Network.new();repeated.setup(world)
  check(repeated.stops==graph.stops and repeated.lines==graph.lines,"repeatable network")
 print("Transit network: ",checks," checks, ",failures," failures.")
 quit(1 if failures>0 else 0)
