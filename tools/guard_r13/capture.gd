extends SceneTree
## Captures from the actual normal guard duty in the standard renderer.
## Fixture controls time and physical camera aim only, not appearance/assets.
const Lab=preload("res://scripts/jobs/guard_shift_lab.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
class Owner extends Node:
 var mode:="jobs"
 var low_quality:=false
 var lab_front:=false
 var separated:Node
var owner:Node
var table:Control
var out:="/tmp/guard-r13-captures"
var group:="interior"
func _initialize()->void:run.call_deferred()
func frame()->void:
 await process_frame;await RenderingServer.frame_post_draw
func settle(n:=6)->void:
 for i in n:await frame()
func at(pos:Vector3,target:Vector3)->void:
 var h=table.head_look;var w=h.walk
 w._reset_motion(pos);w.active=true;w.suspended=false;w._set_outdoor(not w._inside(pos))
 var eye:Vector3=pos+Vector3.UP*w.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 table.camera.transform=pose;h.looking=true;h.wanted=pose;h._angles(pose.basis);table._refresh_watch()
func shot(label:String)->void:
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 await settle(3)
 var im:=root.get_texture().get_image()
 if im.is_empty() or im.save_jpg(out.path_join(label+".jpg"),.94)!=OK:printerr("CAPTURE FAILED ",label);quit(2);return
 print("REAL GAME FRAME ",label," ",im.get_size()," draw calls=",table.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
 table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
func run()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):out=arg.trim_prefix("capture=")
  elif arg.begins_with("group="):group=arg.trim_prefix("group=")
 DirAccess.make_dir_recursive_absolute(out)
 root.content_scale_size=Vector2i(960,540);root.size=Vector2i(1280,720)
 Input.emulate_mouse_from_touch=false
 if RenderingServer.get_current_rendering_method()!="gl_compatibility":printerr("wrong production renderer");quit(3);return
 owner=Owner.new();root.add_child(owner)
 var host:=Control.new();host.size=Vector2(960,540);owner.add_child(host)
 # Choose a deterministic real gameplay forecast with rain during dusk.
 for trial in range(1,10000):
  seed(trial);randi_range(0,9999)
  var weather_seed:=randi_range(1,0x7ffffffe)
  var forecast:=Weather.forecast(weather_seed,960.)
  if forecast.kind=="rain" and forecast.start<90. and forecast.end>435.:
   var flow:=Weather.wind_sample(Weather.wind_for_seed(weather_seed,false),105.)
   if group!="rain" or Vector2(flow.x,flow.y).length()<.83:
    seed(trial);break
 var lab:=Lab.new();owner.add_child(lab);lab.begin(owner,host)
 table=lab.screen.content
 var cutoff:=Time.get_ticks_msec()+180000
 var native_size:=Vector2i(1280,720)
 # Only the hidden warmup uses a reduced size on this software QA runner.
 # Restore native size before taking every real engine screenshot.
 while table.has_meta("guard_warming") and Time.get_ticks_msec()<cutoff:
  table.viewport.size=Vector2i(160,90);await frame()
 if table.has_meta("guard_warming"):printerr("warmup timed out");quit(4);return
 table.viewport.size=native_size
 table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 if group=="yard":
  at(Vector3(-2.55,0.,-7.65),Vector3(0.,1.22,-12.1));await shot("01-front-yard-and-neighborhood")
  at(Vector3(-1.85,0.,-9.2),Vector3(.1,.40,-10.65));await shot("02-sacks-close")
  at(Vector3(.0,0.,.45),Vector3(-4.75,.9,1.8));await shot("03-rear-workshop")
  at(Vector3(-3.25,0.,1.135),Vector3(-5.70,.70,1.135));await shot("04-bicycles-and-tools-close")
  at(Vector3(2.82,0.,-9.10),Vector3(0.,1.95,-4.55));await shot("05-front-facade-attic")
 else:
  at(Vector3(-1.6,.032,-3.18),table.CHECKIN_TARGET);await settle(2)
  if not table.check_in():printerr("real checkin failed");quit(5);return
  table.night.raids=[];table.night.index=0;table.night.radio={}
  table.night.seconds=105. if group=="rain" else 420.;table.yard.observe(table.night,0.);table.weather.observe(table.night.seconds);table._refresh_environment()
  if group=="notice":
   at(Vector3(.58,.0,-2.91),Vector3(-2.24,1.42,-3.45));await shot("13-ladder-and-clear-noticeboard")
   at(Vector3(-.25,.0,-3.40),Vector3(-2.56,1.40,-3.78));await shot("14-clear-noticeboard-close")
  elif group=="interior":
   at(Vector3(-.2,.032,-2.5),Vector3(1.95,.36,-1.75));await shot("06-dog-area-floor")
   at(Vector3(.15,.032,-2.8),Vector3(-2.44,.45,-2.25));await shot("07-utility-floor")
   at(Vector3(-1.60,.032,-1.46),Vector3(.45,1.10,-4.10));await shot("08-cabin-overview")
   at(Vector3(.58,.0,-2.91),Vector3(-2.24,1.42,-3.10));await shot("09-attic-ladder-and-hatch")
  else:
   at(Vector3(-2.55,0.,-7.65),Vector3(.1,1.0,-12.));await shot("10-front-yard-rain")
   at(Vector3(.35,0.,.45),Vector3(-4.75,.9,1.8));await shot("11-back-workshop-rain")
   table.night.seconds=375.;table.yard.observe(table.night,0.);table.weather.observe(table.night.seconds);table._refresh_environment()
   at(Vector3(-2.55,0.,-7.65),Vector3(0.,1.2,-12.));await shot("12-front-yard-night")
 print("GUARD R13 CAPTURES DONE ",group," rain=",table.weather.rain," weather=",table.weather.plan.kind," wind=",Weather.wind_sample(table.weather.wind_profile,table.night.seconds));quit()
