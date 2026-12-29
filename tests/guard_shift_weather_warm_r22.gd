extends SceneTree
# Drive the actual game entry and select an existing seeded shift containing
# both forecast storm weather and the heavy infestation. Inspect the real
# mounted rendering state during the opaque loading veil and after it clears.
const Warm=preload("res://scripts/jobs/guard_shift_warm.gd")
const Game=preload("res://scripts/game.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
const Animals=preload("res://scripts/jobs/guard_raccoon_state.gd")
var failures:=0
var checks:=0

func _initialize()->void:_test.call_deferred()

func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",msg)

func click(b:Button)->void:
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.button_index=MOUSE_BUTTON_LEFT;event.position=b.get_global_rect().get_center();event.pressed=pressed
  root.push_input(event,true);await process_frame
 await process_frame

func _wait_loading(t:Control)->void:
 var deadline:=Time.get_ticks_msec()+150000
 while t.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:await process_frame

func _test()->void:
 root.size=Vector2i(960,540)
 var g:=Game.new();root.add_child(g);await process_frame
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 await click(g.view.panel.get_node("GuardShiftLab"))
 var board=g.view.guard_lab
 await _wait_loading(board.screen.content)
 var seed_value:=1
 while Weather.forecast(seed_value).kind!="storm" or Animals.seed_state(seed_value).count<9:seed_value+=1
 board.contract.shift.night=Watch.create_shift(0,seed_value).night
 board.screen.shift()
 var t:Control=board.screen.content
 var w=t.weather
 var animals=t.raccoons
 check(w.plan.kind=="storm" and animals.actors.size()>8,"real heavy-storm seed")
 var original:Dictionary=t.night.duplicate(true)
 var orig_weather:Dictionary={"rain":w.rain,"flash":w.flash,"rumble":w.rumble,"last_motion":w.last_motion_sample,"sample":w.visual_sample}
 var orig_params:Array=[w.rain_mat.get_shader_parameter("rain_amount"),w.wet_mat.get_shader_parameter("wetness"),w.splash_mat.get_shader_parameter("rain_amount"),w.lightning.light_energy]
 var orig_sky:Array=[t.sky.cloud_cover,t.sky.formation,t.sky.gradient.get_shader_parameter("strike_flash")]
 var original_grid:Dictionary=t.power_grid.state.duplicate(true)
 var orig_actor:Array=[animals.actors[0].node.transform,animals.actors[0].helmet.visible,animals.actors[8].node.transform]
 if DisplayServer.get_name()=="headless":
  var warm:=Warm.new();t.add_child(warm);warm.start(t,true)
 var weather_frames:=0
 var blackout_rain_frames:=0
 var blackout_flash_frames:=0
 var wet_tail_frames:=0
 var animal_frames:=0
 var team_frames:=0
 var deadline:=Time.get_ticks_msec()+150000
 while t.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:
  await process_frame
  if not t.has_meta("guard_warming"):break
  check(t.night.seconds==original.seconds,"loading clock frozen")
  check(animals.state==original.raccoons,"no infestation progressed")
  check(animals.fight_audio_count==0 and animals.pressure_audio_count==0,"no animal audio events")
  if w.drops.visible and w.wet.visible and w.splash.visible and w.lightning.visible:
   weather_frames+=1
   check(float(w.rain_mat.get_shader_parameter("rain_amount"))>.5 and float(w.wet_mat.get_shader_parameter("wetness"))>.5 and float(w.splash_mat.get_shader_parameter("rain_amount"))>.5,"real nonzero visible weather shader samples")
   check(w.lightning.light_energy>0.,"storm light submits")
   check(t.sky.cloud_cover>.5 and t.sky.formation==3.,"authentic storm cloud atlas requested")
  if t.power_grid.mask()==0 and w.drops.visible and w.splash.visible and w.wet.visible:
   if not w.lightning.visible and float(w.rain_mat.get_shader_parameter("rain_amount"))>.5:blackout_rain_frames+=1
   elif w.lightning.visible and float(w.rain_mat.get_shader_parameter("flash"))>.5:blackout_flash_frames+=1
  if t.power_grid.mask()==0 and w.wet.visible and not w.drops.visible and not w.splash.visible and float(w.wet_mat.get_shader_parameter("wetness"))>.5:wet_tail_frames+=1
  if animals.fight.visible:
   animal_frames+=1
   check(float(animals.fight.puffs[0].material_override.get_shader_parameter("opacity"))>.5 and float(animals.fight.sparkles[0].material_override.get_shader_parameter("opacity"))>.5,"dust and spark actual visible materials")
  if animals.team.effects[0].sprite.visible:
   team_frames+=1
   check(animals.team.effects[0].sprite.texture==animals.team.flash_texture and animals.team.effects[1].sprite.texture==animals.team.smoke_texture,"both effect textures submitted")
 check(weather_frames>=2 and animal_frames>=1 and team_frames>=1,"weather and incident passes actually completed")
 check(not t.has_meta("guard_warming"),"loading completes")
 check(blackout_rain_frames>=2 and blackout_flash_frames>=1 and wet_tail_frames>=1,"blackout rain, first flash and wet tail actually submitted")
 check(t.power_grid.state==original_grid,"real breaker state restored after weather variants")
 check(not w.drops.visible and not w.wet.visible and not w.splash.visible and not w.lightning.visible,"dry forecast restored")
 check([w.rain_mat.get_shader_parameter("rain_amount"),w.wet_mat.get_shader_parameter("wetness"),w.splash_mat.get_shader_parameter("rain_amount"),w.lightning.light_energy]==orig_params,"weather uniforms restored")
 check({"rain":w.rain,"flash":w.flash,"rumble":w.rumble,"last_motion":w.last_motion_sample,"sample":w.visual_sample}==orig_weather,"weather simulation untouched")
 check([animals.actors[0].node.transform,animals.actors[0].helmet.visible,animals.actors[8].node.transform]==orig_actor,"actual animal visual states restored")
 check([t.sky.cloud_cover,t.sky.formation,t.sky.gradient.get_shader_parameter("strike_flash")]==orig_sky,"actual sky state restored")
 check(not animals.fight.visible and not animals.team.effects[0].sprite.visible and animals.team.effects[0].sprite.texture==animals.team.smoke_texture,"incident visual states restored")
 print("WEATHER WARM blackout rain=",blackout_rain_frames," blackout flash=",blackout_flash_frames," wet tail=",wet_tail_frames)
 print("WEATHER WARM passes=",weather_frames," animal=",animal_frames," service=",team_frames," seed=",seed_value)
 g.queue_free();await process_frame;await process_frame
 print("GUARD WEATHER WARM R22: ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
