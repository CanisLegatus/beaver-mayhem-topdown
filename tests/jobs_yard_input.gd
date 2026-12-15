extends "res://tests/jobs_testall.gd"
func _run():
 Input.emulate_mouse_from_touch=true
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true)
 b=g.work_board
 b.hiring=C.LIST.keys() # Internal catalogue fixture, not a launch menu.
 for index in 4:
  var id="sorter" if index%2==0 else "dispatch"
  switch_input([2,0,1,3][index]);await process_frame
  print("ENTER ",id," ",root.size," ",("touch" if touch else "mouse"))
  await start(id)
  var cash=g.money
  var s=b.contract.shift
  if id=="dispatch":
   await action(2);await action(4);await action(5)
  else:
   await action(30)
   var pair=s.hint.duplicate()
   await action(pair[0]);await action(pair[1])
   while not s.fx.is_empty():await process_frame
   await action(31)
  if id=="dispatch":
   for move in s.proof:await action(move)
   await action(4)
   check(s.history.size()==7 and s.queues[0].size()+s.queues[1].size()==1,"undo with one empty approach")
   await action(s.proof.back())
   await action(6)
  else:await solve(id,s)
  check(b.screen.page=="receipt" and b.contract.is_empty(),"finished "+id)
  check(g.money>cash and g.money<=cash+C.wage(id),"pay "+id)
  var balance=g.money
  b.action(3)
  check(balance==g.money,"no second pay "+id)
  await press("На улицу")
  print("PAID ",id," $",balance-cash)
 print("Yard shifts ",checks," checks, ",failures," failures. Inputs: ",presses," minimum button ",minimum)
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
