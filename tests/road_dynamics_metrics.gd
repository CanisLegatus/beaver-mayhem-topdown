extends SceneTree
# Compare the actual CharacterBody controller with identical inputs.
const Car=preload("res://scripts/transit/personal_car.gd")
class Assets:
 func get_texture(_k):return null
class Pawn extends Node2D:
 var velocity:=Vector2.ZERO
 var motion_velocity:=Vector2.ZERO
class Fixture extends Node:
 var view:=Node.new()
 var player:=Pawn.new()
 var camera:=Camera2D.new()
 var assets:=Assets.new()
 var mode:="paused"
 var residence_id:=""
var c
var checks:=0
var bad:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL ",msg)
func reset_at(v:float)->void:
 c.position=Vector2.ZERO;c.rotation=0.;c.speed=v;c.velocity=Vector2(v,0.);c.reverse_delay=0.;c.brake_lamps=false;c._reset_dynamics()
func arc(hz:int,v:float,sign_steer:float)->Dictionary:
 var dt:=1./hz
 reset_at(v)
 var max_scrub:=0.;var total_scrub:=0.;var peak_lat:=0.;var dy_end:=0.;var v0:=0.;var t:=0.
 for j in 3*hz:
  var heading:float=c.rotation
  var rear:Vector2=c.position-Vector2.from_angle(heading)*float(c.wheelbase)*.5
  c.speed=v;c.last_speed=v
  c.advance(0.,0.,sign_steer,dt)
  # Fixture holds v up to small coasting over one timestep; compute actual rear travel.
  var yaw:float=wrapf(c.rotation-heading,-PI,PI)
  var dr:Vector2=(c.position-Vector2.from_angle(c.rotation)*float(c.wheelbase)*.5)-rear
  var tangent:=Vector2.from_angle(heading+yaw*.5)
  var scrub:=absf(dr.dot(tangent.orthogonal()))/dt
  max_scrub=maxf(max_scrub,scrub);total_scrub+=scrub*dt
  var v_t:=dr.dot(tangent)/dt
  peak_lat=maxf(peak_lat,absf(yaw*v_t/dt))
  if j>=2*hz:
   dy_end+=yaw;v0+=v_t*dt;t+=dt
 return {"x":c.position.x,"y":c.position.y,"yaw_deg":rad_to_deg(c.rotation),"R_over_L":absf(v0/dy_end)/c.wheelbase,"scrub_peak":max_scrub,"scrub_dist":total_scrub,"lat_g":peak_lat/(9.81*124./5.7)}
func run()->void:
 var f:=Fixture.new();root.add_child(f);f.add_child(f.view);f.add_child(f.player);f.add_child(f.camera)
 c=Car.new();root.add_child(c);c.setup(f);c.set_physics_process(false);c.driving=true
 await physics_frame
 var rows:Dictionary={}
 for hz in [30,60]:
  var dt:=1./float(hz)
  var a:=arc(hz,97.,1.);var b:=arc(hz,-97.,1.);var left:=arc(hz,97.,-1.)
  var fast:=arc(hz,600.,1.);var medium:=arc(hz,300.,1.)
  print("KIN ",hz," low=",a," reverse=",b," medium_g=",medium.lat_g," fast_g=",fast.lat_g)
  check(a.R_over_L>=1.40 and a.R_over_L<=1.65,"parking geometry")
  check(a.scrub_peak<=.5,"rear axle does not scrub while steering")
  check(absf(b.R_over_L-a.R_over_L)<.02 and b.yaw_deg<0.,"reverse opposite signed yaw")
  check(absf(left.y+a.y)<.2 and absf(left.x-a.x)<.2,"mirror")
  check(fast.lat_g<1.10 and medium.lat_g<1.10,"dry road lateral budget")
  reset_at(0.)
  for i in hz:c.advance(0.,0.,1.,dt)
  check(c.rotation==0. and c.position==Vector2.ZERO,"no spin in place")
  reset_at(300.)
  var tick:=0
  while c.speed>0. and tick<hz*5:c.advance(0.,1.,0.,dt);tick+=1
  var stop_m:float=c.position.length()*5.7/124.
  print("BRAKE ",hz," time=",tick*dt," visual_dist_m=",stop_m)
  check(stop_m>8. and stop_m<12.,"braking distance from 49.65 km/h")
  for i in floori(hz*.2):c.advance(0.,1.,0.,dt)
  check(is_zero_approx(c.speed),"no unintended immediate reverse")
  reset_at(300.);for i in hz:c.advance(0.,0.,0.,dt)
  var coast:float=c.speed
  check(coast>260. and coast<290.,"coast allows rolling")
  reset_at(0.);tick=0
  while c.speed<361. and tick<hz*10:c.advance(1.,0.,0.,dt);tick+=1
  print("ACCEL ",hz," 0to60=",tick*dt," coast_1s=",coast)
  rows[hz]=a
 var dr:=Vector2(rows[30].x,rows[30].y).distance_to(Vector2(rows[60].x,rows[60].y))
 check(dr<1. and absf(rows[30].yaw_deg-rows[60].yaw_deg)<1.,"30/60 equivalent")
 print("KINEMATICS ",checks," pass=",checks-bad," failures=",bad," delta_30_60=",dr)
 c.queue_free();f.queue_free();await process_frame
 quit(1 if bad>0 else 0)
