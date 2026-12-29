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
 var rear=t.supply.props.rear_extensions
 var rear_before:bool=rear.visible
 var rear_restore_frames:=0
 var powered_wet:=0
 var powered_wet_tail:=0
 var wet_beam:=0
 var wet_mixed_beam:=0
 var wet_storm_beam:=0
 var wet_tail_beam:=0
 var indoor_incident:=0
 var battery_frames:=0
 var battery=t.supply.props.shelves.get("battery")
 var battery_before:Array=[]
 if is_instance_valid(battery):
  for cell:Node3D in battery.get_children():battery_before.append(cell.visible)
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
  var loader=t.get_node_or_null("GuardShiftLoading")
  if is_instance_valid(loader) and loader.note.text=="Подготовка Жучки":
   rear_restore_frames+=1
   check(rear.visible==rear_before,"rear district restored before live processing")
  if t.power_grid.mask()==t.power_grid.ALL_MASK and w.wet.visible:
   if w.drops.visible and not w.lightning.visible:
    powered_wet+=1
    check(rear.visible,"actual rear district lighting enabled under weather veil")
   if not w.drops.visible and not w.splash.visible:powered_wet_tail+=1
  if is_instance_valid(t.get("flashlight")) and t.flashlight.visible and w.drops.visible:
   wet_beam+=1
   if t.power_grid.mask()==t.power_grid.ALL_MASK:wet_mixed_beam+=1
   if w.lightning.visible:wet_storm_beam+=1
   check(t.flashlight_model.visible and not t.flashlight_on and t.flashlight.shadow_enabled,"wet real hand and shadowed beam without live toggle")
  if is_instance_valid(t.get("flashlight")) and t.flashlight.visible and w.wet.visible and not w.drops.visible:
   wet_tail_beam+=1
  if animals.actors[0].node.visible and animals.actors[0].cover[0].layers==t.cozy.INTERIOR_LIGHT_LAYER:
   indoor_incident+=1
   check(t.power_grid.mask()==t.power_grid.ALL_MASK,"intruder and billing collector room lighting")
  if is_instance_valid(battery) and battery_before.count(true)<3 and battery.get_child_count()==3 and battery.get_children().all(func(cell):return cell.visible):battery_frames+=1
  if animals.fight.visible:
   animal_frames+=1
   check(float(animals.fight.puffs[0].material_override.get_shader_parameter("opacity"))>.5 and float(animals.fight.sparkles[0].material_override.get_shader_parameter("opacity"))>.5,"dust and spark actual visible materials")
  if animals.team.effects[0].sprite.visible:
   team_frames+=1
   check(animals.team.effects[0].sprite.texture==animals.team.flash_texture and animals.team.effects[1].sprite.texture==animals.team.smoke_texture,"both effect textures submitted")
 check(weather_frames>=2 and animal_frames>=1 and team_frames>=1,"weather and incident passes actually completed")
 check(not t.has_meta("guard_warming"),"loading completes")
 check(blackout_rain_frames>=2 and blackout_flash_frames>=1 and wet_tail_frames>=1,"blackout rain, first flash and wet tail actually submitted")
 check(powered_wet>=1 and powered_wet_tail>=1,"powered wet variants without flash and rain")
 if is_instance_valid(t.get("flashlight")):check(wet_beam>=10 and wet_mixed_beam>=5 and wet_storm_beam>=2 and wet_tail_beam>=2,"actual flashlight submitted across mixed and blackout rain, flash and wet tail")
 if is_instance_valid(battery):
  check(battery.get_children().map(func(cell):return cell.visible)==battery_before,"all battery count visuals restored")
  if battery_before.count(true)<3:check(battery_frames>=1,"all three battery models submitted")
 check(indoor_incident>=1,"real interior layer of incident actor submitted")
 check(t.power_grid.state==original_grid,"real breaker state restored after weather variants")
 check(rear_restore_frames>=1,"rear restore observed while processing frozen")
 var props=t.supply.props
 var rear_wanted:bool=props.rear_environment_enabled and (props.walk_outside or props.door_goal<-.001 or absf(props.door.rotation.y)>.012)
 check(rear.visible==rear_wanted,"rear district live portal policy")
 check(not w.drops.visible and not w.wet.visible and not w.splash.visible and not w.lightning.visible,"dry forecast restored")
 check([w.rain_mat.get_shader_parameter("rain_amount"),w.wet_mat.get_shader_parameter("wetness"),w.splash_mat.get_shader_parameter("rain_amount"),w.lightning.light_energy]==orig_params,"weather uniforms restored")
 check({"rain":w.rain,"flash":w.flash,"rumble":w.rumble,"last_motion":w.last_motion_sample,"sample":w.visual_sample}==orig_weather,"weather simulation untouched")
 check([animals.actors[0].node.transform,animals.actors[0].helmet.visible,animals.actors[8].node.transform]==orig_actor,"actual animal visual states restored")
 check([t.sky.cloud_cover,t.sky.formation,t.sky.gradient.get_shader_parameter("strike_flash")]==orig_sky,"actual sky state restored")
 check(not animals.fight.visible and not animals.team.effects[0].sprite.visible and animals.team.effects[0].sprite.texture==animals.team.smoke_texture,"incident visual states restored")
 print("R29 gap powered wet=",powered_wet," powered wet tail=",powered_wet_tail," wet beam=",wet_beam," mixed=",wet_mixed_beam," storm=",wet_storm_beam," tail=",wet_tail_beam," interior incident=",indoor_incident," battery=",battery_frames)
 print("WEATHER WARM blackout rain=",blackout_rain_frames," blackout flash=",blackout_flash_frames," wet tail=",wet_tail_frames)
 print("WEATHER WARM passes=",weather_frames," animal=",animal_frames," service=",team_frames," seed=",seed_value)
 g.queue_free();await process_frame;await process_frame
 print("GUARD WEATHER WARM R22: ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
