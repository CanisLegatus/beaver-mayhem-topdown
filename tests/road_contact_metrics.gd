extends SceneTree
const M=preload("res://scripts/transit/road_dynamics.gd")
var good:=0;var bad:=0
func check(ok:bool,what:String)->void:
 if ok:good+=1
 else:bad+=1;printerr("FAIL ",what)
func _initialize()->void:
 var m1:=M.relative_mass(Vector2(50,102));var m2:=M.relative_mass(Vector2(62,142))
 for v:float in [40.,120.,300.]:
  var d:=M.contact_delta(v,m1,m2)
  check(absf(d.x*m1-d.y*m2)<.0001,"conservation")
  check(absf((v-d.x-d.y)+v*M.RESTITUTION)<.0001,"separating after impact")
  check(d.x>d.y and d.x>0. and d.is_finite(),"lighter hull yields more")
  print("CONTACT closing=",v," player_dv=",d.x," other_dv=",d.y)
 check(M.contact_delta(-33.,m1,m2)==Vector2.ZERO,"no impulse while separating")
 var sizes:=Vector2(56,124)
 for angle:float in [0.,.31,1.0,1.57,2.1]:
  var a:=Vector2(35,0);var b:=Vector2.ZERO
  var push:=M.hull_contact(a,0.,sizes,b,angle,sizes)
  check(push.length()>0. and push.is_finite(),"oriented contact")
  var moved:=M.hull_contact(a+push*.501,0.,sizes,b-push*.501,angle,sizes)
  check(moved.length()<.001,"correcting overlap separates hulls")
 check(M.hull_contact(Vector2(500,500),0.,sizes,Vector2.ZERO,1.,sizes)==Vector2.ZERO,"separated")
 print("CONTACT checks=",good+bad," pass=",good," failures=",bad)
 quit(1 if bad else 0)
