extends "res://tests/guard_free_look.gd"
const Weather=preload("res://scripts/jobs/guard_weather.gd")
func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):pictures=a.trim_prefix("capture=")
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 # Repeatable fixture camera at the real front-yard walk path, production
 # scene and production shaders. This is not a recorded player walk.
 table.set_process(false)
 table.weather.plan={"kind":"clear","start":0.0,"end":0.0,"strikes":[]}
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 var eye:=Vector3(1.95,1.56,-6.75)
 for row:Array in [["sunset",.1,Vector3(-.84,.12,-.54)],["dusk",50.,Vector3(-.8,.33,-.55)],
  ["night",310.,Vector3(-.4,.65,-.48)],["dawn",455.,Vector3(.78,.14,-.64)],["sunrise",493.,Vector3(.78,.075,-.64)],["morning",650.,Vector3(.7,.19,-.4)]]:
  table.night.seconds=row[1];table.quiet_paint=0.;table._process(0.)
  table.camera.look_at_from_position(eye,eye+row[2])
  await _capture(row[0])
 # Precise ephemeris directions at fixed physical times; sky-body diagnostic
 # viewpoint above the rooftops is labeled separately in the evidence.
 for row:Array in [["toward-setting-sun",.1,false],["toward-rising-sun",495.,false],["toward-moon",276.,true]]:
  table.night.seconds=row[1];table.quiet_paint=0.;table._process(0.)
  var sight:Vector3=table.sky.lunar_vector if row[2] else table.sky.solar_vector
  var roof_probe:=Vector3(1.95,19.,-6.75)
  table.camera.fov=27. if row[2] else 56.
  table.camera.look_at_from_position(roof_probe,roof_probe+sight)
  await _capture(row[0])
 table.camera.fov=56.
 # Four compass bearings to exercise the exact former vertical seam.
 table.night.seconds=42.;table.quiet_paint=0.;table._process(0.)
 for i in range(4):
  var bearing:=i*PI*.5
  table.camera.look_at_from_position(eye,eye+Vector3(sin(bearing),.14,-cos(bearing)))
  await _capture("dusk-%d"%i)
 var seed_value:=1
 while Weather.forecast(seed_value).kind!="storm":seed_value+=1
 table.weather.queue_free()
 var storm=Weather.new();table.yard.add_child(storm)
 var fixture:Dictionary=table.night.duplicate();fixture.seed=seed_value
 storm.setup(fixture,true);table.weather=storm
 var strike:float=storm.plan.strikes[0]
 table.camera.look_at_from_position(eye,eye+Vector3(-.42,.19,-.8))
 table.night.seconds=strike-1.;table.quiet_paint=0.;table._process(0.)
 await _capture("rain")
 table.night.seconds=strike+.006;table.quiet_paint=0.;table._process(0.)
 check(storm.flash>.2,"sampled real flash from production storm data")
 await _capture("lightning")
 quit(0)

func _capture(label:String)->void:
 table.sky.refresh_clouds_now()
 await process_frame
 await RenderingServer.frame_post_draw
 await frame(label)
 var v:SubViewport=table.viewport
 print("SKY_FRAME ",label," solar=",table.sky.solar_elevation," lunar=",table.sky.lunar_elevation,
  " rain=",table.weather.rain," flash=",table.weather.flash," draws=",
  v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
  " triangles=",v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
