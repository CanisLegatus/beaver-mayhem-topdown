extends SceneTree
const Weather=preload("res://scripts/jobs/guard_weather.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL RAIN ",what)

func _initialize()->void:run.call_deferred()
func run()->void:
 var calm:=0;var windy:=0;var calm_angle:=0.;var windy_angle:=0.;var headings:Dictionary={}
 for seed_ in range(1,151):
  var f:=Weather.forecast(seed_)
  if f.kind=="clear":continue
  var p:=Weather.wind_for_seed(seed_,f.kind=="storm")
  check(p==Weather.wind_for_seed(seed_,f.kind=="storm"),"stable local wind")
  var t:float=f.start+32.
  var s:=Weather.wind_sample(p,t)
  var a:=Weather.wind_sample(p,t-.005)
  var b:=Weather.wind_sample(p,t+.005)
  var v:=Vector2(s.x,s.y)
  var derivative:=(Vector2(b.z,b.w)-Vector2(a.z,a.w))/.01
  check(v.distance_to(derivative)<.12,"integrated displacement changes at velocity")
  var speed:=Weather.terminal_speed(Weather.drop_diameter(.5))
  var angle:=rad_to_deg(atan2(v.length(),speed))
  if angle<3. and calm==0:calm=seed_;calm_angle=angle
  if angle>35. and windy==0:windy=seed_;windy_angle=angle
  headings[int(floor(rad_to_deg(v.angle())/45.))]=true
  check(Vector2(a.x,a.y).distance_to(Vector2(b.x,b.y))<.035,"gusts smooth")
 check(calm>0 and windy>0 and headings.size()>=7,"near vertical calm, strong wind, diverse directions")
 check(Weather.terminal_speed(1.25)>4.7 and Weather.terminal_speed(4.8)>9.0 and Weather.terminal_speed(4.8)<9.2,"resolved terminal fall speed range from Atlas")
 var n:={"seed":windy,"seconds":0.}
 var w=Weather.new();root.add_child(w);w.setup(n,true,true)
 var time:float=w.plan.start+32.;n.seconds=time;w.observe(time)
 check(w.drops.visible and w.drops.multimesh.instance_count==520 and w.drops.multimesh.mesh.size==Vector2(.008,1.),"actual spatial multimesh count/short narrowed exposure geometry")
 var expected:=Weather.wind_sample(w.wind_profile,time)
 check(w.rain_mat.get_shader_parameter("wind_velocity").is_equal_approx(Vector2(expected.x,expected.y)) and w.rain_mat.get_shader_parameter("wind_displacement").is_equal_approx(Vector2(expected.z,expected.w)),"actual shader wind and displacement")
 n.seconds=time+.060
 w._process(.060)
 check(is_equal_approx(float(w.rain_mat.get_shader_parameter("watch_seconds")),float(n.seconds)),"motion follows quarry clock between exposure updates")
 w.observe(time+32.)
 w._process(.016)
 check(is_equal_approx(float(w.rain_mat.get_shader_parameter("watch_seconds")),time+32.),"prewarm snapshot unchanged despite active clock")
 print("RAIN_MOTION ",checks-failures,"/",checks," calm seed=",calm," angle=",calm_angle," windy seed=",windy," angle=",windy_angle," visible drop speeds ",Weather.terminal_speed(1.25),"–",Weather.terminal_speed(4.8))
 w.queue_free();await process_frame
 quit(1 if failures>0 else 0)
