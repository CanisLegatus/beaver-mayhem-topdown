extends SceneTree
const PowerFixture=preload("res://tests/guard_power_fixture.gd")

const Rule=preload("res://scripts/jobs/freecell.gd")
const Guard=preload("res://scripts/jobs/freecell_table.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
var total:=0
var failed:=0
var capture:=""
var baseline:=false

func _initialize()->void:_run.call_deferred()

func _ck(ok:bool,what:String)->void:
 total+=1
 if not ok:
  failed+=1
  printerr("FAIL: ",what)
 else:print("PASS: ",what)

func _frame(t,label:String,seconds:float)->void:
 t.night.seconds=seconds
 t._process(.11)
 await process_frame
 await process_frame
 if not capture.is_empty() and DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image()
  _ck(img.save_png(capture.path_join(label+".png"))==OK,"native frame "+label)
  var yard_image:Image=t.viewport.get_texture().get_image()
  _ck(yard_image.save_png(capture.path_join(label+"-viewport.png"))==OK,"3D viewport "+label)

func _run()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=")
  if arg=="baseline":baseline=true
 var s:=Rule.create(99);s.night=Night.create(99)
 var t:=Guard.new()
 t.setup(s,func(_action):pass,true)
 root.add_child(t)
 await process_frame
 t.set_process(false)
 PowerFixture.all_on(t)
 t._set_view(true,false)
 var duration:float=Night.DURATION
 await _frame(t,"evening",0.)
 _ck(t.sky.solar_elevation>7.0 and t.ambient.environment.ambient_light_energy>.60,"true summer evening is still day at 20:00")
 await _frame(t,"sunset",duration*75./780.)
 # At civil sunset direct surface irradiance is small; the still-bright
 # sky provides the natural fill. Do not equate daylight with a noon lamp.
 _ck(t.ambient.environment.ambient_light_energy>.60 and t.sunlight.light_energy<.15 and absf(t.sky.solar_elevation)<1.50,"setting sun gives diffuse daylight without artificial overhead direct beam")
 await _frame(t,"night-powered",duration*.46)
 if baseline:
  quit(failed)
  return
 _ck(t.ambient.environment.ambient_light_energy<.030 and t.sunlight.light_energy<.055,"night no longer has bright global illumination")
 _ck(t.yard.yard_spots.size()==2 and t.yard.yard_spots.all(func(l):return l.visible and l.light_energy>0. and not l.shadow_enabled),"two localized no-shadow spotlights plus original lamp")
 _ck(t.yard.lamp.visible and t.yard.lamp.light_energy>1.3 and t.shed_light.light_energy>1.0,"yard and booth lit on power")
 t.set_guard_power_available(false)
 t._apply_booth_light()
 await _frame(t,"night-blackout",duration*.46)
 _ck(t.ambient.environment.ambient_light_energy<.009 and t.sunlight.light_energy<.024,"blackout has only faint natural night fill")
 _ck(t.yard.yard_spots.all(func(l):return not l.visible and is_zero_approx(l.light_energy)) and not t.yard.lamp.visible,"all 3 exterior lamps off")
 _ck(is_zero_approx(t.yard.lamp_glass.emission_energy_multiplier) and not t.yard.road_spill.visible and not t.yard.headlamp_air.visible,"fixtures and overlays do not keep glowing")
 _ck(is_zero_approx(t.shed_light.light_energy) and not t.cozy.fill.visible and not t.cozy.dog_light.source.visible,"booth lamp, bounce and dog fill off")
 _ck(not t.alarm_face.visible,"electric clock display off")
 _ck(float(t.cozy.glass.get_shader_parameter("blackout"))>.98,"glass glare off")
 t._set_view(false,false)
 await _frame(t,"booth-blackout",duration*.46)
 t.set_guard_power_available(true)
 _ck(not t.yard.lamp.visible and not t.cozy.fill.visible,"mains repair leaves individual lighting off")
 PowerFixture.all_on(t)
 t._apply_booth_light()
 await _frame(t,"booth-restored",duration*.46)
 _ck(t.yard.lamp.visible and t.yard.yard_spots.all(func(l):return l.visible) and t.cozy.fill.visible and t.shed_light.light_energy>1.0,"manual lighting restores promptly")
 t._set_view(true,false)
 await _frame(t,"morning",duration*.98)
 _ck(t.ambient.environment.ambient_light_energy>.56 and t.sunlight.light_energy>.74,"morning restores natural lighting")
 print("DARK YARD ",total-failed,"/",total)
 t.queue_free()
 await process_frame
 quit(failed)
