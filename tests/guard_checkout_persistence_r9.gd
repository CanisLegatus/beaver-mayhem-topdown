extends "res://tests/jobs_test.gd"
const Night=preload("res://scripts/jobs/guard_night.gd")
const Cards=preload("res://scripts/jobs/freecell.gd")
const Ledger=preload("res://scripts/jobs/guard_shift_ledger.gd")

func at_terminal(table:Control)->void:
 var head=table.head_look
 var walk=head.walk
 var at:=Vector3(.56,.032,-1.62)
 walk._reset_motion(at);walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=at+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(table.CHECKIN_TARGET-eye,Vector3.UP),eye)
 table.camera.transform=pose
 head.looking=true;head.wanted=pose;head._angles(pose.basis)
 table._refresh_watch()

func _run():
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 var site:Dictionary=b.nearest("guard",g.player.position)
 if site.is_empty():printerr("FAIL no guard site");quit(2);return
 await walk_fixture(site);b.open();b.sign_up("guard",site.id)
 if not is_instance_valid(b.screen) or b.contract.get("id")!="guard":printerr("FAIL actual guard contract");quit(2);return
 var table:Control=b.screen.content
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL campaign check-in fixture");quit(2);return
 var hand:Dictionary=b.contract.shift
 var n:Dictionary=hand.night
 var cash:int=g.money
 check(table._choose_guard_deal(2),"real campaign job starts certified expert deal")
 var proof:=Cards.certified_deal(hand.variant,2,1)
 table.deal_animation_left=0.
 var move:Array=proof.solution[0]
 table._activate(Vector2i(move[0],move[1]));table._activate(Vector2i(move[2],-1))
 var first:Dictionary=hand.duplicate(true)
 check(hand.moves==1 and not table._choose_guard_deal(0) and not table.guard_overlay_open(),"unfinished deal cannot reset")
 var saved:Dictionary=bytes_to_var(var_to_bytes(b.snapshot()))
 b.leave();b.restore(saved);b.open()
 table=b.screen.content
 hand=b.contract.shift;n=hand.night
 check(hand.cols==first.cols and hand.home==first.home and hand.free==first.free and hand.moves==1 and hand.level==2,"serialized board resumes exact same partial deal")
 check(not table._choose_guard_deal(0) and g.money==cash,"resume cannot be used to replace stalled deal")
 for m:Array in proof.solution.slice(1):
  table._activate(Vector2i(m[0],m[1]));table._activate(Vector2i(m[2],-1))
 check(hand.done and n[Ledger.KEY].credited==1 and Ledger.valid_deal(hand),"completes restored board and credits one win")
 n.raids=[[32,4,8,0,0,0,0],[200,4,8,5,5,0,0]]
 n.radio={};n.front_guard=false
 Night.tick(n,51.-n.seconds)
 check(n.lost==1,"one simulated real theft")
 Night.tick(n,200.-n.seconds)
 check(Night.free_shot(n,true) and not Night.free_shot(n,true),"one interception; no repeated premium")
 Night.tick(n,Night.duration(n)-n.seconds-.08)
 await create_timer(.15).timeout
 check(n.finished and table.checkout_waiting() and g.money==cash and int(b.completed.get("guard",0))==0,"timer does not pay after campaign resume")
 b.guard_action("checkout")
 check(g.money==cash and table.checkout_waiting(),"remote checkout rejected in settlement too")
 at_terminal(table)
 var expected:=Night.pay(hand)
 check(expected==87 and table.check_out() and g.money==cash+expected and b.completed.guard==1,"clock terminal pays rounded $87 once after one sixth loss")
 var after:Dictionary=bytes_to_var(var_to_bytes(b.snapshot()))
 b.leave();b.restore(after);b.open()
 table=b.screen.content
 var again:Dictionary=b.contract.shift.night[Ledger.KEY]
 check(again.checkout=="dialing" and g.money==cash+expected and b.completed.guard==1,"reload after checkout preserves the paid marker and phone")
 at_terminal(table)
 b.guard_action("checkout")
 check(not table.check_out() and g.money==cash+expected and b.completed.guard==1,"settlement remains idempotent after reload")
 print("Guard checkout R9 persistence ",checks-failures,"/",checks)
 g.queue_free();await process_frame;await process_frame
 quit(0 if failures==0 else 1)
