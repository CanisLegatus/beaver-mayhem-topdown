extends SceneTree
# Real campaign, bounded decorative lane routes, no persistent fleet changes.
const Game=preload("res://scripts/game.gd")
const Traffic=preload("res://scripts/transit/street_traffic.gd")
var checks:=0
var failures:=0

func _initialize()->void:_run.call_deferred()

func _check(condition:bool,description:String)->void:
 checks+=1
 if not condition:failures+=1;printerr("FAIL street traffic: ",description)

func _run()->void:
 var game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume()
 game.sound.muted=true
 var traffic:=game.street_traffic as Traffic
 if traffic==null:
  _check(false,"new campaign mounts exactly one ambient traffic controller")
  quit(1);return
 traffic.set_process(false)
 traffic.cars.clear()
 _check(traffic.get_parent()==game.world,"actual campaign parent owns the local traffic lifetime")
 _check(traffic.graph==game.level.model.country.graph,"uses the existing generated road graph, never a private global graph")
 _check(game.level.model.country.cells.size()>10,"real generated campaign produced a spatial road index")
 var known:int=game.strategy.state.fleet.vehicles.size()
 var world_size:float=game.level.model.world_size()
 var target_cell:=Vector2i(-1,-1)
 var busy:=0
 for cell:Vector2i in traffic.country.cells:
  if cell.x<3 or cell.y<3 or cell.x*800>world_size-2400 or cell.y*800>world_size-2400:continue
  var count:int=traffic.country.cells[cell].size()
  if count>busy:busy=count;target_cell=cell
 if target_cell.x<0:
  _check(false,"test world has a road cluster");quit(1);return
 var p:=Vector2(target_cell)*800.+Vector2.ONE*395.
 game.player.position=p
 game.camera.reset_smoothing()
 var screen:=Rect2(p-Vector2(510,330),Vector2(1020,660)).grow(122.)
 var covered:=0
 for i in 55:
  var count:int=traffic.cars.size()
  traffic._perform_maintenance(p,screen)
  if traffic.cars.size()>count:
   var born:Vector2=traffic.cars.back().pos
   _check(not screen.grow(35.).has_point(born),"spawn cannot be seen in camera: %s"%born)
   _check(born.distance_to(p)<=Traffic.SCAN_RADIUS+40,"spawn is bounded to the local activity ring")
   covered+=1
 _check(covered>=4 and traffic.cars.size()<=Traffic.LIMIT,"dense real roads populate a local capped set")
 _check(traffic.attempts<=55*54,"sampling work is bounded per maintenance call")
 _check(traffic.last_scan_cell==Vector2i((p/800.).floor()),"no distant car simulation is indexed")
 if traffic.cars.is_empty():
  quit(1);return
 for car:Traffic.Car in traffic.cars:
  _check(car.width>=53.0 and car.length>=132.0,"no miniature cars beside a normal beaver")
  _check(traffic._edge_width(car.from_id,car.to_id)>=Traffic.MIN_WIDTH,"full size cars stay on wide roads")
 var pickup:=Traffic.traffic_dimensions(4)
 var on_bus_road:float=traffic._lane_offset(160.0)
 var clearance:=on_bus_road+38.0-(pickup.x+68.0)*.5
 _check(clearance>=10.0,"full size pickup clears a 68-unit opposing bus")
 _check(Traffic.MIN_WIDTH*.5-traffic._lane_offset(Traffic.MIN_WIDTH)-pickup.x*.5>=2.0,"full width pickups fit both minimum-width lanes without shrinking")
 var first:Traffic.Car=traffic.cars.front()
 var at:=first.pos

 for i in 72:
  traffic._advance(first,15.0)
  var edges:Array=traffic.country.nearby_segments(Vector2i((first.pos/800.).floor()))
  var within:=false
  for edge:Dictionary in edges:
   var nearest:=Geometry2D.get_closest_point_to_segment(first.pos,edge.a,edge.b)
   if nearest.distance_squared_to(first.pos)<pow(float(edge.width)*.50,2):
    within=true;break
  _check(within,"car remains on a real road in curve/edge sample %d"%i)
 _check(at.distance_to(first.pos)>85,"car physically advances through more than one hop")
 var warning:=first.pos+first.direction*47.0
 _check(traffic._object_limit(first,warning,20.0)<8.,"brakes for a person immediately ahead")
 _check(traffic._object_limit(first,first.pos+first.direction*68.+Vector2(-first.direction.y,first.direction.x)*59.,20.0)==first.cruise,"ignores a pedestrian already clear of the lane")
 var follower:=Traffic.Car.new()
 follower.pos=first.pos-first.direction*51.
 follower.direction=first.direction
 follower.token=first.token+900
 traffic.cars.append(follower)
 _check(traffic._speed_limit(follower,first.pos+Vector2.ONE*700)<follower.cruise*.33,"following car brakes for the actual leader")
 traffic.cars.pop_back()
 var old_retires:int=traffic.retires
 var lost:=p+Vector2(-1900,-1900)
 traffic._perform_maintenance(lost,Rect2(lost-Vector2.ONE*400,Vector2.ONE*800))
 _check(traffic.retires>old_retires,"offscreen distant traffic is discarded rather than simulated")
 _check(game.strategy.state.fleet.vehicles.size()==known,"no decorative car is recorded in the existing strategic fleet")
 _check(game.strategy.state.time>=0.0,"country simulation is still active")
 if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture"):
  await _capture(game,traffic,p)
 print("Street traffic actual campaign: %d checks, %d failures."%[checks,failures])
 game.queue_free();await process_frame
 quit(1 if failures>0 else 0)

func _capture(game,traffic,p:Vector2)->void:
 traffic.cars.clear()
 var screen:=Rect2(p-Vector2(510,330),Vector2(1020,660)).grow(122.)
 for i in 55:traffic._perform_maintenance(p,screen)
 if traffic.cars.is_empty():return
 var sample:Traffic.Car=traffic.cars.front()
 game.player.position=sample.pos+Vector2(85.,74.)
 game.camera.reset_smoothing()
 game.level.stream_at(game.player.position,true)
 for i in 4:await process_frame
 traffic.queue_redraw()
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if image!=null and not image.is_empty():image.save_png("/tmp/beaver_street_traffic.png")
