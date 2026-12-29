extends "res://tests/guard_durak_hand_profile_r25.gd"
const Fixture=preload("res://tests/guard_context_fixture.gd")
func _test()->void:
 root.size=Vector2i(640,360)
 var g:=Game.new();root.add_child(g);await process_frame
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 await click(g.view.panel.get_node("GuardShiftLab"))
 var t:Control=g.view.guard_lab.screen.content
 while t.has_meta("guard_warming"):await process_frame
 if not Fixture.checked_in(t):printerr("FAIL checkin");quit(2);return
 var legacy:Callable=func():
  t._make_guard_overlay("receipt",Rect2(210,38,540,464),t.GOLD)
  t._guard_overlay_label("РАСЧЁТ ЗА СМЕНУ",Rect2(24,12,492,36),26,t.GOLD)
  var note=t._guard_overlay_label(t.Payroll.receipt(t.night),Rect2(24,54,492,340),17,t.PAPER)
  note.vertical_alignment=VERTICAL_ALIGNMENT_TOP
  note.add_theme_constant_override("line_spacing",1)
  t._guard_overlay_button("Закрыть ведомость",Rect2(247,402,269,48),t.close_guard_overlay)
  t._set_notice("Утренний расчёт получен.",t.AQUA)
  t._refresh_watch()
 var sig:Callable=func():
  var rows:=[]
  for c:Control in t.guard_overlay.get_children():
   rows.append([c.text,c.get_rect(),c.get_theme_font_size("font_size")])
  return [t.guard_overlay.get_rect(),rows]
 var samples:Array[int]=[];var old:Array[int]=[]
 for i in 12:
  # The actual receipt must also update changed numerical values.
  t.night[t.Payroll.KEY].goods=i*73
  var signatures:=[]
  for j in 2:
   var before:bool=(i+j)%2==0
   var us:=sample("",legacy if before else t._show_guard_receipt)
   if before:old.append(us)
   else:samples.append(us)
   signatures.append(sig.call())
   if not t.close_guard_overlay() or t.guard_overlay_open():printerr("FAIL modal");quit(2);return
   await process_frame
  if signatures[0]!=signatures[1]:printerr("FAIL receipt parity ",signatures);quit(2);return
 print("RECEIPT_R25 12/12 parity before=",distribution(old)," after=",distribution(samples))
 g.queue_free();await process_frame;await process_frame;quit()
