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
var out:="/tmp/guard-r11-captures"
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
 for trial in range(1,1000):
  seed(trial);randi_range(0,9999)
  var weather_seed:=randi_range(1,0x7ffffffe)
  var forecast:=Weather.forecast(weather_seed,960.)
  if forecast.kind=="rain" and forecast.start<90. and forecast.end>435.:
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
  await shot("01-street-arrival")
  at(Vector3(4.0,0.,-9.2),Vector3(0.,1.62,-2.62));await shot("02-front-exterior")
  at(Vector3(3.12,0.,-6.75),Vector3(-1.,1.,-11.));await shot("03-front-yard-bags")
  at(Vector3(3.15,0.,.51),Vector3(-.25,1.35,-1.2));await shot("04-rear-exterior")
  at(Vector3(.5,0.,.15),Vector3(3.0,.6,3.8));await shot("05-back-service-yard")
 else:
  at(Vector3(-1.6,.032,-3.18),table.CHECKIN_TARGET);await settle(2)
  if not table.check_in():printerr("real checkin failed");quit(5);return
  table.night.raids=[];table.night.index=0;table.night.radio={}
  table.night.seconds=105. if group=="rain" else 420.;table._refresh_environment()
  if group=="interior":
   at(Vector3(0,.032,-1.18),Vector3(0,.9,-4.10));await shot("06-night-cabin-overview")
   at(Vector3(.2,.032,-2.25),Vector3(2.1,1.12,-4.15));await shot("07-tea-corner")
   at(Vector3(-.2,.032,-2.5),Vector3(1.95,.64,-1.75));await shot("08-dog-room")
   at(Vector3(.15,.032,-2.8),Vector3(-2.44,1.0,-2.25));await shot("09-utility-wall")
   table.set_guard_power_available(false);table._refresh_environment();at(Vector3(0,.032,-1.18),Vector3(0,.9,-4.10));await shot("10-blackout")
  else:
   at(Vector3(3.12,0.,-6.75),Vector3(-.4,.85,-12.));await shot("11-front-yard-rain")
   at(Vector3(.5,0.,.15),Vector3(3.0,.6,3.8));await shot("12-back-yard-rain")
   at(Vector3(0,.032,-2.8),Vector3(0,.86,-4.05));await shot("13-desk-and-front-window")
 print("GUARD R11 CAPTURES DONE ",group," rain=",table.weather.rain," weather=",table.weather.plan.kind);quit()
