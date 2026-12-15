extends SceneTree
const World=preload("res://scripts/world/world_data.gd")
const Network=preload("res://scripts/transit/network.gd")
const Roads=preload("res://scripts/world/road_network.gd")
const Bus=preload("res://scripts/transit/bus_surface.gd")
var checked:=0
var bad:=0
func check(ok:bool,what:String)->void:
 checked+=1
 if not ok:
  bad+=1
  if bad<30:printerr("FAIL transit stress: ",what)
func _initialize()->void:
 for sample in [[42,1],[42,3],[42,6],[1,8],[18,8],[42,8],[77,8],[149,8],[513,8],[2727,8]]:
  var world:=World.new()
  world.generate(sample[0],sample[1])
  var road:=Roads.new()
  road.setup(world)
  var graph:=road.bus_graph()
  var net:=Network.new()
  net.setup(world,graph)
  var ids:Dictionary={}
  var positions:Dictionary={}
  var point_ids:Dictionary={}
  for id:int in graph.get_point_ids():point_ids[graph.get_point_position(id)]=id
  for s:Dictionary in net.stops:
   check(not ids.has(s.id) and not positions.has(s.position),"unique stop "+str(sample)+" "+s.id)
   positions[s.position]=true;ids[s.id]=true
   check(net.station_off_road(s.position,Network.METRO_PAVILION_RADIUS if s.mode=="metro" else Network.STATION_RADIUS),"off asphalt "+str(sample)+" "+s.id)
   check(graph.has_point(s.road_id),"station is attached to bus-capable graph")
  var served_provinces:Dictionary={}
  for point:int in net._road_component():
   var location:=graph.get_point_position(point)
   served_provinces[world.province(Vector2i(location/800.0))]=true
  for zone:String in world.bases:
   var has_road:bool=served_provinces.has(zone)
   var has_stop:=not net.stop("bus:"+zone).is_empty()
   check(has_stop==has_road,"every connected road province has a bus stop; roadless provinces invent none")
  check(net.stops.filter(func(stop):return stop.mode=="metro").size()==9,"all planned metro entrances were found")
  var routes:=0
  for line:Dictionary in net.lines:
   if line.mode=="bus":
    for reverse_direction:bool in [false,true]:
     var full:Dictionary=net.itinerary(line.stop_ids[-1] if reverse_direction else line.stop_ids[0],line.stop_ids[0] if reverse_direction else line.stop_ids[-1],line.id)
     if full.is_empty():
      check(false,"direct named bus route cannot be booked "+line.id)
      continue
     check(full.stop_point_indexes.size()==full.stop_ids.size(),"chronological trace carries every station anchor")
     var previous:=-1
     for index_at:int in full.stop_point_indexes:
      check(index_at>previous and index_at<full.points.size(),"station anchor order increases even on revisited roads")
      previous=index_at
     full["stops"]=[]
     for stop_id:String in full.stop_ids:full.stops.append(net.stop(stop_id))
     var expected_indexes:Array[int]=[0]
     for k in range(1,full.stop_ids.size()):
      var source_leg:=net.itinerary(full.stop_ids[k-1],full.stop_ids[k],line.id)
      expected_indexes.append(expected_indexes[-1]+source_leg.points.size()-1)
     check(full.stop_point_indexes==expected_indexes,"each stop marker denotes its exact chronological occurrence")
     var journey:=Bus.new()
     journey.setup(null,full)
     check(journey.phases.size()==full.stop_ids.size()-1,"physical bus scheduler does not skip stations "+str(sample)+" "+line.id+" reverse:"+str(reverse_direction))
     for i in range(journey.phases.size()):
      if i+1>=full.stops.size():break
      var path_end:Vector2=journey.route.sample_baked(journey.phases[i].to)
      check(path_end.distance_to(full.stops[i+1].road_position)<8.0,"actual curved ride reaches the corresponding stop, in sequence")
     journey.free()
   for i in range(1,line.stop_ids.size()):
    var a:Dictionary=net.stop(line.stop_ids[i-1])
    var b:Dictionary=net.stop(line.stop_ids[i])
    if line.mode=="metro":
     var train:=net.itinerary(a.id,b.id)
     check(train.leg_seconds.size()==1 and train.seconds>=34. and train.exit==b.position,"valid separate metro leg")
     continue
    var ride:=net.itinerary(a.id,b.id,line.id)
    var back:=net.itinerary(b.id,a.id,line.id)
    if ride.is_empty() or back.is_empty():
     check(false,"unbookable link "+line.id);continue
    routes+=1
    var reverse:PackedVector2Array=back.points.duplicate()
    reverse.reverse()
    check(reverse==ride.points and ride.points[0]==a.road_position and ride.points[-1]==b.road_position,"same road trace both ways and actual stops")
    var points:PackedVector2Array=ride.points
    for j in range(1,points.size()):
     var from:int=point_ids.get(points[j-1],-1)
     var to:int=point_ids.get(points[j],-1)
     check(from!=to and from>=0 and to>=0 and graph.are_points_connected(from,to) and graph.are_points_connected(to,from),"actual graph adjacency both ways")
     if world.generation>=3:
      var width:float=world.country.segments.get(Vector2i(mini(from,to),maxi(from,to)),{}).get("width",0.0)
      check(width*.5>=38.+34.,"two full-bus lanes fit road "+str(width))
  print(sample," stops ",net.stops.size()," bus edges ",routes," current failures ",bad)
 print("Transit stress: ",checked," checks, ",bad," failures.")
 quit(1 if bad>0 else 0)
