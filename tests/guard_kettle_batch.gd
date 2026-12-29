extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
# Drive the actual shift desk through non-emulated Android touch events.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Cards=preload("res://scripts/jobs/freecell.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
var checks:=0
var failures:=0
var table:Control
func _initialize()->void:_test.call_deferred()
func _check(v:bool,msg:String)->void:
 checks+=1
 if not v:failures+=1;printerr("FAIL kettle batch: "+msg)
func _tap(button:Button)->void:
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=button.get_global_rect().get_center();event.pressed=pressed;event.index=3
  root.push_input(event,true);await process_frame
func _drink()->void:
 _check(Context.focus(table,Context.drink_target(table)),"context points to physical cup or kettle")
 await _tap(table.head_look.primary)
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 var shift:=Cards.create(11)
 shift.night=Watch.create(11)
 table=Table.new();table.setup(shift,func(_action):pass,false);root.add_child(table)
 table.set_process(false);await process_frame
 var tea:Node=table.tea
 await _drink()
 tea.advance(18.1);table._refresh_watch()
 for remaining:int in [2,1,0]:
  await _drink()
  _check(tea.phase=="pour" and tea.cups_left==remaining,"one pour consumes one serving")
  tea.advance(1.4);table._refresh_watch()
  for _sip in 3:
   await _drink();tea.advance(3.75);table._refresh_watch()
  _check(tea.amount<.05 and tea.cups_left==remaining and tea.served=="tea","three real sips empty the cup, not kettle")
 _check(tea.caption()=="Долить и греть" and not tea.heating,"explicit empty-kettle prompt")
 await _drink()
 _check(tea.heating and tea.heat==0. and tea.cups_left==3 and tea.phase=="" and tea.amount<.05,"fourth cup starts fresh cold batch")
 tea.advance(9.0);table._refresh_watch()
 _check(tea.heating and tea.heat>.4 and tea.heat<.6 and tea.amount<.05,"new water takes a full heating cycle")
 tea.advance(9.1);tea.advance(90.);table._refresh_watch()
 _check(tea.caption()=="Налить чай" and tea.cups_left==3,"water remains pourable across a 90-second break")
 tea.advance(91.);table._refresh_watch()
 _check(not tea.heating and tea.caption()=="Подогреть" and tea.cups_left==3,"water also cools if nobody pours")
 table.attention.state.stress=0.0 # isolate warming from the independent outage test
 await _drink();tea.advance(18.1);table._refresh_watch();await _drink();tea.advance(1.4)
 _check(tea.served=="tea" and tea.amount==1. and tea.cups_left==2,"reheated water pours normally")
 print("Guard kettle batches: ",checks-failures,"/",checks)
 table.queue_free();await process_frame;quit(1 if failures>0 else 0)
