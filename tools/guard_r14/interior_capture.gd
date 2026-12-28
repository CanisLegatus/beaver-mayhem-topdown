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
var out:="/tmp/guard-r14-interior-captures"
var group:="rear"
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
 # Real native screenshots, same cabin and first-person camera as player.
 at(Vector3(0.,.032,-3.9),Vector3(0.,1.43,-.95));await shot("01-rear-wall");
 at(Vector3(.35,.032,-2.16),Vector3(-1.4,1.51,-.95));await shot("02-coat-safety-poster")
 at(Vector3(.18,.032,-2.46),Vector3(1.55,1.51,-.95));await shot("03-calendar-file-rack")
 at(Vector3(-1.51,.032,-2.36),Vector3(-2.39,.91,-2.44));await shot("04-labelled-hardware-jars-switch")
 at(Vector3(-1.81,.032,-2.79),Vector3(-2.59,1.10,-2.66));await shot("05-switch-close")
 print("GUARD R14 INTERIOR CAPTURES DONE");quit()
