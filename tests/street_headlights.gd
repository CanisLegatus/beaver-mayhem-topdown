extends SceneTree
# Deterministic native A/B: one real generated district, same camera/turn/scene/seed,
# with the existing traffic/car presenters. Only the headlight batch changes.
const Game=preload("res://scripts/game.gd")
const Traffic=preload("res://scripts/transit/street_traffic.gd")
const Car=preload("res://scripts/transit/street_ride.gd")
const Lamp=preload("res://scripts/transit/street_lamps.gd")
const Civ=preload("res://scripts/strategy/civilian_life.gd")
const SEED=42
class BootGame extends Game:
 func _boot_campaign_routes()->void:
  if fixed_world_requested():super._boot_campaign_routes()
  else:start_level(SEED,6,true)

const COUNT=8
const WARM=42
const FRAMES=156
var g
var beam
var traffic
var truck
var checks:=0
var failures:=0
var hub:=Vector2.ZERO
var incoming:=Vector2.RIGHT
var outgoing:=Vector2.DOWN
var output:=""
var capture_video:=false
var new_world:=false
var render_time:=false
func _initialize()->void:_run.call_deferred()

func _check(v:bool,what:String)->void:
 checks+=1
 if not v:failures+=1;printerr("FAIL headlights: ",what)

func _route(around:Vector2)->bool:
 var score:=INF
 var edges:Array=traffic.country.segments.values() if new_world else traffic.country.nearby_segments(Vector2i((around/800.).floor()))
 for road:Dictionary in edges:
  if float(road.width)<Traffic.MIN_WIDTH:continue
  for ends in [[road.a,road.b],[road.b,road.a]]:
   var from:Vector2=ends[0]
   var center:Vector2=ends[1]
   var a:int=traffic._road_id(from)
   var b:int=traffic._road_id(center)
   if a<0 or b<0 or center.distance_to(from)<58.:continue
   var u:Vector2=(center-from).normalized()
   for leg:int in traffic.graph.get_point_connections(b):
    if leg==a or traffic._edge_width(b,leg)<Traffic.MIN_WIDTH:continue
    var next:Vector2=traffic.graph.get_point_position(leg)
    if next.distance_to(center)<58.:continue
    var v:Vector2=(next-center).normalized()
    if absf(u.dot(v))>.25:continue
    var priority:=center.distance_squared_to(around)
    if priority>=score:continue
    score=priority;hub=center;incoming=u;outgoing=v
 return score<INF

func _right(d:Vector2)->Vector2:return Vector2(-d.y,d.x)

func _set_hour(hour:float)->void:
 g.strategy.state.time=fposmod(hour*Civ.DAY/24.-Civ.OPEN,Civ.DAY)
 g.atmosphere.refresh=0.
 g.atmosphere._atmosphere_step(0.)
 g.atmosphere.intensity=0.
 g.atmosphere.queue_redraw()

func _scene(frame:int)->void:
 var phase:=float(posmod(frame,FRAMES))/float(FRAMES-1)
 var left:=hub-incoming*80.+_right(incoming)*34.
 var right:=hub+outgoing*80.+_right(outgoing)*34.
 var pivot:=hub+(_right(incoming)+_right(outgoing))*17.
 var track:Vector2
 var direction:Vector2
 if phase<.25:
  track=left-incoming*(116.*(1.-phase*4.));direction=incoming
 elif phase<.75:
  var s:=(phase-.25)*2.
  track=left.lerp(pivot,s).lerp(pivot.lerp(right,s),s)
  direction=(left.lerp(pivot,s).direction_to(pivot.lerp(right,s)))
 else:
  track=right+outgoing*(116.*(phase-.75)*4.);direction=outgoing
 _position(traffic.cars[0],track,direction,178.)
 # A queue stands at the junction, plus cross traffic and two actual far-away
 # local cars. These deliberately exercise the renderer's culling every lap.
 _position(traffic.cars[1],hub-incoming*233.-_right(incoming)*33.+incoming*phase*55.,-incoming,88.)
 _position(traffic.cars[2],hub+outgoing*215.-_right(outgoing)*34.-outgoing*phase*60.,-outgoing,112.)
 _position(traffic.cars[3],hub-incoming*370.+_right(incoming)*32.,incoming,0.)
 _position(traffic.cars[4],hub+outgoing*370.+_right(outgoing)*32.,outgoing,0.)
 _position(traffic.cars[5],hub-incoming*535.-_right(incoming)*34.,-incoming,154.)
 _position(traffic.cars[6],hub+outgoing*1580.,outgoing,130.)
 _position(traffic.cars[7],hub-incoming*1630.,incoming,117.)
 truck.position=hub+outgoing*158.+_right(outgoing)*41.
 truck.rotation=outgoing.angle()
 g.camera.offset=incoming*(24.*sin(phase*TAU))+outgoing*(8.*cos(phase*TAU))
 g.camera.force_update_scroll()
 traffic.queue_redraw()

func _position(car:Traffic.Car,point:Vector2,heading:Vector2,speed:float)->void:
 car.pos=point;car.angle=heading.angle();car.direction=heading;car.speed=speed

func _capture(name:String)->void:
 if output.is_empty():return
 for i in 4:await RenderingServer.frame_post_draw
 var image:Image=g.display.viewport.get_texture().get_image()
 if image==null or image.is_empty() or image.save_jpg(output.path_join(name+".jpg"),.88)!=OK:
  _check(false,"native screenshot was not written: "+name)

func _bench(label:String,enabled:bool)->void:
 var samples:=PackedFloat64Array()
 var measured_cpu:=PackedFloat32Array()
 var measured_gpu:=PackedFloat32Array()
 var rid:RID=g.display.viewport.get_viewport_rid()
 var draw_max:=0;var draw_min:=999999
 var vehicles_max:=0;var beams_max:=0;var seen_max:=0;var culled_max:=0;var dropped_max:=0
 var previous:=0
 for n in range(-WARM,FRAMES):
  _scene(n)
  if enabled:beam._process(0.)
  else:beam.multimesh.visible_instance_count=0
  await RenderingServer.frame_post_draw
  var now:=Time.get_ticks_usec()
  if n>=0:
   samples.append((now-previous)/1000.)
   if render_time:
    measured_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
    measured_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
   var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
   draw_max=maxi(draws,draw_max);draw_min=mini(draws,draw_min)
   var center:Vector2=g.camera.get_screen_center_position()
   var half:Vector2=g.view_world_half()
   var visible:=Rect2(center-half,2.*half)
   var vehicles:=int(visible.has_point(truck.position))
   for car:Traffic.Car in traffic.cars:vehicles+=int(visible.has_point(car.pos))
   vehicles_max=maxi(vehicles,vehicles_max)
   beams_max=maxi(beam.multimesh.visible_instance_count,beams_max)
   if enabled:
    seen_max=maxi(seen_max,beam.considered);culled_max=maxi(culled_max,beam.culled);dropped_max=maxi(dropped_max,beam.dropped)
  previous=now
 samples.sort()
 print("HEADLIGHT_AB ",label," on=",enabled," p95_ms=",snappedf(samples[ceili(.95*FRAMES)-1],.01),
  " p99_ms=",snappedf(samples[ceili(.99*FRAMES)-1],.01)," worst_ms=",snappedf(samples[-1],.01),
  " draw_calls=",draw_min,"..",draw_max," vehicles_max=",vehicles_max," beams_max=",beams_max,
  " candidates=",seen_max," culled_max=",culled_max," dropped_max=",dropped_max," cap=",beam.beam_cap())
 if render_time:
  measured_cpu.sort();measured_gpu.sort()
  print("HEADLIGHT_RENDER ",label," on=",enabled,
   " cpu_p95_ms=",snappedf(measured_cpu[ceili(.95*FRAMES)-1],.01),
   " cpu_p99_ms=",snappedf(measured_cpu[ceili(.99*FRAMES)-1],.01),
   " gpu_p95_ms=",snappedf(measured_gpu[ceili(.95*FRAMES)-1],.01),
   " gpu_p99_ms=",snappedf(measured_gpu[ceili(.99*FRAMES)-1],.01))

func _bench_paired(repeat:int)->void:
 var samples:Array[Array]=[[],[]]
 var draw_diffs:Dictionary={}
 for n in range(-WARM,FRAMES):
  var draws:=[0,0]
  # Test the identical pose next to itself rather than giving one arm all
  # first/cold or all later/loaded frames. Reverse order each time.
  var first:=posmod(n+repeat,2)
  for mode in [first,1-first]:
   var begin:=Time.get_ticks_usec()
   _scene(n)
   if mode==1:beam._process(0.)
   else:beam.multimesh.visible_instance_count=0
   await RenderingServer.frame_post_draw
   var elapsed:=(Time.get_ticks_usec()-begin)/1000.
   if n>=0:samples[mode].append(elapsed)
   draws[mode]=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
  if n>=0:
   var delta:int=draws[1]-draws[0]
   draw_diffs[delta]=int(draw_diffs.get(delta,0))+1
 for mode in [0,1]:
  var values:=samples[mode]
  values.sort()
  print("HEADLIGHT_PAIRED ",repeat," on=",mode==1," p95_ms=",snappedf(values[ceili(.95*FRAMES)-1],.01),
   " p99_ms=",snappedf(values[ceili(.99*FRAMES)-1],.01)," worst_ms=",snappedf(values[-1],.01),
   " paired_draw_diffs=",draw_diffs)

func _run()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
  if arg=="--video":capture_video=true
  if arg=="--world-30x-metropolis":new_world=true
  if arg=="--render-times":render_time=true
 if not output.is_empty() and DirAccess.make_dir_recursive_absolute(output)!=OK:
  printerr("FAIL headlights: could not create frame output");quit(2);return
 root.size=Vector2i(960,540)
 Engine.max_fps=0
 if DisplayServer.get_name()!="headless":DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 g=BootGame.new();g.low_quality=true;root.add_child(g);await process_frame
 g.sound.muted=true
 g.low_quality=true
 if new_world:
  var deadline:=Time.get_ticks_msec()+150000
  while (not is_instance_valid(g.level) or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
  _check(is_instance_valid(g.level) and g.level.model.world_pack.layout_id=="world30-s60-g12-neighborhoods-v3","production V3 world boots")
  if failures>0:quit(2);return
  g.player.position=Vector2(40950.,102050.)
  g.level.stream_at(g.player.position,true)
 elif not is_instance_valid(g.level) or g.level.model.generation!=6 or g.world_seed!=SEED:
  g.start_level(SEED,6,true)
 g.resume()
 traffic=g.street_traffic
 if not is_instance_valid(traffic) or not _route(g.player.position):
  printerr("FAIL headlights: missing native city traffic or a real junction");quit(2);return
 _check(g.world.get_node_or_null("StreetHeadlights")==null,"default low has no renderer, meshes or process")
 var temp:="user://headlight-opt-in-test.cfg"
 g.graphics.settings_path=temp
 var old:=ConfigFile.new()
 old.set_value("graphics","resolution","720p")
 old.save(temp)
 g.graphics.load_settings()
 _check(not g.graphics.street_headlights_low and g.graphics.resolution=="720p","old graphics file migrates to off; existing resolution preserved")
 g.view.open_graphics("menu_settings")
 var front:OptionButton=g.view.panel.find_child("RoadHeadlights",true,false)
 _check(is_instance_valid(front) and front.selected==0,"main menu graphics shows off")
 if front==null:quit(1);return
 front.select(1);front.item_selected.emit(1)
 _check(g.graphics.street_headlights_low and g.world.has_node("StreetHeadlights"),"real front control enables runtime renderer")
 var loaded=preload("res://scripts/systems/graphics_settings.gd").new()
 loaded.settings_path=temp;loaded.load_settings()
 _check(loaded.street_headlights_low and loaded.resolution=="720p","on is persisted without changing the existing resolution")
 g.view.open_graphics("pause")
 var pause_options:Array=g.view.panel.find_children("*","OptionButton",false,false)
 var pause_light:OptionButton=pause_options.back()
 _check(pause_light.item_count==2 and pause_light.selected==1,"pause graphics reflects opt-in")
 pause_light.select(0);pause_light.item_selected.emit(0)
 loaded.load_settings()
 _check(not loaded.street_headlights_low and not g.world.has_node("StreetHeadlights"),"pause control disables immediately with no lingering world node; off persists")
 g.low_quality=false;g.sync_street_headlights()
 _check(g.world.has_node("StreetHeadlights") and g.world.get_node("StreetHeadlights").beam_cap()==9,"ordinary profile retains original cap independently")
 g.low_quality=true
 g.graphics.street_headlights_low=true
 g.sync_street_headlights()
 g.resume()
 DirAccess.remove_absolute(temp)
 beam=g.world.get_node("StreetHeadlights")
 truck=g.personal_car
 if not is_instance_valid(truck):
  truck=Car.new();g.world.add_child(truck);truck.setup(g);g.personal_car=truck
 truck.set_physics_process(false);truck.show()
 g.player.position=hub+Vector2(-32.,62.);g.camera.position_smoothing_enabled=false
 g.camera.force_update_scroll()
 g.level.stream_at(hub,true)
 g.set_process(false);g.world.process_mode=Node.PROCESS_MODE_DISABLED
 truck.process_mode=Node.PROCESS_MODE_ALWAYS;truck.set_physics_process(false)
 await physics_frame
 traffic.cars.clear()
 for i in COUNT:
  var vehicle:=Traffic.Car.new()
  vehicle.skin=i%5
  var dims:=Traffic.traffic_dimensions(vehicle.skin)
  vehicle.width=dims.x;vehicle.length=dims.y
  traffic.cars.append(vehicle)
 _scene(71)
 _set_hour(12.)
 beam._process(0.)
 _check(beam.count==0 and beam.multimesh.visible_instance_count==0,"day has no cones")
 truck.driving=false
 await _capture("street-headlights-day")
 _set_hour(0.)
 _scene(71)
 beam._process(0.)
 _check(beam.considered==COUNT and beam.culled>=2 and beam.dropped>=1 and beam.count==1,"parked truck dark; remote NPCs culled")
 truck.driving=true
 beam._process(0.)
 _check(beam.considered==1 and beam.count==beam.beam_cap() and beam.beam_cap()==1,"active player has priority and bypasses NPC collection")
 _check(beam.lobe_count==2 and beam.multimesh.visible_instance_count==2,"front and rear share bounded two-lobe batch")
 var night_strength:float=g.atmosphere.road_lamp_strength
 _set_hour(6.)
 _check(g.atmosphere.road_lamp_strength>0. and g.atmosphere.road_lamp_strength<night_strength,"dawn fades before full daylight")
 _set_hour(0.)
 truck.brake_lamps=false;truck.speed=100.
 beam._process(0.)
 var cruise_rear:Color=beam._last_tint[1]
 _check(cruise_rear.r>cruise_rear.g*5.,"rear spill is distinctly red")
 # The game brake controller, not an FX test toggle, activates the rear lights.
 var parked_camera:Vector2=g.player.position
 truck.advance(0.,1.,0.,1./60.)
 g.player.position=parked_camera;g.camera.force_update_scroll()
 beam._process(0.)
 _check(truck.rear_brake_signal() and beam._last_tint[1].a>cruise_rear.a+.30,"actual player brake strengthens rear spill")
 var orientation:=Vector2.from_angle(truck.rotation)
 _check((beam._last_pose[1] as Transform2D).x.normalized().dot(orientation)<-.999,"rear spill faces away from the driving nose")
 truck.speed=-30.
 beam._process(0.)
 _check(not truck.rear_brake_signal() and is_equal_approx(beam._last_tint[1].a,cruise_rear.a),"reversing keeps red tail lamps without brake flare")
 truck.brake_lamps=false;truck.speed=0.
 _scene(71);beam._process(0.)
 if DisplayServer.get_name()!="headless":
  var tr:Transform2D=beam._last_pose[0]
  var expected:Vector2=truck.global_position+Vector2.from_angle(truck.rotation)*(truck.ride_dimensions.y*Lamp.FRONT_OFFSET)
  _check((beam.to_global(tr.origin-tr.x*.5)).distance_to(expected)<.11,"first beam starts at the active pilot's nose")
  _check(tr.x.normalized().dot(Vector2.from_angle(truck.rotation))>.999,"owned car heading used")
  truck.driving=false
  beam._process(0.)
  var lead:Transform2D=beam._last_pose[0]
  var lead_expected:Vector2=traffic.to_global(traffic.cars[0].pos+traffic.cars[0].direction*traffic.cars[0].length*Lamp.FRONT_OFFSET)
  _check((beam.to_global(lead.origin-lead.x*.5)).distance_to(lead_expected)<.11,"nearest NPC occupies the single low slot")
  _check(lead.x.normalized().dot(traffic.cars[0].direction)>.999,"recorded first yaw is the NPC's forward axis")
  # Observe both verified route headings without the quota switching car IDs
  # merely because a different car is closer at the far end of the turn.
  var pivot_near:Vector2=traffic.to_local(g.camera.get_screen_center_position()+Vector2(7.,0.))
  _position(traffic.cars[0],pivot_near,incoming,178.)
  beam._process(0.)
  var before:Transform2D=beam._last_pose[0]
  _position(traffic.cars[0],pivot_near,outgoing,178.)
  beam._process(0.)
  var after:Transform2D=beam._last_pose[0]
  var reach_distance:float=traffic.cars[0].length*Lamp.FRONT_OFFSET
  _check(before.x.normalized().dot(incoming)>.999 and after.x.normalized().dot(outgoing)>.999
   and absf(before.x.normalized().dot(after.x.normalized()))<.26
   and beam.to_global(before.origin-before.x*.5).distance_to(traffic.to_global(pivot_near+incoming*reach_distance))<.11
   and beam.to_global(after.origin-after.x*.5).distance_to(traffic.to_global(pivot_near+outgoing*reach_distance))<.11,
   "native NPC light starts at the bumper on both headings of the real turn")
  _scene(106)
 # Bring stationary traffic inside the nearest-two budget without changing the replay.
 truck.driving=false
 var queued:Traffic.Car=traffic.cars[3]
 _position(queued,g.camera.get_screen_center_position()+Vector2(7.,0.),Vector2.RIGHT,0.)
 beam._process(0.)
 _check(queued.speed==0. and beam.count==1,"queued traffic can remain lit at zero speed")
 if DisplayServer.get_name()!="headless":
  var queue_ray:Transform2D=beam._last_pose[0]
  var queue_nose:Vector2=traffic.to_global(queued.pos+queued.direction*queued.length*Lamp.FRONT_OFFSET)
  _check((beam.to_global(queue_ray.origin-queue_ray.x*.5)).distance_to(queue_nose)<.11,"the stationary nearest car actually wins the low slot")
 _scene(106)
 _check(queued.brake_on(),"real queued NPC receives brake optics")
 var actual:Traffic.Car=traffic.cars[0]
 var previously:Vector2=actual.pos
 actual.trail=PackedVector2Array([previously+actual.direction*28.,previously+actual.direction*200.])
 actual.knot=0;actual.speed=151.;actual.limit=0.;actual.cruise=178.
 traffic.clock=100.;traffic.sense_time=100.
 traffic._process(.05)
 _check(actual.speed<151. and actual.pos.distance_to(previously)>1. and actual.brake_on(),"NPC real traffic update moves and brakes")
 queued.parked=true
 _check(not queued.brake_on(),"parked traffic has no active lamps")
 beam._process(0.)
 _check(beam.considered==COUNT-1,"parked NPC excluded from pavement optics")
 queued.parked=false
 truck.driving=true
 g.player.set_pedestrian_art_visible(false)
 _scene(66);beam._process(0.)
 traffic.queue_redraw();truck.chassis.queue_redraw()
 await _capture("street-headlights-night-turn")
 g.low_quality=false;beam._process(0.)
 _check(beam.count>1 and beam.lobe_count<=beam.beam_cap()*2,"normal mode illuminates multiple vehicles with one batch")
 await _capture("street-headlights-night-multiple")
 _scene(28);beam._process(0.)
 await _capture("street-headlights-night-other-heading")
 _scene(66);g.low_quality=true;beam._process(0.)
 truck.speed=120.;truck.advance(0.,1.,0.,1./60.)
 g.player.position=parked_camera;_scene(66)
 beam._process(0.);truck.chassis.queue_redraw()
 await _capture("street-headlights-night-brake")
 truck.brake_lamps=false;_scene(66);beam._process(0.);truck.chassis.queue_redraw()
 _set_hour(6.);beam._process(0.);traffic.queue_redraw()
 await _capture("street-headlights-dawn")
 _set_hour(0.);beam._process(0.);traffic.queue_redraw()
 beam.multimesh.visible_instance_count=0
 await _capture("street-headlights-night-reference")
 truck.wrecked=true;beam._process(0.)
 _check(beam.considered==COUNT,"destroyed owned vehicle is dark")
 truck.wrecked=false
 g.camera.zoom*=1.25
 _scene(66);beam._process(0.)
 _check(beam.count>0,"camera zoom still culls far world instances")
 g.camera.zoom/=1.25
 if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--benchmark"):
  if render_time:RenderingServer.viewport_set_measure_render_time(g.display.viewport.get_viewport_rid(),true)
  print("HEADLIGHT_CASE b2208523 seed=",SEED," stored=",COUNT+1," hub=",hub,
   " viewport=",g.display.viewport.size," low=",g.low_quality," frames=",FRAMES," warm=",WARM," phase=00:00")
  for i in 3:
   var first:=i%2==1
   await _bench(str(i+1)+"a",first)
   await _bench(str(i+1)+"b",not first)
 if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--benchmark-paired"):
  for i in 3:await _bench_paired(i+1)
 if capture_video and not output.is_empty() and DisplayServer.get_name()!="headless":
  for frame in range(0,FRAMES,2):
   _scene(frame);beam._process(0.)
   await RenderingServer.frame_post_draw
   var image:Image=g.display.viewport.get_texture().get_image()
   if image!=null and not image.is_empty():image.save_jpg(output.path_join("motion-%03d.jpg"%int(frame/2)),.83)
 print("Street headlights: ",checks-failures,"/",checks," checks, ",failures," failures.")
 g.queue_free();await process_frame
 await create_timer(.24,true,false,true).timeout
 quit(int(failures>0))
