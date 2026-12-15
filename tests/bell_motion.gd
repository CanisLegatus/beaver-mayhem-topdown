extends SceneTree
const Lake=preload("res://scripts/jigota/lake.gd")
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func _check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL motion: ",message)
func _run()->void:
 var lake:=Lake.new();root.add_child(lake)
 lake.set_physics_process(false);lake.set_process(false)
 lake.position=Vector3(10,4,12)
 var prev:=Lake.bell_offset_at(0.0)
 var max_speed:=0.0;var min_x:=INF;var max_x:=-INF;var depth:=0.0;var height:=0.0
 for n in range(1,7680):
  var now:=Lake.bell_offset_at(float(n)/120.0)
  min_x=minf(min_x,now.x);max_x=maxf(max_x,now.x);depth=maxf(depth,absf(now.z));height=maxf(height,absf(now.y))
  max_speed=maxf(max_speed,now.distance_to(prev)*120.0)
  _check(absf(now.x)<Lake.BELL_RANGE_X+.015 and absf(now.z)<Lake.BELL_RANGE_DEPTH+.015 and absf(now.y)<Lake.BELL_RANGE_Y+.015,"bounded motion")
  _check(now.distance_to(prev)<.155,"no abrupt jump across pattern seams")
  prev=now
 _check(max_x-min_x>7.20 and depth>1.75 and height>.52 and max_speed>7.0,"clearly wider, faster multiplanar motion")
 _check(Lake.GATE_WIDTH>11.0 and Lake.GATE_HEIGHT>6.0 and is_instance_valid(lake._bell_bridge),"colossal gate structure mounted")
 print("Bell motion: width %.2f m; depth ±%.2f m; climb ±%.2f m; max speed %.2f m/s."%[max_x-min_x,depth,height,max_speed])
 for t:float in [0.2,2.4,5.51,5.56,6.6,8.2,10.95,12.9,15.4,17.1,18.3,21.99,22.2,27.75,30.2]:
  lake._bell_time=t
  lake._apply_bell_position()
  _check(is_equal_approx(lake._bell_carriage.position.x,lake._bell.position.x) and is_equal_approx(lake._bell_bridge.position.z,lake._bell.position.z),"trolley stays above the physical bell")
  _check(lake.bell_target().is_equal_approx(lake._bell.global_position-Vector3.UP*.56),"visual bell body follows same hit center")
  var origin:=lake.to_global(Vector3(0,1.52,0))
  var power:=.81
  var direction:=lake.ideal_test_direction(origin,power)
  _check(direction.length_squared()>.99,"moving-target replay intercept is solvable")
  var outcome:Array[bool]=[]
  var record:=func(hit:bool):outcome.append(hit)
  lake.attempt_resolved.connect(record)
  _check(lake.throw(origin,direction,power),"release launches original physical projectile")
  for i in 300:
   lake._physics_process(1.0/60.0)
   if not outcome.is_empty():break
  _check(outcome==[true],"charged throw physically hits moving bell")
  lake.attempt_resolved.disconnect(record)
  await process_frame
 lake.queue_free();await process_frame
 print("Moving lake bell: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
