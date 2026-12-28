extends SceneTree
# Real GuardShiftLab, same 1280x720 in both modes. Headless never pretends to
# measure GPU. Local GL software renderer numbers are intentionally labelled.
const Lab=preload("res://scripts/jobs/guard_shift_lab.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
const Budget=preload("res://scripts/jobs/guard_render_budget.gd")
class Owner extends Node:
 var mode:="jobs"
 var low_quality:=false
 var lab_front:=false
 var separated:Node
var table:Control
var host_owner:Node
var out:="/tmp/r14-perf"
func _initialize()->void:run.call_deferred()
func frame()->void:
 await process_frame;await RenderingServer.frame_post_draw
func settle(n:int)->void:
 for i in n:await frame()
func at(pos:Vector3,target:Vector3)->void:
 var h=table.head_look;var w=h.walk
 w._reset_motion(pos);w.active=true;w.suspended=false;w._set_outdoor(not w._inside(pos))
 var eye:=pos+Vector3.UP*float(w.EYE_HEIGHT)
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 table.camera.transform=pose;h.looking=true;h.wanted=pose;h._angles(pose.basis)
 table._refresh_watch()
 if is_instance_valid(w.site):w.site.sync_district_visibility()
func sample(label:String,count:int=3)->void:
 # Software timing at a reduced **test-only** extent. Native screenshots are
 # taken separately, and the production scene's output resolution is untouched.
 var prior:Vector2i=table.viewport.size
 table.viewport.size=Vector2i(640,360)
 await frame()
 var samples:Array[float]=[]
 for i in count:
  table.sky._queue_cloud(table.sky.clock_seconds+.11*float(i+1))
  var start:=Time.get_ticks_usec()
  await frame()
  samples.append(float(Time.get_ticks_usec()-start)/1000.)
 samples.sort()
 print("R14_SOFTWARE_SAMPLE ",label," med_ms=",samples[count/2]," max_ms=",samples.back()," test_extent=",table.viewport.size)
 table.viewport.size=prior
func picture(label:String)->void:
 table.viewport.size=Vector2i(1280,720)
 await settle(2)
 var im:=root.get_texture().get_image()
 if im.get_size()!=Vector2i(1280,720) or im.save_jpg(out.path_join(label+".jpg"),.95)!=OK:
  printerr("capture failed ",label," ",im.get_size());quit(2)
 print("R14_NATIVE ",label," draw_calls=",table.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," tris=",table.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
func weather(seconds:float,formation:float,cover:float)->void:
 table.night.seconds=seconds
 table.sky.update_sky(seconds,960.)
 table.sky.apply_cloud_cover(cover,0.,formation,14.)
 table._apply_sky_exposure(table.yard.darkness(seconds),cover,formation,false)
 table.sky.refresh_clouds_now()
func run()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):out=arg.trim_prefix("capture=")
 if DisplayServer.get_name()=="headless":printerr("Need actual renderer");quit(2);return
 Engine.max_fps=0
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 DirAccess.make_dir_recursive_absolute(out)
 root.content_scale_size=Vector2i(960,540);root.size=Vector2i(1280,720)
 host_owner=Owner.new();root.add_child(host_owner)
 var host:=Control.new();host.size=Vector2(960,540);host_owner.add_child(host)
 seed(1234)
 var lab:=Lab.new();host_owner.add_child(lab);lab.begin(host_owner,host)
 table=lab.screen.content
 var deadline:=Time.get_ticks_msec()+180000
 while table.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:
  table.viewport.size=Vector2i(160,90);await frame()
 if table.has_meta("guard_warming"):printerr("warmup timed out");quit(3);return
 table.set_process(false)
 table.viewport.size=Vector2i(1280,720)
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 table.weather.plan={"kind":"clear","start":0.0,"end":0.0,"strikes":[]}
 table.weather.observe(0.)
 print("R14_PROFILE lite=",table.sky.lightweight_clouds," native=",table.viewport.size," renderer=",RenderingServer.get_current_rendering_method()," occlusion=",table.viewport.use_occlusion_culling)
 for row:Array in [["day",830.,1.,0.],["overcast",830.,2.,.4],["sunset",16.,1.,0.],["night",450.,1.,0.]]:
  at(Vector3(1.95,0.,-6.75),Vector3(-3.8,5.1,-13.8))
  weather(row[1],row[2],row[3]);await picture(row[0])
  if row[0] in ["day","overcast"]:await sample(row[0])
 # A/B culling from actual room and actual yard, identical camera, geometry.
 for row:Array in [["inside",Vector3(.58,.032,-2.91),Vector3(-2.20,1.42,-3.1)],["yard",Vector3(2.82,0.,-9.10),Vector3(0.,1.95,-4.55)]]:
  weather(830.,1.,0.);at(row[1],row[2])
  table.viewport.use_occlusion_culling=false;await picture(row[0]+"-no-occlusion")
  table.viewport.use_occlusion_culling=true;await picture(row[0]+"-occlusion")
 print("R14_PERF_DONE");quit()
