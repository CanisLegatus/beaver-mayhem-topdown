extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
const Warm=preload("res://scripts/jobs/guard_shift_warm.gd")
const Game=preload("res://scripts/game.gd")
var failures:=0
var checks:=0
var capture:=""

func _initialize()->void:_test.call_deferred()

func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL: ",msg)

func click(b:Button)->void:
 if not is_instance_valid(b):
  check(false,"real menu button exists");return
 for press in [true,false]:
  var e:=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT;e.position=b.get_global_rect().get_center();e.pressed=press
  root.push_input(e,true);await process_frame
 await process_frame

func snap(name:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(capture.path_join(name+".png"))

func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture=a.trim_prefix("capture=")
 root.size=Vector2i(960,540)
 var g:=Game.new();root.add_child(g);await process_frame
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 await click(g.view.panel.get_node("GuardShiftLab"))
 var board=g.view.guard_lab
 var t=board.screen.content
 var began:=Time.get_ticks_msec()
 var proof_timeout:=15000 if DisplayServer.get_name()=="headless" else 150000
 if DisplayServer.get_name()=="headless":
  var simulation:=Warm.new();t.add_child(simulation);simulation.start(t,true)
 if t.has_meta("guard_warming"):
  var frozen:float=t.night.seconds
  var fixture:Node=t.get_node_or_null("GuardShiftLoading")
  check(is_instance_valid(fixture),"loading overlay mounts")
  await snap("guard-prewarm")
  var locked_frames:=0
  while t.has_meta("guard_warming") and Time.get_ticks_msec()-began<proof_timeout:
   await process_frame
   if t.has_meta("guard_warming"):
    locked_frames+=1
    check(t.night.seconds==frozen,"warm frame does not advance yard clock")
  check(locked_frames>=4 and not t.has_meta("guard_warming"),"all native render passes finish before play")
  print("WARM elapsed_ms=",Time.get_ticks_msec()-began," frozen_frames=",locked_frames)
 if not preload("res://tests/guard_context_fixture.gd").checked_in(t):printerr("FAIL check-in fixture");quit(1);return
 await snap("guard-warmed")
 check(is_instance_valid(t.cozy.dog) and is_instance_valid(t.yard.thief) and is_instance_valid(t.tea.kettle),"live assets prepared")
 var panel:Control=t.durak_panel
 check(is_instance_valid(panel) and not panel.visible and not panel._started,"same card panel prepared but no game started")
 check(not t.night.outside and not t.dog_view and not t.salt.aimed,"opening camera/state restored")
 check(Context.window(t),"actual lookout gesture")
 check(t.night.outside,"first yard view works")
 await create_timer(.65).timeout
 check(Context.focus(t,"dog"),"first dog look works")
 await click(t.head_look.primary)
 check(t.dog_view and not t.night.outside,"first dog view works")
 check(t.durak_panel==panel and panel.visible and not panel._started and panel._actions.get_child_count()==3,"first request reuses warmed panel and presents paid stake picker")
 if panel._actions.get_child_count()==3:
  await click(panel._actions.get_child(1))
  check(t.durak_panel==panel and panel.visible and panel.has_live_deal(),"first paid deal reuses warmed panel")
  check(board.screen.test_guard_wallet==40,"only isolated test wallet pays $10")
 var old_id:int=t.get_instance_id()
 board.screen.shift()
 t=board.screen.content
 await process_frame
 await process_frame
 var repeat_began:=Time.get_ticks_msec()
 while t.has_meta("guard_warming") and Time.get_ticks_msec()-repeat_began<proof_timeout:await process_frame
 check(not is_instance_id_valid(old_id) and is_instance_valid(t.cozy.dog),"repeat shift releases previous scene and mounts new one")
 g.queue_free();await process_frame;await process_frame
 check(not is_instance_valid(t) and not is_instance_valid(panel),"shift assets and retained card UI released")
 print("GUARD WARM: ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
