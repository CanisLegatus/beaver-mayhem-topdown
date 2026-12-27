extends "res://tests/jobs_test.gd"
## Integration test for the economic boundary; the 3D camera / input scenario
## is separate. Drive the real card rules and watch simulation deterministically.
const N=preload("res://scripts/jobs/guard_night.gd")
const Cards=preload("res://scripts/jobs/freecell.gd")
func _run():
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 for target in [0,13,26,52]:
  for miss in [false,true]:
   var cash=g.money
   if b.contract.is_empty():
    var gate=b.nearest("guard",g.player.position)
    if gate.is_empty():printerr("No gate");quit(1);return
    await walk_fixture(gate);b.open();b.sign_up("guard",gate.id)
    if not preload("res://tests/guard_context_fixture.gd").checked_in(b.screen.content):printerr("FAIL check-in fixture");quit(1);return
   var s=b.contract.shift
   var n=s.night
   N.tick(n,86.)
   check(n.lost==1,"first bag loss")
   b.guard_action("new");b.guard_deal(true)
   check(is_same(n,b.contract.shift.night) and n.lost==1,"redeal cannot reset theft")
   b.guard_action("restart");b.guard_deal(false)
   check(is_same(n,b.contract.shift.night) and n.lost==1,"restart cannot reset theft")
   s=b.contract.shift
   for step in Cards.certified_deal(s.variant).solution:
    if Cards.count_home(s)>=target:break
    check(Cards.move(s,step[0],step[1],step[2]).ok,"legal progress")
   check(Cards.valid(s) and Cards.count_home(s)==target,"legitimate percentage")
   if target>0:
    var snapshot=s.undo.back()
    check(Cards.undo(s) and n.lost==1 and s.night.seconds==86.,"undo restores only the cards")
    var undo_step=Cards.certified_deal(s.variant).solution[s.moves]
    check(Cards.move(s,undo_step[0],undo_step[1],undo_step[2]).ok,"redo legal move")
   b.guard_action("win");b.guard_action("morning");b.settle("manual",99)
   check(not b.contract.is_empty() and g.money==cash,"premature settlement rejected even on a win")
   var saved=b.snapshot()
   b.leave();b.restore(bytes_to_var(var_to_bytes(saved)))
   check(not b.contract.is_empty() and b.contract.shift.night.lost==1 and Cards.count_home(b.contract.shift)==target,"recover unfinished watch")
   b.open();s=b.contract.shift;n=s.night
   n.outside=true
   while not n.finished:
    N.tick(n,0.5)
    if N.active(n) and not (miss and n.index==1):
     check(N.intercept(n,"dogs" if n.dogs<=0 else "bang"),"intercept later thieves")
   var expected=maxi(0,roundi(target*100./52)-20*(2 if miss else 1))
   var stale=b.snapshot()
   b.guard_action("morning");b.guard_action("morning")
   check(g.money==cash+expected and b.contract.is_empty(),"exact one-shot payment")
   check(b.screen.page=="receipt","statement shown")
   b.leave();b.restore(stale)
   check(b.contract.is_empty() and g.money==cash+expected,"expired shift cannot be reloaded for another payment")
   print("Settlement ",target,"/52, losses ",n.lost," paid ",g.money-cash)
 print("Guard payroll ",checks," checks, ",failures," failures.")
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
