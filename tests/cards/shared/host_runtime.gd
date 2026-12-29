extends SceneTree
const Host=preload("res://scripts/cards/shared/host.gd")
const Store=preload("res://scripts/cards/shared/store.gd")
const Registry=preload("res://scripts/cards/shared/registry.gd")
var checks:=0
var failures:=0
var money:=100
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL HOST ",msg)
func _initialize()->void:_test.call_deferred()
func mount(data:Dictionary,kind:String)->Control:
 var h:=Host.new();h.setup(data,"qa",kind,[func():return money,func(delta:int):
  if money+delta<0:return false
  money+=delta;return true])
 root.add_child(h);h.size=Vector2(920,510);return h
func wait_game(h:Control)->void:
 var started:=Time.get_ticks_msec()
 while h._page!="game" and Time.get_ticks_msec()-started<5000:await process_frame
func _test()->void:
 root.size=Vector2i(960,540)
 var profile:=Store.fresh()
 var h:=mount(profile,"solo");await process_frame
 ck(h._page=="catalog" and h.catalog.games.size()==10,"actual catalog filters solo")
 h.catalog.chosen.emit("freecell","classic","solvable")
 await wait_game(h);ck(h._page=="game" and not h.session.data.is_empty(),"async real game opens")
 if h._page!="game":quit(1);return
 var actions:Array=h.session.observe(0).actions
 ck(not actions.is_empty(),"legal actions rendered")
 var old:Dictionary=h.session.snapshot()
 h.panel.action_requested.emit(actions[0]);await process_frame
 ck(h.session.data.moves==1,"legal action through panel signal")
 h.panel.book_requested.emit("encyclopedia");await process_frame
 ck(h._page=="book" and h.session.data.moves==1,"reader does not reset party")
 h.reader.close_requested.emit();await process_frame
 ck(h._page=="game" and h.session.data.moves==1,"return from book resumes exact move")
 h.closed.connect(h.queue_free);h.panel.close_requested.emit();await process_frame
 var saved:=Store.restore(bytes_to_var(var_to_bytes(profile)))
 h=mount(saved,"solo");await process_frame
 ck(h._page=="game" and h.session.data.moves==1,"across actual host reopen")
 h.panel.undo_requested.emit();await process_frame
 ck(h.session.data.state==old.state,"shared undo exact")
 h.suspend();h.queue_free();await process_frame
 var p:=mount(saved,"multi");await process_frame
 ck(p.catalog.games.size()==7,"multi catalog filters seven games")
 p.catalog.chosen.emit("holdem","standard","random");await process_frame
 ck(p._page=="buyin" and money==100,"wallet untouched until explicit buy-in")
 p._start_async("holdem","standard","random",13,20);await wait_game(p)
 ck(p._page=="game" and money==80 and p.record.escrow==20,"one fictional buy-in")
 if p._page!="game":quit(1);return
 var count:=0
 while p.session.playing() and count<300:
  if p.session._human_turn():
   var choices:Array=p.session.observe(0).actions
   if not choices.is_empty():p.panel.action_requested.emit(choices[0])
  await process_frame;count+=1
 # A live interrupted hand is saved without refund or double charge.
 p.suspend();p.queue_free();await process_frame
 var before:=money
 p=mount(saved,"multi");await process_frame
 ck(p._page=="game" and money==before and p.record.escrow==20,"resume without duplicate wallet debit")
 p.suspend();p.queue_free();await process_frame
 print("CARDS HOST ",checks-failures,"/",checks);quit(int(failures>0))
