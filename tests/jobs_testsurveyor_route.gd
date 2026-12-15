extends "res://tests/jobs_testall.gd"
const Survey=preload("res://scripts/jobs/survey_shift.gd")

func _run():
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 b.hiring=C.LIST.keys() # Internal catalogue fixture, not a launch menu.
 await start("surveyor")
 var s=b.contract.shift
 var path=Survey.proof(s)
 var money=g.money
 await action(Survey.N+path[0])
 await action(Survey.COARSE)
 check(s.energy==4,"touch committed a measurement")
 var readout=var_to_bytes(s.samples)
 b.leave()
 var save=Save.new()
 var slot="user://jobs-surveyor-route.dat"
 check(save.save_game(g,slot)==OK and save.load_game(g,slot)==OK,"campaign save")
 g.resume();await process_frame
 b.open();await process_frame
 s=b.contract.shift
 check(var_to_bytes(s.samples)==readout and s.energy==4,"battery and observations persisted")
 root.size=Vector2i(1200,540);touch=false;await process_frame
 await action(Survey.N+path[1]);await action(Survey.PRIMARY)
 var bad=(s.target+1)%Survey.N
 while bad in s.beacons:bad=(bad+1)%Survey.N
 await action(bad);await action(Survey.PEG)
 check(bad in s.history and s.errors==1 and g.money==money,"one failed peg, recover and no payout")
 await action(s.target);await action(Survey.PEG)
 check(b.contract.is_empty() and g.money==money+C.wage("surveyor")-2,"paid exact once and deducted error")
 b.action(Survey.PEG)
 check(g.money==money+C.wage("surveyor")-2,"duplicate payout blocked")
 print("Survey route ",checks," checks, ",failures," failures. Inputs: ",presses,", minimum button ",minimum)
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
