extends "res://tests/guard_checkout_runtime_r9.gd"
## Actual public guard entry, physical deal choice, confirmation and replay.
func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 var lab=g.view.guard_lab
 table=lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 head=table.head_look;flow=table.supply;walker=head.walk
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check in fixture");quit(2);return
 await wait(.20)
 check(head.primary.text=="Новый расклад" and head.primary.visible,"blank table on active shift")
 await button(head.primary);await button(table.guard_overlay.get_child(3));await wait(1.02)
 var state:Dictionary=table.state
 var ledger:Dictionary=state.night[Payroll.KEY]
 var original:Array=state.cols.duplicate(true)
 var proof:=CardRules.certified_deal(state.variant,2,1)
 check(state.deal_kind==CardRules.SHUFFLED_DEAL_KIND and state.moves==0 and state.cols==proof.state.cols and ledger.deal==1,"real expert bank deck")
 check(not table.reset_button.visible and not table.can_deal_guard(),"no retry until a move and no new deck")
 var mv:Array=proof.solution[0]
 check(mv[2] in range(8,12),"expert starts by freeing a cell")
 table._activate(Vector2i(mv[0],mv[1]));table._activate(Vector2i(mv[2],-1));await wait(.18)
 check(state.moves==1 and state.cols!=original and table.reset_button.visible and not table.reset_button.disabled,"actual free-cell move reveals same-deck recovery")
 var after:Array=state.cols.duplicate(true)
 var credit:=int(ledger.credited)
 var pay:=Watch.pay(state)
 await button(table.reset_button)
 check(table.guard_overlay_kind=="repeat" and table.guard_overlay.get_child_count()==4,"real confirmation overlay visible")
 await button(table.guard_overlay.get_child(3));await wait(.2)
 check(not table.guard_overlay_open() and state.cols==after and state.moves==1,"cancel preserves actual session")
 await button(table.reset_button)
 var time:float=state.night.seconds
 await button(table.guard_overlay.get_child(2));await wait(1.1)
 check(state.cols==original and state.moves==0 and state.free==[-1,-1,-1,-1] and state.home==[0,0,0,0],"same deck only")
 check(ledger.deal==1 and ledger.credited==credit and Watch.pay(state)==pay and state.night.seconds>=time,"no payout, new serial or time reversal")
 check(CardRules.valid(state) and not table.can_deal_guard(),"retry remains the same unfinished deal")
 for move:Array in proof.solution:
  table._activate(Vector2i(move[0],move[1]));table._activate(Vector2i(move[2],-1))
 check(state.done and ledger.credited==1 and ledger.wins==[0,0,1] and Watch.pay(state)==pay+40,"only actual victory grants $40 once")
 check(not table.can_repeat_guard_deal() and table.can_deal_guard(),"won board cannot replay for money")
 await button(head.primary);await button(table.guard_overlay.get_child(3));await wait(1.02)
 check(ledger.deal==2 and ledger.credited==1 and state.cols!=original and Watch.pay(state)==pay+40,"only next earned new deck changes serial")
 print("FREECELL R15 RETRY: ",checks-failure,"/",checks," checks")
 g.queue_free();await process_frame;await process_frame
 quit(0 if failure==0 else 1)
