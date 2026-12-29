extends "res://tests/guard_checkin_runtime.gd"
## Public jobs menu, live HUD and the real control regions. Skip waiting the
## full 24 minutes and decouple the former check-in walk smoke from this test.
const CardRules=preload("res://scripts/jobs/freecell.gd")
const Payroll=preload("res://scripts/jobs/guard_shift_ledger.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")

func at_fixture(origin:Vector3,target:Vector3)->void:
 walker._reset_motion(origin)
 walker.active=true;walker.suspended=false;walker._set_outdoor(not walker._inside(origin))
 var eye:Vector3=origin+Vector3.UP*walker.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 table.camera.transform=pose
 head.looking=true;head.wanted=pose;head._angles(pose.basis)
 table._refresh_watch()

func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):pictures=arg.trim_prefix("capture=");sparse_capture=true
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 var lab=g.view.guard_lab
 table=lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 head=table.head_look;flow=table.supply;walker=head.walk
 if sparse_capture:table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 var starting_wallet:int=lab.screen.test_guard_wallet
 var campaign_wallet:int=g.money
 check(table.card_nodes.size()==52 and table.positions.is_empty() and not table.state.dealt and table.card_nodes.values().all(func(card):return not card.visible),"blank table, actual card resources already mounted")
 check(not table.check_out() and not table.leave_shift(),"no remote payroll or unearned exit")
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check in fixture");quit(2);return
 await wait(.20)
 check(head.primary.text=="Новый расклад" and head.primary.visible,"contextual new deal on the blank table")
 await native_frame("guard-r9-empty-table")
 await button(head.primary)
 check(table.guard_overlay_kind=="deal" and table.guard_overlay.get_child_count()==6,"actual three-option difficulty chooser plus other solitaire games")
 await native_frame("guard-r9-new-deal")
 var expert:Button=table.guard_overlay.get_child(3)
 await button(expert)
 await wait(1.02)
 var state:Dictionary=table.state
 var night:Dictionary=table.night
 var l:Dictionary=night[Payroll.KEY]
 check(state.dealt and table.positions.size()==52 and state.level==2 and l.deal==1 and CardRules.valid(state),"choose Baker via real touch and physically deal 52 cards")
 check(not table._choose_guard_deal(0) and not table.guard_overlay_open(),"can't redeal unfinished table")
 var proof:=CardRules.certified_deal(state.variant,2,1)
 for move:Array in proof.solution:
  table._activate(Vector2i(move[0],move[1]))
  table._activate(Vector2i(move[2],-1))
 check(state.done and l.credited==1 and l.wins==[0,0,1] and Watch.pay(state)==90,"first genuine solved deal accrues exactly one expert prize")
 await button(head.primary)
 await button(table.guard_overlay.get_child(1))
 await wait(1.02)
 check(state.level==0 and l.deal==2 and not state.done and Watch.pay(state)==90,"fresh ordinary deal preserves credited expert payout")
 for move:Array in CardRules.certified_deal(state.variant,0,2).solution:
  table._activate(Vector2i(move[0],move[1]))
  table._activate(Vector2i(move[2],-1))
 check(state.done and l.wins==[1,0,1] and Watch.pay(state)==105,"completed second deal genuinely adds its own reward")

 # Reposition only the test fixture, then use actual authored interaction
 # controls, physically walk through the gate, and see the public test menu.
 at_fixture(Vector3(-1.55,.032,-3.18),table.CHECKIN_TARGET)
 lab.guard_stock.pest_debt=8 # Unpaid P.E.S.T. remainder from the successful service.
 night.raids=[];night.index=0;night.radio={}
 Watch.tick(night,Watch.duration(night)-night.seconds-.35)
 await wait(.5)
 check(night.finished and night.seconds==Watch.SHIFT_DURATION and table.checkout_waiting() and lab.screen.test_guard_wallet==starting_wallet,"24 minutes alone pay nothing and preserve room")
 check(head.primary.text=="Завершить смену" and head.tool=="checkin" and head.primary.visible,"same terminal now offers checkout")
 await native_frame("guard-r9-checkout")
 await button(head.primary)
 check(l.checkout=="dialing" and l.delay<=10. and lab.screen.test_guard_wallet==starting_wallet+97 and night.checkin.phase=="finished" and l.pest_withheld==8 and lab.guard_stock.pest_debt==0,"physical checkout settles once and queues phone")
 lab.guard_action("checkout")
 check(lab.screen.test_guard_wallet==starting_wallet+97 and not table.leave_shift(),"no duplicate credit and no bypassing phone/gate")
 var ringer_delay:float=l.delay
 at_fixture(Vector3(-1.27,.03,-3.12),Props.PHONE_AT+Vector3.UP*.08)
 await wait(ringer_delay+.20)
 check(table.shift_phone_ringing() and head.tool=="phone" and head.primary.text=="Снять трубку","ring within ten seconds enables physical receiver")
 await native_frame("guard-r9-ringing")
 await button(head.primary)
 await wait(.55)
 check(l.checkout=="answered" and table.checkout_speech_started and not table.guard_overlay_open(),"receiver animation and voice precede the statement")
 await wait(5.2)
 check(l.checkout=="receipt" and table.guard_overlay_kind=="receipt" and table.guard_overlay.get_child(1).text.contains("Чистый итог смены: +$97"),"real statement view shows correct net")
 await native_frame("guard-r9-receipt")
 await button(table.guard_overlay.get_child(2))
 check(table.can_leave_shift() and not table.leave_shift() and is_instance_valid(lab),"receipt acknowledged but cannot remotely leave")
 at_fixture(Vector3(5.04,.02,-17.20),walker.GATE_TARGET)
 await native_frame("guard-r9-gate")
 check(walker.near_gate() and head.tool=="gate" and head.primary.visible,"physical gate target")
 await button(head.primary);await wait(.75)
 check(walker.gate_open and walker.gate.rotation.y>1.2,"actual gate swings, not a cut")
 var stick:=Vector2(171.,273.)
 var dir:=Vector3(0.,0.,-1.)
 var basis:=Basis(Vector3.UP,head.yaw)
 var axis:=Vector2(dir.dot(basis.x),dir.dot(basis.z))
 await joy(stick,true)
 await push_stick(stick+axis*55.)
 await wait(2.4)
 if is_instance_valid(walker):print("CHECKOUT GATE body=",walker.body.position," pointer=",walker.pointer," axis=",walker.axis," gate=",walker.gate_open," exit=",walker.has_crossed_exit()," mode=",g.mode)
 await joy(stick,false)
 check(g.mode=="job_test_options" and not is_instance_valid(g.view.guard_lab) and g.money==campaign_wallet,"walk through open perimeter then leaves, campaign unchanged")
 print("Guard checkout R9 runtime ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame
 quit(0 if failure==0 else 1)
