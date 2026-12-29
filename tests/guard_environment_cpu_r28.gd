extends SceneTree
# Diagnostic only. Optional -- --reference=/absolute/dir compares actual R27
# scripts named guard_yard.base.gd and guard_walk_site.base.gd in that directory.
const Yard=preload("res://scripts/jobs/guard_yard.gd")
const Site=preload("res://scripts/jobs/guard_walk_site.gd")
const GuardSky=preload("res://scripts/jobs/guard_sky.gd")
const STEPS:=512
var failures:=0
var checks:=0

class Doors:
 var door:=Node3D.new()
 var door_goal:=0.
class Supply:
 var props:=Doors.new()
class Table:
 var camera:Camera3D
 var supply:=Supply.new()
 var cozy:Node
 var view_in_motion:=false

func _initialize()->void:_test.call_deferred()

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  if failures<12:printerr("FAIL environment R28: ",label)

func route_reference(yard,gate:Vector3,sack:Vector3,p:float,bend:float,alignment:float)->Dictionary:
 var points:PackedVector3Array=yard._approach_points(gate,sack,bend,alignment)
 var sum:=0.
 for i in range(1,points.size()):sum+=points[i-1].distance_to(points[i])
 var left:=clampf(p,0.,1.)*sum
 var climb_total:=0.
 for i in range(yard.CLIMB_FIRST+1,yard.CLIMB_LAST+1):climb_total+=points[i-1].distance_to(points[i])
 var climbed:=0.
 for i in range(1,points.size()):
  var segment:=points[i-1].distance_to(points[i])
  if segment<.0001:continue
  if left<segment:
   var place:=points[i-1].lerp(points[i],left/segment)
   var phase:=-1.
   if i>yard.CLIMB_FIRST and i<=yard.CLIMB_LAST:phase=clampf((climbed+left)/climb_total,0.,1.)
   return {"position":place,"climb":phase,"side":signf(gate.x)}
  if i>yard.CLIMB_FIRST and i<=yard.CLIMB_LAST:climbed+=segment
  left-=segment
 return {"position":sack,"climb":-1.,"side":signf(gate.x)}

func site_oracle(cam:Camera3D)->bool:
 var eye:=cam.global_position
 if absf(eye.x)>2.58 or eye.y<.10 or eye.y>2.38 or eye.z< -4.28 or eye.z> -1.02:return true
 if cam.projection!=Camera3D.PROJECTION_PERSPECTIVE:return true
 var corners:Array[Vector3]=[]
 for x in [-.92,.92]:
  for y in [1.10,1.94]:
   for z in [-4.47,-4.29]:corners.append(Vector3(x,y,z))
 var interior:=eye-cam.global_basis.z*(cam.near+(cam.far-cam.near)*.5)
 for plane:Plane in cam.get_frustum():
  var side:=1. if plane.distance_to(interior)>=0. else -1.
  var outside:=true
  for corner:Vector3 in corners:
   if side*plane.distance_to(corner)>=-.025:
    outside=false;break
  if outside:return false
 return true

func timing(now:Callable,was:Callable)->Array:
 var base:Array[float]=[]
 var new:Array[float]=[]
 for pass_index in 56:
  for alternate in 2:
   var old:bool=(pass_index+alternate)%2==0
   var sample:=was if old else now
   var start:=Time.get_ticks_usec()
   for i in STEPS:sample.call(i)
   var us:=float(Time.get_ticks_usec()-start)/STEPS
   if pass_index>3:
    if old:base.append(us)
    else:new.append(us)
 return [stats(base),stats(new)]

func stats(values:Array[float])->Array:
 values.sort()
 return [values[int(values.size()*.50)],values[int(values.size()*.95)],values.back()]

func sample_route(yard,patterns:Array,i:int)->Dictionary:
 var row:Array=patterns[(i/8+i%8)%patterns.size()]
 return yard.visitor_route_sample(row[0],row[1],(i%311)/310.,row[2],row[3])

func test_routes(yard,reference)->void:
 var patterns:Array=[]
 for i in 12:
  patterns.append([yard.visitor_entrance(i) if i%2==0 else yard.visitor_exit(i),Vector3((i%3-1)*.70,.061,-10.3-float(i%2)*.57),.15 if i%3==0 else float(i)*-.01,.36 if i%2==0 else -.36])
 # Cover both full reuse and eviction, all segments, finite endpoint clamping.
 for i in 4096:
  var row:Array=patterns[i%patterns.size()]
  var target:Vector3=row[1] if i%5!=0 else row[1]+Vector3(float(i)*.005,0.,0.)
  var p:=float(i%257)/250.-.012
  var actual:Dictionary=yard.visitor_route_sample(row[0],target,p,row[2],row[3])
  var prior:Dictionary=route_reference(yard,row[0],target,p,row[2],row[3])
  check(actual==prior,"exact route/phase")
 check(yard._route_shapes.size()==yard.ROUTE_SHAPES_MAX,"route memory bounded")
 if is_instance_valid(reference):
  var data:=timing(func(i:int):sample_route(yard,patterns,i),func(i:int):sample_route(reference,patterns,i))
  print("R28 bench exact route about six simultaneous actors us/call p50/p95/max (",STEPS," calls per sample): ",data)

func setup_traffic(yard)->void:
 yard.traffic=Node3D.new();yard.add_child(yard.traffic);yard.traffic.hide()
 yard.traffic_glow=StandardMaterial3D.new();yard.traffic_glow.emission_enabled=true
 yard.road_spill=MeshInstance3D.new();yard.traffic.add_child(yard.road_spill);yard.road_spill.hide()
 yard.headlamp_air=Node3D.new();yard.traffic.add_child(yard.headlamp_air);yard.headlamp_air.hide()
 for i in 2:
  var beam:=SpotLight3D.new();yard.traffic.add_child(beam);beam.hide();yard.beams.append(beam)

func traffic_signature(yard)->Array:
 return [yard.traffic.visible,yard.traffic.transform,yard.traffic_glow.emission_enabled,yard.traffic_glow.emission_energy_multiplier,yard.road_spill.visible,yard.headlamp_air.visible,yard.beams[0].visible,yard.beams[1].visible]

func _test()->void:
 var ref_dir:=""
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--reference="):ref_dir=arg.trim_prefix("--reference=")
 var yard=Yard.new();root.add_child(yard)
 var site=Site.new();root.add_child(site);site.set_process(false)
 var table:=Table.new();site.t=table
 var vp:=SubViewport.new();vp.own_world_3d=true;vp.size=Vector2i(1280,720);root.add_child(vp)
 var cam:=Camera3D.new();vp.add_child(cam);cam.make_current();table.camera=cam
 var old_yard:Variant
 var old_site:Variant
 if not ref_dir.is_empty():
  var old_yard_script:=load(ref_dir.path_join("guard_yard.base.gd")) as Script
  var old_site_script:=load(ref_dir.path_join("guard_walk_site.base.gd")) as Script
  if old_yard_script==null or old_site_script==null:quit(2);return
  old_yard=old_yard_script.new();root.add_child(old_yard)
  old_site=old_site_script.new();root.add_child(old_site);old_site.set_process(false);old_site.t=table
 test_routes(yard,old_yard)
 var rng:=RandomNumberGenerator.new();rng.seed=384463
 for i in 2400:
  vp.size=Vector2i(700,1300) if i%6==0 else Vector2i(1300,700)
  cam.projection=Camera3D.PROJECTION_ORTHOGONAL if i%13==0 else Camera3D.PROJECTION_PERSPECTIVE
  cam.position=Vector3(rng.randf_range(-2.8,2.8),rng.randf_range(.05,2.5),rng.randf_range(-4.3,-1.0))
  cam.rotation=Vector3(rng.randf_range(-1.5,1.5),rng.randf_range(-PI,PI),0)
  cam.fov=rng.randf_range(38,114);cam.h_offset=rng.randf_range(-.2,.2);cam.v_offset=rng.randf_range(-.15,.15)
  cam.force_update_transform()
  check(site.district_in_view()==site_oracle(cam),"exact expanded casement classification")
 cam.projection=Camera3D.PROJECTION_PERSPECTIVE;cam.position=Vector3(0,1.56,-2.62);cam.rotation=Vector3(0.,PI*.5,0.);cam.force_update_transform()
 check(not site.district_in_view(),"solid cabin hides district")
 table.supply.props.door_goal=.8
 check(site.district_in_view(),"rear door changing always retains district")
 table.supply.props.door_goal=0.
 table.view_in_motion=true
 check(site.district_in_view(),"camera tween always retains district")
 table.view_in_motion=false
 if is_instance_valid(old_site):
  var data:=timing(func(_i:int):site.district_in_view(),func(_i:int):old_site.district_in_view())
  print("R28 bench exact district reject us/call p50/p95/max: ",data)
 # Exact ephemeris for retrospective clock changes and all three profiles.
 for profile in 3:
  yard.watch_clock_profile=profile
  for i in 300:
   var seconds:=float((i*1297)%961)
   var before:=GuardSky.solar_darkness(yard.civil_fraction(seconds))
   check(yard.darkness(seconds)==before and yard.darkness(seconds)==before,"solar fraction exact")
 if is_instance_valid(old_yard):
  yard.watch_clock_profile=0
  var data:=timing(func(i:int):
   var at:=float(i)*.1
   yard.darkness(at);yard.darkness(at);yard.darkness(at)
  ,func(i:int):
   var at:=float(i)*.1
   old_yard.darkness(at);old_yard.darkness(at);old_yard.darkness(at)
  )
  print("R28 bench 3 consumers same solar sample us/group p50/p95/max: ",data)
  setup_traffic(yard);setup_traffic(old_yard)
  for i in 3200:
   var seconds:=float(i%2700)*.35
   yard.power_available=(i%7)<4;old_yard.power_available=yard.power_available
   yard.update_traffic(seconds);old_yard.update_traffic(seconds)
   check(traffic_signature(yard)==traffic_signature(old_yard),"day/night/blackout traffic exact")
  data=timing(func(i:int):yard.update_traffic(float(i)*1.7),func(i:int):old_yard.update_traffic(float(i)*1.7))
  print("R28 bench actual traffic us/call p50/p95/max: ",data)
 table.supply.props.door.free()
 print("R28 ENVIRONMENT ROUTE/PORTAL/SUN ",checks-failures,"/",checks)
 quit(int(failures>0))
