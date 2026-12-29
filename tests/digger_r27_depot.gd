extends SceneTree
# Deterministic sale / weather-presentation / HUD regression on the real job.
const Game=preload("res://scripts/game.gd")
var failures:=0
var checks:=0
var frame_samples:Array[int]=[]
var last_frame:=0
var stick_draws:=0
func _sample()->void:
 var now:=Time.get_ticks_usec()
 if last_frame!=0:frame_samples.append(now-last_frame)
 last_frame=now
func _initialize()->void:_test.call_deferred()
func check(value:bool,what:String)->void:
 checks+=1
 if not value:failures+=1;printerr("FAIL QUARRY DEPOT: ",what)
func click(b:Button)->void:
 var at:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var ev:=InputEventScreenTouch.new()
  ev.pressed=pressed;ev.index=7;ev.position=at;root.push_input(ev,true)
  await process_frame
func _test()->void:
 root.size=Vector2i(960,540);Input.emulate_mouse_from_touch=false
 var game=Game.new();root.add_child(game);await process_frame
 await click(game.view.panel.get_node("FrontMenu").actions.Districts)
 await click(game.view.panel.get_node("OpenTestJobs"))
 await click(game.view.panel.get_node("JobTest_digger"))
 var lab=game.view.guard_lab
 var deadline:=Time.get_ticks_msec()+90000
 while is_instance_valid(lab) and not lab.ready_play and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(lab) or not lab.ready_play:printerr("no quarry");quit(2);return
 var ops=lab.ops
 var run=lab.operations
 check(run.watch.seconds==0 and not run.active(),"job starts at unpaid time clock")
 var candidate:bool="sale_lump" in ops
 if candidate:check(not ops.weather.is_processing(),"dry sky has no rain-motion callback")
 if ops.weather.plan.kind!="clear":
  var watch_seconds:float=run.watch.seconds
  run.watch.seconds=float(ops.weather.plan.start)+32.
  ops._exposure()
  if candidate:check(ops.weather.is_processing() and ops.weather.drops.visible,"rain wakes full-rate motion")
  run.watch.seconds=watch_seconds;ops._exposure()
  if candidate:check(not ops.weather.is_processing() and not ops.weather.drops.visible,"dry motion goes idle")
 var pre_storm:bool=ops.weather.lightning.visible if is_instance_valid(ops.weather.lightning) else false
 var rest:Transform3D=lab.body.transform
 var skyclock:=float(run.watch.seconds)
 lab._warm_yard()
 var pulse:bool=ops.weather.lightning.visible if is_instance_valid(ops.weather.lightning) else false
 lab._restore_warm_yard()
 check(rest==lab.body.transform and skyclock==run.watch.seconds and not ops.thief.visible,"warm does not teleport or start a shift, leaves thief hidden")
 check(not is_instance_valid(ops.weather.lightning) or ops.weather.lightning.visible==pre_storm,"light restored")
 check(run.begin(),"check in")
 var coins:=int(run.balance.call());var sold:=int(run.sold_ore);var sales:=int(run.sales)
 lab.joystick.draw.connect(func():stick_draws+=1)
 process_frame.connect(_sample)
 var measurements:Array[int]=[];var first:=0
 for i in 12:
  run.collect({"ore":3})
  var t:=Time.get_ticks_usec()
  ops._sell()
  var spent:=Time.get_ticks_usec()-t;measurements.append(spent)
  if i==0:first=spent
  check(ops.dropping_ore and run.carried_ore==3,"animated not instant")
  ops._sell()
  await create_timer(.61).timeout
  check(not ops.dropping_ore and run.carried_ore==0 and int(run.sold_ore)==sold+3*(i+1),"single payment per completed non-duplicated animation")
 check(run.balance.call()==coins+36*run.RATE and run.sales==sales+36*run.RATE,"same complete ledger")
 process_frame.disconnect(_sample)
 frame_samples.sort();measurements.sort()
 if not frame_samples.is_empty():
  var counts:=[0,0,0]
  for us in frame_samples:
   for i in 3:
    if us>[16667,33333,50000][i]:counts[i]+=1
  var q:Array=[]
  for frac in [.5,.95,.99,.999,1.]:q.append(frame_samples[clampi(ceili(frame_samples.size()*frac)-1,0,frame_samples.size()-1)])
  print("R27_QUARRY_HEADLESS unpaced_cpu_wall_us P50/P95/P99/P99.9/max=",q," n=",frame_samples.size()," over_16.67/33.33/50ms=",counts," stationary_stick_draws=",stick_draws)
 print("R27_QUARRY_DEPOT ",checks-failures,"/",checks," first_us=",first," samples_us=",measurements," weather=",ops.weather.plan.kind," warm_light=",pulse," shift_started_at=",skyclock)
 quit(0 if failures==0 else 1)
