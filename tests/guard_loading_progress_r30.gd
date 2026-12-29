extends SceneTree
# Actual job entry and three genuine forecast/incident paths. Headless explicitly
# exercises the same pass coroutine, but cannot prove GPU completion or image pixels.
const Game=preload("res://scripts/game.gd")
const Warm=preload("res://scripts/jobs/guard_shift_warm.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
const Animals=preload("res://scripts/jobs/guard_raccoon_state.gd")
var failures:=0
var checks:=0
var capture:=""
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL R30 ",msg)
func click(b:Button)->void:
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.button_index=MOUSE_BUTTON_LEFT;event.position=b.get_global_rect().get_center();event.pressed=pressed
  root.push_input(event,true);await process_frame
 await process_frame
func snap(name:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(capture.path_join(name+".png"))
func exercise(t,kind:String,incident:bool)->void:
 var before:Dictionary=t.night.duplicate(true)
 var stock:Dictionary=t.supply.stock.duplicate(true)
 var mask:Dictionary=t.power_grid.state.duplicate(true)
 var starting_size:Vector2i=t.viewport.size
 var starting_msaa:int=t.viewport.msaa_3d
 var camera:Transform3D=t.camera.transform
 var lens:float=t.camera.fov
 var starting_update:int=t.viewport.render_target_update_mode
 var loading=t.get_node_or_null("GuardShiftLoading")
 if DisplayServer.get_name()=="headless":
  loading=Warm.new();t.add_child(loading);loading.start(t,true)
 check(is_instance_valid(loading) and loading.visible and loading.color.a==1. and loading.mouse_filter==Control.MOUSE_FILTER_STOP,"opaque real input veil")
 check(loading.get_node("GuardLoadingArt").texture.get_size()==Vector2(1870,841),"authored background")
 check(loading.get_node("GuardLoadingArt").material.shader==Warm.LoadingMotion and loading.get_node("GameTitle") is Label and loading.get_node("ShiftTitle") is Label,"art, localized single canvas shader and separate titles")
 check(loading.note is Label and loading.percent.text=="0%" and loading.bar.value==0.,"real start at zero")
 check(loading.position==t.frame_plate.position and loading.size==t.frame_plate.size,"complete native picture covered")
 var expected:=59+(17 if kind=="rain" else (21 if kind=="storm" else 0))+(3 if incident else 0)
 check(loading.planned_passes==expected,"exact precomputed pass count "+str(loading.planned_passes)+" expected "+str(expected))
 # Resize the actual frame during the locked interval. On a headless target
 # this still checks the exact rectangle and restores original native size.
 var old_rect:Rect2=t.frame_plate.get_rect()
 t.fit_full_frame(Rect2(Vector2(-120.,0.),Vector2(1200.,540.)))
 check(loading.position==Vector2(-120.,0.) and loading.size==Vector2(1200.,540.),"ultrawide actual frame has no warmup edge leaks")
 t.fit_full_frame(old_rect)
 var observed:Array[int]=[]
 var reported:Array[int]=[]
 loading.pass_completed.connect(func(done:int,total:int):
  observed.append(done)
  reported.append(total)
  check(loading.bar.value==float(done) and loading.percent.text=="%d%%"%floori(100.*float(done)/float(total)),"progress matches completed submission")
 )
 await snap(kind+"-start")
 # A real touch during warming must not turn on the light or start a shift.
 var touch:=InputEventScreenTouch.new()
 touch.index=3;touch.position=t.flashlight_button.get_global_rect().get_center();touch.pressed=true
 root.push_input(touch,true);await process_frame
 touch.pressed=false;root.push_input(touch,true)
 var mid_capture:=false
 var deadline:=Time.get_ticks_msec()+150000
 while t.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:
  await process_frame
  if t.has_meta("guard_warming"):
   check(t.night.seconds==before.seconds and not t.flashlight_on,"warming never advances time or accepts gameplay touch")
   if not mid_capture and loading.completed_passes>=expected/2:
    mid_capture=true;await snap(kind+"-middle")
 check(not t.has_meta("guard_warming") and not is_instance_valid(loading),"loader and animation freed without delay")
 check(observed.size()==expected and reported.all(func(n):return n==expected),"every planned pass completes exactly once")
 for i:int in observed.size():check(observed[i]==i+1,"strictly monotonic completion counter")
 check(t.night==before and stock==t.supply.stock and mask==t.power_grid.state,"durable clock, stock, charge, incident and power restored")
 check(t.camera.transform==camera and t.camera.fov==lens and t.viewport.render_target_update_mode==starting_update,"camera and render policy restored")
 check(t.viewport.size==starting_size and t.viewport.msaa_3d==starting_msaa,"native resolution quality unchanged")
 check(not t.flashlight_on and not t.flashlight.visible and not t.flashlight_model.visible,"warm flashlight restored without gameplay toggle")
 print("R30 LOADING ",kind," incident=",incident," passes=",observed.size(),"/",expected)
func _test()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=")
 root.size=Vector2i(960,540)
 var g:=Game.new();root.add_child(g);await process_frame
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 await click(g.view.panel.get_node("GuardShiftLab"))
 var board=g.view.guard_lab
 var deadline:=Time.get_ticks_msec()+150000
 while board.screen.content.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:await process_frame
 for kind:String in ["clear","rain","storm"]:
  var incident:=kind=="storm"
  var seed_value:=1
  while Weather.forecast(seed_value).kind!=kind or (int(Animals.seed_state(seed_value).count)>0)!=incident:seed_value+=1
  board.contract.shift=Night.create_shift(0,seed_value)
  board.screen.shift()
  await exercise(board.screen.content,kind,incident)
  await process_frame
 g.queue_free();await process_frame;await process_frame
 print("GUARD LOADING R30: ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
