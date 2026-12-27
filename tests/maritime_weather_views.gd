extends SceneTree
const Lab=preload("res://scripts/jobs/maritime/lab.gd")
var folder:=""
func _initialize()->void:_test.call_deferred()
func snap(id:String)->void:
 for i in 3:await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(folder.path_join(id+".jpg"),.94)
func _test()->void:
 folder=OS.get_cmdline_user_args()[0]
 var l:=Lab.new();root.add_child(l);l.begin(null,null);l.set_physics_process(false)
 # Explicit weather QA fixture establishes offshore starting location only;
 # player controls, wave, instruments and rendering remain actual systems.
 l.voyage.depart();l.voyage.p=Vector2(35.,240.);l.voyage.elapsed=45.
 l.voyage.throttle=.50
 for i in 100:l.voyage.advance(.05)
 l.walker=Vector3(-.26,0.,-2.52);l.helm=true;l.pitch=-.12
 l.weather_mode=0;l._weather(.16);l._render();l._ui()
 await snap("01-calm-live-bridge")
 l._instrument("chart");await snap("02-true-chart")
 l._instrument("sonar");await snap("03-sonar-depth-profile")
 l._instrument("hide");l.weather_mode=2
 l._weather(.16)
 for i in 390:l.voyage.advance(.05)
 l._render();l._ui();await snap("04-storm-live-bridge")
 l.voyage.sea_target=.2;l.weather_mode=0;l._weather(.16)
 l.voyage.throttle=0.;l.helm=false;l.yaw=PI;l.pitch=-.30;l.walker=Vector3(-.36,0.,.68)
 for i in 480:l.voyage.advance(.05)
 if not l.voyage.set_pot():push_error("fixture failed to reach legal operation")
 var target:Vector2=l.voyage.pots[0].position
 for i in 620:l.voyage.advance(.05)
 # Real steering/throttle exercises return to the recorded buoy after drift.
 for i in 2400:
  var delta:Vector2=target-l.voyage.p
  var error:=wrapf(atan2(delta.x,delta.y)-l.voyage.heading,-PI,PI)
  if delta.length()<8.7:
   l.voyage.throttle=0.;l.voyage.rudder=0.
   if absf(l.voyage.speed)<1.17:break
  else:
   l.voyage.throttle=.35 if absf(error)<.55 else .52
   l.voyage.rudder=clampf(2.4*error,-1.,1.)
  l.voyage.advance(.05)
 if not l.voyage.start_haul():push_error("actual boat could not return close to buoy")
 print("WINCH EVIDENCE distance=",l.voyage.p.distance_to(target)," speed=",l.voyage.speed," state=",l.voyage.work_id)
 for i in 63:l.voyage.advance(.05)
 l._render();l._ui();await snap("05-pot-on-winch")
 for i in 26:l.voyage.advance(.05)
 l.walker=Vector3(-.48,0.,2.21);l.yaw=1.98;l.pitch=-.60
 l._render();l._ui();await snap("06-actual-catch")
 l.audio.stop_all();l.queue_free();await create_timer(.11).timeout;quit()
