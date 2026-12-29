extends "res://tests/guard_walk_runtime.gd"
const Context=preload("res://tests/guard_context_fixture.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")

func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):pictures=arg.trim_prefix("capture=")
 if pictures.is_empty() or DisplayServer.get_name()=="headless":printerr("FAIL capture requires graphical display");quit(2);return
 seed(2525)
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not Context.checked_in(table):printerr("FAIL check-in fixture");quit(2);return
 head=table.head_look;flow=table.supply;walker=head.walk
 # Deterministic playtest fixture: a midnight blackout and a full shelf.
 # The screenshots use the real renderer, touch controls and production scene.
 table.night.seconds=Watch.active_seconds_at_minutes(360.,Watch.duration(table.night),int(table.night.get("clock_profile",0)))
 table.set_guard_power_available(false);table._refresh_environment();table._refresh_watch()
 flow.stock.battery=3;flow.stock.battery_seconds=60.;flow.sync();table._refresh_flashlight_button()
 sparse_capture=true;table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 await button(table.flashlight_button)
 check(table.flashlight_on and table.flashlight.visible and table.flashlight_model.visible,"held flashlight during blackout")
 await button(walker.button);await wait(1.11)
 check(walker.active,"stand via UI")
 await align_target(Vector3(0.,1.3,-.94))
 await native_frame("01-flashlight-blackout")
 check(await walk_to(Vector3(.05,0.,-2.45)),"reach aisle")
 check(await walk_to(Vector3(1.70,0.,-3.48)),"reach cabinet")
 await align_target(Props.BATTERY_AT+Vector3.UP*.04)
 check(head.tool=="battery","actual shelf context")
 await button(head.primary);await wait(.72)
 check(flow.mode=="battery" and table.flashlight_on and flow.props.visible_stock_count("battery")==3,"actual 3 cells lit on physical shelf")
 await native_frame("02-three-spares")
 await button(flow.action);await wait(.15)
 check(flow.stock.battery==2 and flow.props.visible_stock_count("battery")==2,"real replacement removes one cell")
 await native_frame("03-two-spares")
 print("FLASHLIGHT CAPTURE ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
