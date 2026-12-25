extends SceneTree
# Test actual PersonalCar.advance() with a minimal world node, no alternate simulator.
const Car=preload("res://scripts/transit/personal_car.gd")
class Assets:
 func get_texture(_key):return null
class Pawn extends Node2D:
 var velocity:=Vector2.ZERO
 var motion_velocity:=Vector2.ZERO
class Fixture extends Node:
 var assets:=Assets.new()
 var view:=Node.new()
 var player:=Pawn.new()
 var camera:=Camera2D.new()
 var mode:="paused"
 var residence_id:=""
var failures:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,label:String)->void:
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func _test()->void:
 var f:=Fixture.new();root.add_child(f);f.add_child(f.view);f.add_child(f.player);f.add_child(f.camera)
 var c:=Car.new();root.add_child(c);c.setup(f);c.set_physics_process(false);c.driving=true
 await physics_frame
 var is_new:=c.has_method("_configure_hull")
 var rows:Array=[]
 for hz in [60,30]:
  var dt:=1./float(hz)
  c.position=Vector2.ZERO;c.rotation=0.;c.speed=0.;c.velocity=Vector2.ZERO
  if is_new:c.call("_reset_dynamics")
  for i in hz*2:c.advance(.33,0.,0.,dt)
  # Same start position, speed and yaw at full-lock parking test.
  c.position=Vector2.ZERO;c.rotation=0.;c.speed=97.;c.velocity=Vector2(97,0)
  if is_new:c.call("_reset_dynamics")
  var start:=c.position
  var maximum_side:=0.;var peak_lead:=0.
  var first_delta:=0.
  var rear_travel:=0.
  var rear_expected:=0.
  for i in hz*2:
   c.speed=97.+Car.COAST*dt
   if is_new:c.set("last_speed",c.speed) # constant-speed fixture, not an external impact
   var v_before:=c.speed
   var axle_at:=c.position-Vector2.from_angle(c.rotation)*c.wheelbase*.5
   c.advance(0.,0.,1.,dt)
   rear_expected+=(c.speed+v_before)*.5*dt
   rear_travel+=(c.position-Vector2.from_angle(c.rotation)*c.wheelbase*.5).distance_to(axle_at)
   if i==0:first_delta=rad_to_deg(c.rotation)
   if hz==60 and i%3==0:print("TRACE,",(i+1)*dt,",",c.position.x,",",c.position.y,",",c.rotation)
   maximum_side=maxf(maximum_side,absf(c.velocity.dot(Vector2.RIGHT.rotated(c.rotation).orthogonal())))
   peak_lead=maxf(peak_lead,f.camera.offset.length())
  var row:Dictionary={"hz":hz,"end":c.position,"yaw":rad_to_deg(c.rotation),"initial_deg":first_delta,"side":maximum_side,"lead":peak_lead,"rear_travel":rear_travel}
  rows.append(row);print("TURN ",row)
  if is_new:
   check(first_delta<.8,"smooth initial steering at %d Hz"%hz)
   check(maximum_side>5.,"vehicle has lateral dynamics at %d Hz"%hz)
   check(peak_lead<92.,"camera bounded at %d Hz"%hz)
   check(absf(rear_travel-rear_expected)<.2 and start.distance_to(c.position)>150.,"actual rear-axle travel over parking arc at %d Hz"%hz)
  # Reverse steering mirrors forward; start still, gas held 0.6s, then brake.
  c.position=Vector2.ZERO;c.rotation=0.;c.speed=0.;c.velocity=Vector2.ZERO
  if is_new:c.call("_reset_dynamics")
  for i in int(.6*hz):c.advance(1.,0.,0.,dt)
  for i in int(1.3*hz):c.advance(0.,1.,1.,dt)
  print("REVERSE hz=",hz," speed=",c.speed," yaw=",rad_to_deg(c.rotation)," at=",c.position)
  check(c.speed<0.,"reverse after brake hold %d Hz"%hz)
  if is_new:
   c.call("_configure_hull",Vector2(44,88));check(c.shape.shape is ConvexPolygonShape2D and c.shape.shape.points.size()==8 and is_equal_approx(c.get("wheelbase"),88*.637),"dynamic dimension hook")
   c.call("_configure_hull",Vector2(Car.BODY_WIDTH,Car.BODY_LENGTH))
 if is_new:
  check(rows[0].end.distance_to(rows[1].end)<12.,"30/60 Hz final positions within 12 units")
  check(absf(rows[0].yaw-rows[1].yaw)<6.,"30/60 Hz steering within 6 degrees")
 print("AXLE_PROBE failures=",failures)
 c.queue_free();f.queue_free();await process_frame;quit(1 if failures>0 else 0)
