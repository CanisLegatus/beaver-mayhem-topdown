extends "res://tests/guard_walk_runtime.gd"
const Context=preload("res://tests/guard_context_fixture.gd")

func _repair()->void:
 await button(head.primary);await wait(.72)
 check(table.diagnostic_view,"actual diagnostic inspection opened")
 await button(table.diagnostic_button);await wait(.10)
 table.attention.update(8.);table._refresh_diagnostic()
 var masks:PackedInt32Array=table.attention.sequence.duplicate()
 check(masks.size()==5,"five real repair impulses")
 for mask in masks:
  for i in 3:
   if mask&(1<<i):await button(table.diagnostic_picks[i])
  await button(table.diagnostic_confirm)
 await wait(.85)
 check(table.power_available and not table.diagnostic_view and table.power_grid.mask()==0,"main repaired, individual lamps remain off")

func _test()->void:
 print("R29 test start")
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 print("R29 game ready")
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 print("R29 entered booth")
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not Context.checked_in(table):printerr("FAIL check-in fixture");quit(2);return
 head=table.head_look;flow=table.supply;walker=head.walk
 await button(walker.button);await wait(1.15)
 check(walker.active,"stand via UI")
 check(await walk_to(Vector3(.05,0.,-2.45)),"walk into central aisle")
 check(await walk_to(Vector3(-1.55,0.,-2.20)),"walk toward left diagnostics")
 table.set_guard_power_available(false)
 await align_target(table.diagnostic.global_position)
 check(head.tool=="diagnostic" and head.primary.visible,"actual swipe selects blackout repair")
 var old_foot:Vector3=walker.body.position
 var old_view:Transform3D=table.camera.transform
 await _repair()
 print("POST REPAIR active=",walker.active," suspended=",walker.suspended," camera=",table.camera.position," foot=",walker.body.position)
 check(walker.active and not walker.suspended and not table.view_in_motion,"restored free walking without a stranded suspended state")
 check(walker.body.position.distance_to(old_foot)<.04,"return to physical position before inspection")
 check(table.camera.position.distance_to(old_view.origin)<.08 and table.camera.basis.is_equal_approx(old_view.basis),"restore original camera pose")
 if walker.active:
  check(await walk_to(Vector3(.05,0.,-2.45)),"actual stick can walk away from repair")
 print("GUARD_REPAIR_RETURN_R29 ",checks-failure,"/",checks)
 quit(0 if failure==0 else 1)
