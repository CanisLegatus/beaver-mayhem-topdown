extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
## The actual ordinary APK menu without any lab feature or editor override.
const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0
var capture_dir:=""
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL public jobs: ",msg)
func press(b:Button)->void:
 if not is_instance_valid(b):check(false,"missing public button");return
 for press_event in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.index=3;event.position=b.get_global_rect().get_center();event.pressed=press_event
  root.push_input(event,true);await process_frame
 await process_frame
func snap(name:String)->void:
 if capture_dir=="" or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(capture_dir.path_join(name+".png"))==OK,"actual scene "+name)
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture_dir=a.trim_prefix("capture=")
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 var g:=Game.new();root.add_child(g);await process_frame
 if g.mode!="menu":check(false,"ordinary game enters menu");quit(1);return
 var level:Node=g.level
 var world:=g.world
 var actor:Node=g.player
 g.money=173
 var p:Vector2=g.player.position
 var elapsed:float=g.elapsed
 var front=g.view.panel.get_node("FrontMenu")
 await press(front.actions.Districts)
 check(g.mode=="test_options","actual ordinary front opens test options")
 await press(g.view.panel.get_node_or_null("OpenTestJobs"))
 check(g.mode=="job_test_options","no feature flag needed")
 await snap("07-ordinary-test-menu")
 for job in ["guard","clerk","loader","baker"]:
  var name:String="GuardShiftLab" if job=="guard" else "JobTest_"+job
  await press(g.view.panel.get_node_or_null(name))
  var lab:Node=g.view.guard_lab
  check(g.mode=="jobs" and is_instance_valid(lab) and lab.contract.get("id","")==job and lab.screen.page=="shift","ordinary direct entry "+job)
  check(not lab.screen.guard_lab_diagnostics and g.work_board.contract.is_empty(),"no test diagnostics or campaign contract "+job)
  if job=="guard":
   var table=lab.screen.content
   var started:=Time.get_ticks_msec()
   while table.has_meta("guard_warming") and Time.get_ticks_msec()-started<120000:await process_frame
   if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
   check(not table.has_meta("guard_warming"),"public shift warm completed")
   check(Context.focus(table,"dog"),"physical Zhuchka contextual action")
   await press(table.head_look.primary)
   var panel=table.durak_panel
   check(panel.visible and not panel.has_live_deal() and panel._actions.get_child_count()==3,"public test shows only three paid options")
   if panel._actions.get_child_count()==3:
    await press(panel._actions.get_child(1))
    check(panel.has_live_deal() and lab.screen.test_guard_wallet==40 and g.money==173,"public test stake consumes isolated $10 only")
    panel.close_game()
   check(g.money==173 and g.work_board.contract.is_empty(),"campaign untouched after playing in sandbox")
   # Use the same real kettle signal as a player, but skip time between
   # repeated heat cycles to make the seeded stress scenario deterministic.
   if table.dog_view:table.head_look.restore_from_focus()
   await create_timer(.75).timeout
   table.attention.state.seed=8
   table.set_process(false)
   for i in 40:
    if not table.power_available:break
    table.tea.advance(1800.)
    table._refresh_watch()
    check(Context.focus(table,Context.drink_target(table)),"physical kettle context")
    await press(table.head_look.primary)
    table.tea.advance(18.1)
    table._refresh_watch()
   check(not table.power_available and not table.tea.power_available and not table.yard.power_available and Context.focus(table,"diagnostic"),"public test kettle can cut booth and yard power")
   table.set_process(true)
   await create_timer(.75).timeout
   if not table.power_available:
    check(not table.view_in_motion and Context.focus(table,"diagnostic"),"public test repair context is ready")
    await press(table.head_look.primary);await create_timer(.75).timeout
    check(table.diagnostic_view and table.diagnostic_button.text=="Начать ремонт","public test reaches repair panel")
    await press(table.diagnostic_button)
    check(table.diagnostic.open and table.attention.sequence.size()==5,"public test starts five-step puzzle")
    table.attention.update(8.0);table._refresh_diagnostic()
    var sequence:PackedInt32Array=table.attention.sequence.duplicate()
    for mask in sequence:
     for lamp in range(3):
      if mask & (1<<lamp):await press(table.diagnostic_picks[lamp])
     await press(table.diagnostic_confirm)
    check(table.power_available and table.tea.power_available and table.yard.power_available,"public test repair restores booth and yard")
   check(g.money==173 and g.work_board.contract.is_empty(),"repair and stake never touch campaign")
  g.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
  for i in 5:await process_frame
  if job=="guard":
   check(g.mode=="jobs" and is_instance_valid(g.view.guard_lab),"Back cannot bypass the physical gate")
   lab.leave() # Cleanup of this independent activity fixture.
   for i in 5:await process_frame
  check(g.mode=="job_test_options" and not is_instance_valid(g.view.guard_lab),"returned to native test jobs "+job)
 # Both new disposable professions must share this real picker without
 # overlapping the old buttons or silently replacing one another.
 var digger_button:Button=g.view.panel.get_node_or_null("JobTest_digger")
 var fashion_button:Button=g.view.panel.get_node_or_null("JobTest_fashion")
 check(is_instance_valid(digger_button) and is_instance_valid(fashion_button),"both new profession shortcuts exist")
 if is_instance_valid(digger_button) and is_instance_valid(fashion_button):
  check(not digger_button.get_global_rect().intersects(fashion_button.get_global_rect()),"separate reachable new shortcuts")
 for job in ["digger","fashion"]:
  await press(g.view.panel.get_node_or_null("JobTest_"+job))
  var new_lab:Node=g.view.guard_lab
  var deadline:=Time.get_ticks_msec()+120000
  while is_instance_valid(new_lab) and not new_lab.ready_play and Time.get_ticks_msec()<deadline:await process_frame
  check(g.mode=="jobs" and is_instance_valid(new_lab) and new_lab.ready_play,"new ordinary direct entry "+job)
  if is_instance_valid(new_lab) and new_lab.ready_play:
   if job=="digger":check(new_lab.terrain.field.size()==90*78*90 and not new_lab.tool_taken,"real deep terrain, fresh shovel on rack")
   else:check(new_lab.logic.state=="prep" and new_lab.models.size()>=6,"real fashion room and six entrants")
  check(g.money==173 and g.work_board.contract.is_empty(),"new disposable shift has no campaign side-effect "+job)
  g.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
  for i in 5:await process_frame
  check(g.mode=="job_test_options" and not is_instance_valid(g.view.guard_lab),"native back closes "+job)
 await press(g.view.panel.get_node_or_null("JobTest_courier"))
 var guest:Node=g.view.courier_guest
 check(is_instance_valid(guest) and guest.disposable_job_world and guest!=g,"courier uses independently mounted game")
 if is_instance_valid(guest):
  check(guest.mode=="jobs" and guest.work_board.contract.id=="courier" and guest.work_board.screen.page=="manifest","actual route and parcel UI")
  check(g.process_mode==Node.PROCESS_MODE_DISABLED and g.money==173 and g.work_board.contract.is_empty(),"live campaign frozen and untouched while testing")
  await snap("08-ordinary-courier")
  await press(g.view.courier_exit)
  for i in 4:await process_frame
  check(not is_instance_valid(guest) and g.process_mode!=Node.PROCESS_MODE_DISABLED and g.mode=="job_test_options","guest destroyed on real return button")
  check(g.level==level and g.world==world and g.player==actor and g.player.position==p and g.elapsed==elapsed and g.money==173,"identical campaign world and player after sandbox")
 print("Public test shift entry: ",checks-failures,"/",checks)
 g.queue_free();await process_frame;quit(1 if failures>0 else 0)

