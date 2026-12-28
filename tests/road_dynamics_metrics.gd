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
 var turn_time:=-1.;var short_tap_yaw:=0.
 for j in 3*hz:
  var heading:float=c.rotation
  var rear:Vector2=c.position-Vector2.from_angle(heading)*float(c.wheelbase)*.5
  c.speed=v;c.last_speed=v
  c.advance(0.,0.,sign_steer,dt)
  if j==roundi(hz*.1)-1:short_tap_yaw=absf(rad_to_deg(c.rotation))
  if turn_time<0. and absf(c.rotation)>=PI*.5:turn_time=(j+1)*dt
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
 # Outer front wheel follows the circle around the instantaneous rear-axle turn centre.
 var rear_radius:float=absf(v0/dy_end)
 var nominal_diameter_m:=2.*Vector2(rear_radius+Car.BODY_WIDTH*.5,c.wheelbase).length()*5.7/Car.BODY_LENGTH
 return {"turn_90_s":turn_time,"tap_100ms_yaw":short_tap_yaw,"outer_diameter_m":nominal_diameter_m,"x":c.position.x,"y":c.position.y,"yaw_deg":rad_to_deg(c.rotation),"R_over_L":absf(v0/dy_end)/c.wheelbase,"scrub_peak":max_scrub,"scrub_dist":total_scrub,"lat_g":peak_lat/(9.81*124./5.7)}
func run()->void:
 var f:=Fixture.new();root.add_child(f);f.add_child(f.view);f.add_child(f.player);f.add_child(f.camera)
 c=Car.new();root.add_child(c);c.setup(f);c.set_physics_process(false);c.driving=true
 await physics_frame
 var rows:Dictionary={}
 for hz in [30,60]:
  var dt:=1./float(hz)
  var a:=arc(hz,97.,1.);var b:=arc(hz,-97.,1.);var left:=arc(hz,97.,-1.)
  var fast:=arc(hz,600.,1.);var medium:=arc(hz,300.,1.)
  print("KIN ",hz," low=",a," reverse=",b," medium_g=",medium.lat_g," fast=",fast)
  check(a.outer_diameter_m>=12.4 and a.outer_diameter_m<=13.5,"pickup-sized outer front turning circle")
  check(a.turn_90_s>1.3 and a.turn_90_s<1.65,"parking-speed right angle without a sluggish turn")
  check(a.tap_100ms_yaw>1.4 and a.tap_100ms_yaw<2.0,"short steering tap moves the car without snapping")
  check(a.scrub_peak<=.5,"rear axle does not scrub while steering")
  check(absf(b.R_over_L-a.R_over_L)<.02 and b.yaw_deg<0.,"reverse opposite signed yaw")
  check(absf(left.y+a.y)<.2 and absf(left.x-a.x)<.2,"mirror")
  check(fast.lat_g>2.65 and fast.lat_g<2.95 and medium.lat_g>1.95 and medium.lat_g<2.25,"bounded arcade road lateral budget at speed")
  check(fast.tap_100ms_yaw>3.8 and fast.tap_100ms_yaw<5.2 and fast.scrub_peak>65. and fast.scrub_peak<125.,"fast deliberate direction change and finite lateral slip")
  var drift_before:float=absf(c.lateral_speed)
  for i in hz:c.advance(1.,0.,0.,dt)
  check(absf(c.lateral_speed)<maxf(2.,drift_before*.12),"slip settles on straight throttle")
  reset_at(0.)
  for i in hz:c.advance(0.,0.,1.,dt)
  check(c.rotation==0. and c.position==Vector2.ZERO,"no spin in place")
  reset_at(300.)
  var tick:=0
  while c.speed>0. and tick<hz*5:c.advance(0.,1.,0.,dt);tick+=1
  var stop_m:float=c.position.length()*5.7/124.
  print("BRAKE ",hz," time=",tick*dt," visual_dist_m=",stop_m)
  check(stop_m>3. and stop_m<7.,"braking distance from 49.65 km/h")
  for i in floori(hz*.2):c.advance(0.,1.,0.,dt)
  check(is_zero_approx(c.speed),"no unintended immediate reverse")
  reset_at(300.);for i in hz:c.advance(0.,0.,0.,dt)
  var coast:float=c.speed
  check(coast>260. and coast<290.,"coast allows rolling")
  reset_at(0.);tick=0
  while c.speed<361. and tick<hz*10:c.advance(1.,0.,0.,dt);tick+=1
  print("ACCEL ",hz," 0to60=",tick*dt," coast_1s=",coast)
  check(tick*dt>1.7 and tick*dt<2.4,"responsive 0–60 without instant throttle")
  reset_at(Car.HANDLING_REFERENCE_SPEED);tick=0
  while c.speed>0. and tick<hz*5:c.advance(0.,1.,0.,dt);tick+=1
  print("TOP BRAKE ",hz," t=",tick*dt," dist_lengths=",c.position.length()/Car.BODY_LENGTH)
  check(tick*dt<2.0 and c.position.length()/Car.BODY_LENGTH<5.5,"service braking at the R7 reference speed is unchanged")
  reset_at(500.)
  for i in roundi(hz*.65):c.advance(1.,0.,1.,dt)
  var first_yaw:float=c.rotation
  for i in roundi(hz*.65):c.advance(1.,0.,-1.,dt)
  var second_yaw:float=c.rotation
  print("SLALOM ",hz," first_deg=",rad_to_deg(first_yaw)," final_deg=",rad_to_deg(second_yaw)," speed=",c.speed)
  check(first_yaw>.45 and absf(second_yaw)<.35 and c.speed>500.,"countersteer promptly without killing momentum")
  reset_at(500.)
  for i in roundi(hz*.75):c.advance(1.,1.,1.,dt)
  var slide_yaw:float=c.rotation;var slide_v:float=c.speed;var slip:float=absf(c.lateral_speed)
  for i in hz:c.advance(1.,0.,0.,dt)
  print("HANDBRAKE ",hz," yaw=",rad_to_deg(slide_yaw)," v=",slide_v," slip=",slip," release_slip=",c.lateral_speed)
  check(slide_yaw>.8 and slide_v>200. and slip>90. and absf(c.lateral_speed)<10.,"controlled rear slide and recover")
  rows[hz]=a
 var dr:=Vector2(rows[30].x,rows[30].y).distance_to(Vector2(rows[60].x,rows[60].y))
 check(dr<1. and absf(rows[30].yaw_deg-rows[60].yaw_deg)<1.,"30/60 equivalent")
 # Do not set speed to the advertised number: integrate all profiles
 # from rest then hold the throttle past equilibrium, with no artificial cap.
 var terminals:Array[float]=[]
 for skin in range(-1,8):
  c.set_power_profile(skin);reset_at(0.)
  for i in 30*50:c.advance(1.,0.,0.,1./30.)
  var actual:float=c.speed
  var target:float=c.top_speed()
  var further:=0.
  for i in 30*6:c.advance(1.,0.,0.,1./30.);further=maxf(further,absf(float(c.speed)-actual))
  check(absf(actual-target)<.05 and further<.05 and actual>Car.HANDLING_REFERENCE_SPEED,"finite, independent terminal speed for model %d"%skin)
  check(absf(c.position.x)>1000. and c.rotation==0. and c.position==f.player.position,"terminal speed reflects actual world motion for model %d"%skin)
  terminals.append(actual)
  print("ROAD TERMINAL skin=",skin," expected=",target," actual=",actual," km_h=",actual*Car.DASH_KMH)
  reset_at(actual*1.1)
  for i in 30:c.advance(1.,0.,0.,1./30.)
  check(c.speed<actual*1.1 and c.speed>actual,"overspeed dissipates without an instantaneous clamp")
 check(terminals.max()-terminals.min()>160.,"models differ materially")
 c.set_power_profile(-1);reset_at(0.)
 for i in 30*50:c.advance(.5,0.,0.,1./30.)
 check(c.speed<c.top_speed()*.75 and c.speed>c.top_speed()*.60,"partial throttle has a lower continuous equilibrium")
 print("KINEMATICS ",checks," pass=",checks-bad," failures=",bad," delta_30_60=",dr)
 c.queue_free();f.queue_free();await process_frame
 quit(1 if bad>0 else 0)
