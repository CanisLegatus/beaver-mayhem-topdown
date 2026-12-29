extends "res://tests/guard_walk_runtime.gd"
const Context=preload("res://tests/guard_context_fixture.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")

func place_for_capture(foot:Vector3,target:Vector3)->void:
 walker._reset_motion(foot)
 walker.active=true;walker.suspended=false;walker._set_outdoor(false)
 var eye:Vector3=foot+Vector3.UP*walker.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 table.camera.transform=pose;table.camera.fov=65.
 head.wanted=pose;head._angles(pose.basis);head.looking=true;head.peeking=false
 table._refresh_watch()

func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):pictures=arg.trim_prefix("capture=")
 if pictures.is_empty() or DisplayServer.get_name()=="headless":printerr("FAIL capture requires graphical display");quit(2);return
 seed(2525)
 g=Game.new();root.add_child(g);await process_frame
 print("CAPTURE game ready")
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 print("CAPTURE job entered")
 var original_size:Vector2i=table.viewport.size
 var began:=Time.get_ticks_msec()
 var captured_loader:=false
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:
  # Runner-only warm viewport reduction. All actual screenshot frames use
  # the production native viewport size and original MSAA.
  table.viewport.size=Vector2i(160,90)
  var loader=table.get_node_or_null("GuardShiftLoading")
  if is_instance_valid(loader) and loader.completed_passes>=loader.planned_passes/2 and not captured_loader:
   captured_loader=true
   await frame("00-real-loader")
  await process_frame
 if table.has_meta("guard_warming"):printerr("FAIL graphical warm timed out");quit(2);return
 table.viewport.size=original_size
 print("CAPTURE warm done and native viewport restored ",original_size)
 if not Context.checked_in(table):printerr("FAIL check-in fixture");quit(2);return
 head=table.head_look;flow=table.supply;walker=head.walk
 # Controlled screenshots of the real gameplay scene. The tested normal
 # touch movement route already passed 27/27; place at recorded walk points
 # to avoid hundreds of frames on this software renderer.
 table.set_process(false)
 table.night.seconds=Watch.active_seconds_at_minutes(360.,Watch.duration(table.night),int(table.night.get("clock_profile",0)))
 table.set_guard_power_available(false);table._refresh_environment();table._refresh_watch()
 flow.stock.battery=3;flow.stock.battery_seconds=60.;flow.sync();table._refresh_flashlight_button()
 sparse_capture=true;table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 place_for_capture(Vector3(.15,.0258,-2.54),Vector3(0.,1.30,-.94))
 table.toggle_flashlight()
 check(table.flashlight_on and table.flashlight.visible and table.flashlight_model.visible,"actual held flashlight during blackout")
 await native_frame("01-flashlight-blackout")
 print("CAPTURE beam frame")
 place_for_capture(Vector3(1.575909,.018,-3.404717),Props.BATTERY_AT+Vector3.UP*.04)
 check(head.tool=="battery","actual shelf context")
 head._activate();await wait(.72)
 table._refresh_watch()
 check(flow.mode=="battery" and table.flashlight_on and flow.props.visible_stock_count("battery")==3,"actual 3 cells lit on physical shelf")
 await native_frame("02-three-spares")
 print("CAPTURE shelf frame")
 if flow.mode=="battery":
  await button(flow.action);await wait(.15)
  check(flow.stock.battery==2 and flow.props.visible_stock_count("battery")==2,"real replacement removes one cell")
  await native_frame("03-two-spares")
 print("FLASHLIGHT CAPTURE ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
