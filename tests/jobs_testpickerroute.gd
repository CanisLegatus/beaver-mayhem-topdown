extends "res://tests/jobs_testall.gd"
const Picker=preload("res://scripts/jobs/picker_shift.gd")
func _run():
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 b.hiring=C.LIST.keys() # Internal test fixture.
 await start("picker")
 var wallet=g.money
 var s=b.contract.shift
 var plan=Picker.score_plan(s,true).inputs
 var next=0
 while s.cart.is_empty() and next<plan.size():
  await action(plan[next]);next+=1
 check(not s.cart.is_empty() and s.sent.is_empty() and s.steps>0,"physical pickup before delivery")
 var destination:int=s.hero
 var parcel=s.cart.duplicate()
 var distance:int=s.steps
 var pick_again:int=plan[next-1]
 await action(Picker.UNDO)
 check(s.cart.is_empty() and s.hero==destination and s.steps==distance,"rollback real action")
 await action(pick_again)
 check(s.cart==parcel,"restocked undo")
 b.leave()
 var store=Save.new()
 var slot="user://jobs-picker-route.dat"
 check(store.save_game(g,slot)==OK and store.load_game(g,slot)==OK,"save/load loaded cart")
 g.resume();await process_frame;b.open();await process_frame
 s=b.contract.shift
 check(s.hero==destination and s.cart==parcel and s.steps==distance,"cart and position resumed")
 root.size=Vector2i(1200,540);touch=false;await process_frame
 for i in range(next,plan.size()):await action(plan[i])
 check(b.contract.is_empty() and s.sent.size()==6 and s.done and g.money==wallet+C.wage("picker"),"two manifests paid once")
 b.action(Picker.LOAD)
 check(g.money==wallet+C.wage("picker"),"no duplicate pay")
 print("Picker route ",checks," checks, ",failures," failures. Inputs: ",presses,", minimum button ",minimum)
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
