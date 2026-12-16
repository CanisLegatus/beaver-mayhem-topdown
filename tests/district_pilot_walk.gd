extends "res://tests/metro_two_tracks.gd"
## Actual streets/markets route, not a world-data geometry test.
## godot --headless --path . --fixed-fps 60 --script tests/district_pilot_walk.gd -- --district-world-next --seed=42
## On a graphical workstation add capture=/absolute/path and --large-district-test.
## Uses real viewport frames for the same uninterrupted route, never source art.
const FieldTap=preload("res://tests/field_hud_tap.gd")
var g
var frames_walked:=0
var max_step:=0.0
var traced:=0.0

func _stick(where:Vector2,pressed:bool)->void:
 var e:=InputEventScreenTouch.new()
 e.index=0;e.position=where;e.pressed=pressed
 root.push_input(e,true)

func _drag(where:Vector2)->void:
 var e:=InputEventScreenDrag.new()
 e.index=0;e.position=where
 root.push_input(e,true)

func _walk_street(path:PackedVector2Array,label:String)->bool:
 if path.size()<2:return false
 var hud=g.view.hud
 var anchor:Vector2=hud.get_global_transform()*hud.stick_home(false)
 var index:=0
 var last:Vector2=g.player.position
 var stagnant:=0
 var repath:=PackedVector2Array()
 var stretch:=0.
 _stick(anchor,true)
 for frame in 6500:
  if g.mode!="playing":break
  var now:Vector2=g.player.position
  var step:=now.distance_to(last)
  traced+=step;stretch+=step;max_step=maxf(max_step,step);last=now
  frames_walked+=1
  if step<.18:stagnant+=1
  else:stagnant=0
  while index<path.size()-1 and now.distance_to(path[index])<17.:
   index+=1;repath.clear()
  if index==path.size()-1 and now.distance_to(path[-1])<13.:break
  var goal:=path[index]
  if stagnant>28 and (repath.is_empty() or frame%25==0):
   repath=g.level.planner.path(g.level,now,goal,true)
  while not repath.is_empty() and now.distance_to(repath[0])<12.:repath.remove_at(0)
  var aim:=goal if repath.is_empty() else repath[0]
  _drag(anchor+now.direction_to(aim)*54.)
  await physics_frame
 _stick(anchor,false)
 for frame in 5:await physics_frame
 var reached:bool=g.player.position.distance_to(path[-1])<19.
 print("Pilot walk ",label,": reached=",reached," points=",index+1,"/",path.size()," physical distance=",roundi(stretch)," end=",g.player.position," wanted=",path[-1])
 _check(reached,label+" through the live stick and collision world")
 return reached

func _walk_to_service_hall(line_id:String)->bool:
 if not station.services_plan.enabled or station.services_plan.hall_id()==line_id:return true
 const Hall=preload("res://scripts/transit/metro_interchange.gd")
 var index:=-1
 for i in station.services_plan.halls.size():
  if station.services_plan.halls[i].id==line_id:index=i
 var offset:=index-int(station.services_plan.hall)
 if index<0 or absi(offset)!=1:return false
 var direction_x:=float(offset)
 var original_origin:float=station.hall_origin
 if not _walk(Vector2(0,21.1)) or not _walk(Vector2(direction_x*Hall.X,21.1)) or not _walk(Vector2(direction_x*Hall.X,Hall.Z)):return false
 var bounds:Rect2=station.get_global_rect()
 var anchor:=bounds.position+bounds.size*Vector2(.16,.47)
 var target:=Vector2(original_origin+direction_x*(Hall.STEP-Hall.X),Hall.Z)
 var previous:Vector3=station.camera.global_position
 var max_camera_step:=0.
 var here:=Vector2(station.pose)+Vector2(station.hall_origin,0.)
 _touch(anchor,true)
 for i in range(720):
  var delta:=target-here
  if delta.length()<.13:break
  var local:=delta.limit_length(minf(delta.length()*3.2,1.)).rotated(station.yaw)
  var drag:=InputEventScreenDrag.new()
  drag.index=3;drag.position=anchor+local*54.
  root.push_input(drag,true)
  station._advance(.035)
  here=Vector2(station.pose)+Vector2(station.hall_origin,0.)
  var camera_now:Vector3=station.camera.global_position
  max_camera_step=maxf(max_camera_step,camera_now.distance_to(previous));previous=camera_now
 _touch(anchor,false)
 _check(here.distance_to(target)<.16 and station.services_plan.hall_id()==line_id,"native signed walk between branch halls")
 _check(max_camera_step>.05 and max_camera_step<.17 and station.camera.get_instance_id()==camera_id,"same camera and no jumps at the transfer gallery seam")
 if here.distance_to(target)>=.16 or station.services_plan.hall_id()!=line_id:return false
 return _walk(Vector2(-direction_x*Hall.X,21.1)) and _walk(Vector2(0,21.1))

func _run()->void:
 Input.emulate_mouse_from_touch=true
 var args:=OS.get_cmdline_user_args()
 for arg:String in args:
  if not arg.begins_with("capture="):continue
  if DisplayServer.get_name()=="headless":
   print("No graphical renderer: no evidence frames were captured.")
  else:
   var folder:=arg.trim_prefix("capture=")
   if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder)!=OK:
    _check(false,"native capture folder must be a writable absolute directory");quit(2);return
   capture_dir=folder
 root.size=Vector2i(1200 if "wide" in args else 960,540)
 g=Game.new();game=g;root.add_child(g)
 await process_frame
 var model=g.level.model
 var large:bool="--large-district-test" in OS.get_cmdline_user_args()
 _check(model.generation==(10 if large else 9) and g.world_seed==42,"new campaign via opt-in pilot, seed 42")
 if large:
  _check(model.chunk_count==47 and model.chunks.size()==2209 and model.world_size()==37600,"47 x 47 native 800-unit chunks")
  _check(model.bases.size()==49 and model.province_cells==5 and model.province_span==4000,"49 provinces, native 5 x 5 province blocks")
  _check(g.strategy.state.topology.valid_territories(g.strategy.state.territories),"canonically located bases, territories and frontier")
  _check(g.level.loaded.size()<=9,"player still streams a radius of one chunk")
  const Data=preload("res://scripts/world/world_data.gd")
  const Atlas=preload("res://scripts/world/district_atlas.gd")
  const Planner=preload("res://scripts/world/district_planner.gd")
  var terrain=Data.new()
  terrain.generation=10;terrain.topology=model.topology;terrain.owners=model.owners;terrain.world_seed=model.world_seed
  terrain.river_points=model.river_points;terrain.hamlets=model.hamlets;terrain.terrain_noise=model.terrain_noise
  var intents:=Atlas.assign(terrain.world_seed,terrain.owners,Atlas.wet_zones(terrain))
  var candidates:=Planner.new().draft(terrain)
  _check(terrain.chunks.is_empty() and terrain.bases.is_empty() and terrain.country.graph.get_point_count()==0,"role/neighbour proposal uses bare terrain without roads or parcels")
  _check(intents.size()==49 and model.district_blueprints==intents and candidates.size()==model.district_diagnostics.candidate_count,"constructed world uses the role and adjacency plan calculated from that terrain")
  print("Large pilot plan districts=",model.district_plans.size()," civic=",model.civic_sites.size()," centre=",model.district_centre," generation ms=",g.level.generation_ms)
 var pilot:Dictionary=g.level.model.get("district_pilot") if "district_pilot" in g.level.model else {}
 if pilot.is_empty():_check(false,"planned route and parcels exist");quit(1);return
 var centre:Dictionary=pilot.plaza
 var suburb:Dictionary=pilot.origin_station
 var clinic:Dictionary=pilot.hospital
 _check(centre.zone!=suburb.zone and suburb.zone!=clinic.zone,"three connected sites in distinct provinces")
 _check(g.level.model.owners[centre.zone]=="redneck" and g.level.model.owners[clinic.zone]=="beaver","native ownership, no test override")
 g.sound.muted=true;g.set_immortal(true)
 g.money=25 # Test wallet at scenario start; the kiosk must still deduct one real fare.
 # Place the fixture once at the beginning of the mission. There are no
 # assignments to position after this (including going to the market).
 g.player.position=centre.approach
 g.level.stream_at(g.player.position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await physics_frame;await physics_frame
 await _screen("city-square")
 if not await _walk_street(pilot.market_walk,"plaza → real storefront"):quit(1);return
 var actual:Dictionary=g.nearby_building()
 _check(not actual.is_empty() and actual.get("kind","")=="shop" and actual.get("province","")==centre.zone,"native shop entry belongs to this center")
 var back:PackedVector2Array=pilot.market_walk.duplicate()
 back.reverse()
 if not await _walk_street(back,"storefront → square"):quit(1);return
 if not await _walk_street(pilot.centre_to_suburb,"square → suburb station"):quit(1);return
 _check(max_step<13. and traced>100.,"continuous walk, largest physical step within player speed")
 var stop:Dictionary=g.nearby_transit()
 _check(stop.get("mode","")=="metro" and stop.get("id","")=="metro:"+str(suburb.zone),"real station discovered from planned street entrance")
 await _screen("suburb-entrance")
 if not stop.is_empty() and stop.get("mode","")=="metro":
  await FieldTap.tap(g.view.hud.transit_button)
  _check(g.mode=="station" and is_instance_valid(g.separated) and g.transit_stop.id==stop.id,"street HUD enters the same physical station")
 if g.mode!="station":quit(1);return
 station=g.separated
 var destination:="metro:"+str(clinic.zone)
 var travel_side:=-1
 for line:Dictionary in g.transit_network.lines:
  if line.get("mode","")!="metro":continue
  var a:int=line.stop_ids.find(stop.id)
  var b:int=line.stop_ids.find(destination)
  if a<0 or b<0 or absi(a-b)!=1:continue
  route_under_test=line.id
  travel_side=int(b<a)
  break
 _check(not route_under_test.is_empty() and travel_side>=0,"district nodes share a real directional service")
 if travel_side<0:quit(1);return
 _check(station.gallery.architecture_tag=="redneck","departure has its actual district theme")
 var cash:int=g.money
 camera_id=station.camera.get_instance_id();consist_id=station.train.get_instance_id()
 _check(_walk(Vector2(0.,0.)) and _walk(Vector2(-3.55,-1.23)),"walks to actual ticket desk")
 await FieldTap.tap(station.action)
 _check(station.ticket and g.money==cash-8,"one real fare")
 if not station.ticket:quit(1);return
 _check(_walk(Vector2(0.,.1)) and _walk(Vector2(0.,18.3)),"walks through turnstile and down escalator")
 if large:
  _check(station.services_plan.halls.size()>1 and station.services_plan.hall_id()!=route_under_test,"the V5 departure uses its separate physical hall, not the entry hall")
  if not _walk_to_service_hall(route_under_test):_check(false,"actual gallery opens onto the intended branch");quit(1);return
  var depot=station.gallery.vehicle.depot
  var deadline:=Time.get_ticks_msec()+2000
  while depot!=null and not depot.requests.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
  _check(depot!=null and depot.requests.is_empty() and depot.loaded.size()==15,"all 15 faction vehicle resources ready without blocking the station")
  if failures:quit(1);return
 if not await _go_platform(travel_side):_check(false,"correct physical platform");quit(1);return
 if not await _train_on(travel_side):quit(1);return
 _check(station.next_stop.id==destination,"correct direction before boarding")
 if large:_check(station.operator_id=="redneck" and not station.run_id.is_empty(),"real outbound Lumberjack train from the suburb")
 await _screen("city-departure-platform")
 if station.next_stop.id!=destination or not await _ride_one(travel_side):quit(1);return
 _check(station.gallery.architecture_tag=="beaver","arrives on the actual themed beaver side")
 if large:_check(station.terminal_reason=="frontier" and station.operator_id=="redneck" and station.gallery.vehicle.faction=="redneck","same actual Lumberjack vehicle through alighting at the first Beaver station")
 await _screen("beaver-arrival-platform")
 if not await _go_platform(0):_check(false,"way to surface after beaver arrival");quit(1);return
 _check(_walk(Vector2(0.,16.95)) and _walk(Vector2(0.,2.7)) and _walk(Vector2(0.,-6.)),"walks back up to actual exit")
 await _frames()
 await FieldTap.tap(station.action)
 _check(g.mode=="playing" and g.player.position.distance_to(pilot.destination_station.approach)<20.0 and g.money==cash-8,"same ticket and correct street approach after exit")
 if g.mode!="playing":quit(1);return
 if not await _walk_street(pilot.hospital_walk,"station → beaver hospital doorstep"):quit(1);return
 var door:Dictionary=g.nearby_building()
 var expected:="civic-hospital-"+str(clinic.zone)
 _check(door.get("id","")==expected and door.get("kind","")=="hospital","actual hospital at the end of the walk")
 await _screen("beaver-hospital-exterior")
 if door.get("id","")!=expected:quit(1);return
 var hud=g.view.hud
 await FieldTap.tap(hud.building_button if hud.building_button.visible else hud.interact)
 _check(g.mode=="building" and g.active_portal.id==expected,"native entry into the same working hospital")
 await _screen("beaver-hospital-interior")
 print("District pilot: ",checks," checks, ",failures," failures; frames=",frames_walked,", max step=",max_step)
 g.queue_free()
 await process_frame
 quit(1 if failures else 0)
