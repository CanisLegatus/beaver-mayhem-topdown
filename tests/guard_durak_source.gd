extends SceneTree
# Diagnostic assertions are presentation-only. The Linux worker uses the same process bridge as Android.
const Game=preload("res://scripts/game.gd")
const Gate=preload("res://scripts/jobs/guard_lab_gate.gd")
const DurakPanel=preload("res://scripts/minigames/guard_durak_panel.gd")
const Bridge=preload("res://scripts/minigames/guard_foolfish_process.gd")
const Rules=preload("res://scripts/minigames/guard_durak_rules.gd")
var checks:=0
var failures:=0

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL guard Durak source: ",what)
 return ok

func _click(button:Button)->void:
 var at:=button.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.button_index=MOUSE_BUTTON_LEFT;event.position=at;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
 await process_frame

func _opening(panel:Control,bridge:RefCounted)->void:
 panel.close_game()
 panel._start(88)
 panel.rules.attacker=Rules.DOG
 panel.rules.defender=Rules.HUMAN
 panel._foolfish._bridge=bridge
 panel.open_game()

func _run()->void:
 root.size=Vector2i(960,540)
 var ordinary:=DurakPanel.new();root.add_child(ordinary)
 ordinary.open_game(88)
 _check(ordinary._move_source==null,"ordinary card screen never creates diagnostic label, even with editor feature flag")
 ordinary.queue_free()
 var enabled:=Gate.enabled()
 if enabled:
  var g:=Game.new();root.add_child(g);await process_frame
  var front=g.view.panel.get_node("FrontMenu")
  await _click(front.actions.Districts)
  await _click(g.view.panel.get_node("GuardShiftLab"))
  var table=g.view.guard_lab.screen.content
  await _click(table.dog_button);await _click(table.durak_button)
  var panel:Control=table.durak_panel
  if not _check(is_instance_valid(panel) and panel.visible and panel._move_source!=null,"real lab card button mounts byline"):
   quit(1);return
  _check(panel._move_source.mouse_filter==Control.MOUSE_FILTER_IGNORE,"passive line cannot capture card clicks")
  var path:=OS.get_environment("BEAVER_TEST_FOOLFISH_WORKER")
  if not path.is_empty():
   var worker:=Bridge.new(path)
   _opening(panel,worker)
   _check(worker._pid>0 and panel._move_source.text=="Ожидание хода","a real running worker is not a committed recommendation")
   # Close while search is in flight, then wait beyond its original deadline.
   panel.close_game()
   await create_timer(.62).timeout
   _check(worker._pid<0 and panel.rules.table.is_empty() and panel._move_source.text=="Ожидание хода",
    "cancelled native search cannot play or report a stale move")
   panel.open_game()
   await create_timer(.68).timeout
   _check(panel.rules.table.size()==1 and panel.rules.hands[Rules.DOG].size()==5 and
    panel._move_source.text=="FoolFish: ход принят","native recommendation is attributed only after legal execution")
   panel.close_game();panel.open_game()
   _check(panel._move_source.text=="FoolFish: ход принят","same deal retains its last committed source after returning")
  else:print("Guard Durak source native host: not exercised (no worker path)")
  var probe:=ProjectSettings.globalize_path("res://tests/fixtures/foolfish-process-probe.sh")
  for fault in ["missing","malformed","hang"]:
   OS.set_environment("BEAVER_FOOLFISH_FAULT",fault)
   _opening(panel,Bridge.new("" if fault=="missing" else probe))
   _check(panel._move_source.text=="Ожидание хода","new deal resets the previous badge")
   var expected:Dictionary=panel.rules.dog_move()
   await create_timer(.68).timeout
   _check(panel._move_source.text=="Локальные правила: резерв" and panel.rules.table.size()==1 and
    panel.rules.table[0][0]==expected.card,"fallback is attributed to the move actually played: "+fault)
  OS.unset_environment("BEAVER_FOOLFISH_FAULT")
  panel.close_game();panel._start(88)
  panel.rules.attacker=Rules.DOG;panel.rules.defender=Rules.HUMAN
  panel.rules.hands[Rules.DOG].resize(1)
  _check(panel.rules.legal(Rules.DOG).size()==1,"only one legitimate move in forced-turn fixture")
  panel.open_game();await create_timer(.68).timeout
  _check(panel.rules.table.size()==1 and panel._move_source.text=="Вынужденный ход","forced turn never claimed as FoolFish")
  g.queue_free()
  await process_frame
  # The headless mixer still owns stopped menu/guard sounds for a few frames.
  await create_timer(.24,true,false,true).timeout
 print("Guard Durak source [feature=",enabled,"]: ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
