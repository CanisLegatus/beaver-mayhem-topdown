extends "res://tests/guard_free_look.gd"
const Weather=preload("res://scripts/jobs/guard_weather.gd")
var eye:=Vector3(1.95,1.56,-6.75)
var look:=Vector3(-.72,.24,-.58).normalized()
var with_film:=false

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):pictures=a.trim_prefix("capture=")
  if a=="film":with_film=true
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 table.set_process(false)
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 table.weather.plan={"kind":"clear","start":0.0,"end":0.0,"strikes":[]}
 print("SKY_ACCEPT_START ",Engine.get_process_frames())
 var fixed_seed:=14.
 for row:Array in [["01-clear",650.,0.,0.],["02-scattered",650.,1.,0.],["03-overcast",650.,2.,.40],
  ["04-sunrise",506.,1.,0.],["05-sunset",1.,1.,0.],["06-astronomical-twilight",187.,0.,0.],["07-starry-night",278.,0.,0.]]:
  _set_fixture(row[1],row[2],row[3],0.,fixed_seed,true)
  await _capture(row[0])
 # A separate diagnostic exposure towards actual bodies above the city;
 # same eye/view direction for all weather cases above and below.
 _set_fixture(.15,1.,0.,0.,fixed_seed,true)
 table.camera.look_at_from_position(Vector3(eye.x,19.,eye.z),Vector3(eye.x,19.,eye.z)+table.sky.solar_vector)
 await _capture("10-setting-sun-direction")
 _set_fixture(497.,1.,0.,0.,fixed_seed,true)
 table.camera.look_at_from_position(Vector3(eye.x,19.,eye.z),Vector3(eye.x,19.,eye.z)+table.sky.solar_vector)
 await _capture("11-rising-sun-direction")
 _set_fixture(276.,0.,0.,0.,fixed_seed,true)
 table.camera.fov=27.
 table.camera.look_at_from_position(Vector3(eye.x,19.,eye.z),Vector3(eye.x,19.,eye.z)+table.sky.lunar_vector)
 await _capture("12-moon-angle-test")
 table.camera.fov=56.
 # Choose a genuine production forecast with a strike near the end of the watch,
 # so rain between the same buildings can be assessed in brighter conditions.
 var seed_value:=1
 var strike:=-1.
 while strike<0. and seed_value<10000:
  var plan:=Weather.forecast(seed_value)
  for hit:float in plan.strikes:
   if hit>565. and hit<620.:strike=hit;break
  if strike<0.:seed_value+=1
 check(strike>0.,"native fixture found reproducible late-watch strike")
 table.weather.queue_free()
 var storm=Weather.new();table.yard.add_child(storm)
 var fixture:Dictionary=table.night.duplicate();fixture.seed=seed_value
 storm.setup(fixture,true);table.weather=storm
 _set_fixture(strike-1.,3.,1.,0.,fixed_seed,true)
 await _capture("08-heavy-rain")
 _set_fixture(strike+.007,3.,1.,storm.snapshot(storm.plan,strike+.007).z,fixed_seed,true)
 await _capture("09-lightning")
 var regular_look:=look
 look=Vector3(-.2,.52,-.88).normalized()
 table.camera.fov=75.
 _set_fixture(strike+.014,3.,1.,storm.snapshot(storm.plan,strike+.014).z,fixed_seed,true)
 await _capture("13-lightning-wide")
 look=Vector3(-.64,-.39,-.66).normalized()
 table.camera.fov=58.
 _set_fixture(strike-1.,3.,1.,0.,fixed_seed,true)
 await _capture("14-wet-paving")
 look=regular_look
 table.camera.fov=56.
 _set_fixture(strike+.007,3.,1.,storm.snapshot(storm.plan,strike+.007).z,fixed_seed,true)
 check(table.sky.direct_transmittance(2.,.4)<.08 and table.sky.direct_transmittance(0.,0.)>.99,"strong overcast removes direct solar beam")
 check(storm.flash>.2 and storm.splash.visible and storm.wet.visible,"from real storm: cloud flash, wet patches and splash batch")
 check(storm.snapshot(storm.plan,strike+.111).z>.3,"secondary return stroke")
 check(storm.snapshot(storm.plan,strike+.214).z>.15,"tertiary return stroke")
 if with_film:
  storm.plan={"kind":"clear","start":0.0,"end":0.0,"strikes":[]}
  print("SKY_FILM_START ",Engine.get_process_frames())
  for i in range(168):
   var t:=float(i)/167.*719.
   var yaw:=lerpf(-1.04,.89,float(i)/167.)
   look=Vector3(sin(yaw),.24,-cos(yaw)).normalized()
   _set_fixture(t,(1.-smoothstep(27.,48.,float(i)))+smoothstep(100.,128.,float(i)),0.,0.,fixed_seed,i==0)
   await process_frame
  storm.plan=Weather.forecast(seed_value)
  print("SKY_FILM_STORM ",Engine.get_process_frames())
  for i in range(48):
   var t:=strike+(i-24)/12.
   var fade:=smoothstep(0.,12.,float(i))
   _set_fixture(t,lerpf(2.,3.,fade),storm.snapshot(storm.plan,t).x,storm.snapshot(storm.plan,t).z,fixed_seed,i==0)
   await process_frame
  print("SKY_FILM_END ",Engine.get_process_frames())
 print("ATMOSPHERE_ACCEPT ",checks-failure,"/",checks)
 quit(0 if failure==0 else 1)

func _set_fixture(seconds:float,formation:float,cover:float,flash:float,seed_value:float,force:bool)->void:
 table.night.seconds=seconds;table.quiet_paint=0.;table._process(0.)
 table.sky.apply_cloud_cover(cover,flash,formation,seed_value)
 table._apply_sky_exposure(table.yard.darkness(seconds),cover,formation,not table.yard.power_available)
 if force:table.sky.refresh_clouds_now()
 table.camera.look_at_from_position(eye,eye+look)

func _capture(label:String)->void:
 await process_frame
 if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
 await frame(label)
 var v:SubViewport=table.viewport
 print("SKY_ACCEPT ",label," solar=",table.sky.solar_elevation," lunar=",table.sky.lunar_elevation,
  " rain=",table.weather.rain," flash=",table.weather.flash," draws=",
  v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
  " triangles=",v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
