extends "res://tests/jobs_test.gd"
# Start via the ordinary board. This contract test positions at each real portal;
# jobs_testwalk and jobs_service_walk separately prove continuous street movement.
func _run():
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 for id in C.HIRING:
  if id=="guard" and b.nearest(id,g.player.position).is_empty():
   printerr("Missing guard post");failures+=1;continue
  touch=bool(C.LIST.keys().find(id)%2)
  await start(id)
  if b.contract.is_empty():quit(1);return
  var canvas=b.screen.content
  var balance=g.money
  var work_page=b.screen.page
  var key="Правила" if id=="guard" else "Книга"
  if id=="baker":
   var grab=canvas.get_children().filter(func(node):return node is Button and node.get_meta("shift_action",-1)==0)
   if not grab.is_empty():await tap(grab.front().get_global_rect().get_center());canvas=b.screen.content
  await press(key)
  var book=b.screen.manual
  if not is_instance_valid(book):
   printerr("Manual inaccessible ",id);quit(1);return
  var frozen=var_to_bytes(b.snapshot())
  check(not b.screen.can_process() and book.can_process() and book.is_visible_in_tree(),"book has solo focus for "+id)
  check(book.book_style=="job_"+id and book.pages.size()==(9 if id=="guard" else 7),"correct title from live shift "+id)
  check(book.pages[0].contains("$%d"%C.wage(id)),"live salary "+id)
  await tap(book.get_global_rect().get_center())
  for i in 76:await process_frame
  check(book._reading or book._opening,"cover can open "+id)
  check(frozen==var_to_bytes(b.snapshot()) and balance==g.money,"reading doesn't spend any actions, change timers or pay "+id)
  await tap(book._close.get_global_rect().get_center())
  check(not is_instance_valid(b.screen.manual) and b.screen.can_process(),"reader closed "+id)
  check(b.screen.page==work_page and b.screen.content==canvas and b.contract.id==id,"same instance "+id)
  await press("К смене")
  await press("Бросить смену");await press("Вернуть заказ")
  check(b.contract.is_empty() and g.money==balance,"cancel without pay "+id)
  print("GUIDE ",id," ",checks," checks, ",failures," failures.")
 print("Working readers ",checks," checks, ",failures," failures.")
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
