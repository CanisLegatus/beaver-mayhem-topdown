extends SceneTree
const FieldTap=preload("res://tests/field_hud_tap.gd")

const World=preload("res://scripts/world/world_data.gd")
const Network=preload("res://scripts/transit/network.gd")
var checks:=0
var failures:=0
var game

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,description:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL metro pavilion: ",description)

func _run()->void:
 var samples:Array=[] if "--capture" in OS.get_cmdline_user_args() else [[42,1],[77,1],[42,6],[42,7],[42,8],[77,8],[149,8],[208,8],[509,8]]
 for sample in samples:
  var world:=World.new()
  world.generate(sample[0],sample[1])
  var graph:=Network.new()
  graph.setup(world)
  var bus:=graph.stops.filter(func(a):return a.mode=="bus")
  var metro:=graph.stops.filter(func(a):return a.mode=="metro")
  _check(bus.size()==world.bases.size(),"bus province coverage %s · %d/%d"%[sample,bus.size(),world.bases.size()])
  _check(metro.size()==9,"preserve all nine metro stations %s · %d"%[sample,metro.size()])
  for stop:Dictionary in metro:_site(graph,world,stop)
  if world.province_count>=7:
   for line:Dictionary in graph.lines:
    if line.mode!="metro":continue
    for i in range(1,line.stop_ids.size()):
     var a:=graph.stop(line.stop_ids[i-1])
     var b:=graph.stop(line.stop_ids[i])
     _check(Vector2(a.position).distance_to(b.position)>Network.METRO_WALKING_SEPARATION,"large entrance does not shorten adjacent walking distance "+str(sample))
  if not metro.is_empty():
   _check(graph.destinations(metro[0].id).size()==metro.size()-1,"all enlarged stations remain connected "+str(sample))
  print("pavilions ",sample,": bus ",bus.size(),", metro ",metro.size())
 if "--entry" in OS.get_cmdline_user_args() or "--capture" in OS.get_cmdline_user_args():await _entry()
 print("Metro pavilion safety: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)

func _site(graph:RefCounted,world:RefCounted,stop:Dictionary)->void:
 var at:Vector2=stop.position
 var reserve:=Network.METRO_PAVILION_RADIUS
 var cell:=Vector2i((at/800.0).floor())
 var pavement:Array=graph._legacy_road_cells.get(cell,[]) if world.generation<3 else world.country.nearby_segments(cell)
 # Check the swept envelope against independent pavement-segment distances,
 # not the weaker bus-default radius of station_off_road().
 for edge:Dictionary in pavement:
  var nearest:=Geometry2D.get_closest_point_to_segment(at,edge.a,edge.b)
  var clearance:float=nearest.distance_to(at)-float(edge.width)*.5
  _check(clearance>=reserve+Network.ROAD_EDGE_GAP-.002,"full pavilion remains in its verge, with %.1fu to pavement · %s"%[clearance,stop.id])
 _check(graph.station_off_road(at,reserve),"enlarged painter stays out of the road right of way")
 _check(not world.flooded(Rect2(at-Vector2.ONE*Network.METRO_SITE_HALF,Vector2.ONE*Network.METRO_SITE_HALF*2.0)),"whole platform grounded")
 _check(graph.near_stop(at,reserve+Network.STATION_RADIUS+7.999,"bus").is_empty(),"full metro and bus pavilion reserves cannot overlap")
 _check(graph.near_stop(at,1.0,"metro").get("id","")==stop.id,"the bigger rendered entrance retains its own interaction point")

func _entry()->void:
 var source:=load("res://scripts/game.gd") as GDScript
 if source==null or not source.can_instantiate():
  _check(false,"load the real game after assets imported");return
 root.size=Vector2i(960,540)
 game=source.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true
 var selected:Dictionary={}
 for row:Dictionary in game.transit_network.stops:
  if row.mode!="metro":continue
  if selected.is_empty() or row.zone=="zone-3-3":selected=row
  if row.zone=="zone-3-3":break
 _check(not selected.is_empty(),"world has visible metro entrance")
 if selected.is_empty():return
 var p:Vector2=selected.position
 var curb:=p.direction_to(Vector2(selected.road_position))
 game.strategy.state.security.record(str(selected.zone)).permit_until=game.strategy.state.time+180.0
 game.player.position=p
 game.level.stream_at(p,true)
 for alternative:Vector2 in [p+curb*62.0,p+curb*70.0,p+curb*50.0,p+curb.orthogonal()*69.0,p]:
  if game.level.blocked(alternative,18.0):continue
  if not game.line_clear(alternative,p):continue
  game.player.position=alternative;break
 game.player.aim=game.player.position.direction_to(p)
 game.external_action_age=0.0
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 await physics_frame;await physics_frame
 await process_frame;await process_frame
 var action:Button=game.view.hud.transit_button
 _check(action.visible and "МЕТРО" in action.text,"approaching the real outside pavilion shows the normal metro action")
 if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("/tmp/beaver_metro_pavilion_final.png")
 if action.visible:
  await FieldTap.tap(action)
  await process_frame;await process_frame
  _check(game.mode=="station" and game.transit_stop.id==selected.id and game.separated.get_script().resource_path.ends_with("metro_station.gd"),"normal pavilion control still opens the correct 3D concourse")
 game.queue_free();await process_frame
