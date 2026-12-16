extends SceneTree
## Fast geometric regression test for exactly opposite road/berth headings.
## Use transport_route_benchmark.gd for the actual six-stop driven route.
const Bus=preload("res://scripts/transit/bus_service.gd")
var checks:=0
var failures:=0

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,message:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL bus berth heading: ",message)

func _run()->void:
 for reverse:bool in [false,true]:
  var curve:=Curve2D.new()
  curve.bake_interval=4.
  for j in 41:
   var i:=40-j if reverse else j
   curve.add_point(Vector2(i*11.,.25*sin(i*2.13)))
  var length:=curve.get_baked_length()
  var berth:=Vector2.RIGHT if reverse else Vector2.LEFT
  for depart:bool in [false,true]:
   var guide:=Bus._berth_guide(curve,length,berth,160.,depart)
   var saved:=NAN
   var saved_old:=NAN
   var peak:=0.
   var peak_old:=0.
   for i in 321:
    var t:=float(i)/320.
    var at:=160.*t if depart else length-160.*t
    var tangent:=Bus._tangent(curve,length,at,berth)
    var w:=smoothstep(0.,1.,t)
    var actual:=Bus._guide_yaw(guide,t,w,berth)
    var prior_alg:=lerp_angle(berth.angle(),tangent.angle(),w)
    if not is_nan(saved):
     peak=maxf(peak,absf(angle_difference(saved,actual)))
     peak_old=maxf(peak_old,absf(angle_difference(saved_old,prior_alg)))
    saved=actual;saved_old=prior_alg
    if i==0:_check(absf(angle_difference(berth.angle(),actual))<.0001,"same exact parked heading")
    elif i==320:_check(absf(angle_difference(tangent.angle(),actual))<.0001,"matches road heading at transition boundary")
   _check(peak_old>1.1 and peak<.045,"unwrap at antipode in both physical directions; old %.3f rad, new %.3f rad"%[peak_old,peak])
   print("Bus berth reverse=",reverse," departure=",depart,": peak old=",snappedf(peak_old,.001)," new=",snappedf(peak,.001))
 print("Bus berth heading: ",checks," checks, ",failures," failures")
 quit(0 if failures==0 else 1)
