extends SceneTree
# Real public entry. Optional script argument permits apples-to-apples
# comparison of current vs baseline warm steps with the same mounted scene.
const Game=preload("res://scripts/game.gd")
const Warm=preload("res://scripts/jobs/guard_shift_warm.gd")
func _initialize()->void:_test.call_deferred()
func click(b:Button)->void:
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.button_index=MOUSE_BUTTON_LEFT;event.position=b.get_global_rect().get_center();event.pressed=pressed
  root.push_input(event,true);await process_frame
 await process_frame
func stat(label:String)->void:
 print("MEMORY ",label," static_bytes=",int(Performance.get_monitor(Performance.MEMORY_STATIC))," nodes=",int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))," resources=",int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)))
func _test()->void:
 root.size=Vector2i(640,360)
 var g:=Game.new();root.add_child(g);await process_frame
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 seed(1367) # The disposable lab draws its shift seed from the global RNG.
 await click(g.view.panel.get_node("GuardShiftLab"))
 var t:Control=g.view.guard_lab.screen.content
 print("MEMORY fixture_seed=",t.night.seed," actors=",t.raccoons.actors.size()," weather=",t.weather.plan.kind)
 if DisplayServer.get_name()!="headless":
  while t.has_meta("guard_warming"):await process_frame
 else:
  var warm_script:Script=Warm
  for arg:String in OS.get_cmdline_user_args():
   if arg.begins_with("warm="):warm_script=load(arg.trim_prefix("warm="))
  stat("before_warm")
  var warm=warm_script.new();t.add_child(warm);warm.start(t,true)
  var start:=Time.get_ticks_msec()
  var frames:=0
  while t.has_meta("guard_warming") and Time.get_ticks_msec()-start<150000:
   frames+=1;await process_frame
  print("MEMORY warm_elapsed_ms=",Time.get_ticks_msec()-start," frames=",frames)
  if t.has_meta("guard_warming"):printerr("FAIL warm timed out");quit(2);return
  stat("after_warm")
 for i in range(10):await process_frame
 stat("settled")
 g.queue_free();await process_frame;await process_frame
 stat("closed")
 quit()
