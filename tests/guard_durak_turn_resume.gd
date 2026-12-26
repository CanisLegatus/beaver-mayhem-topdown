extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
# Close during the dog's decision, wait past the deadline and return repeatedly.
# The same dog must move exactly once; real V4 input and game rules are used.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Cards=preload("res://scripts/jobs/freecell.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Rules=preload("res://scripts/minigames/guard_durak_rules.gd")
var fail:=0
var checks:=0
var dog_moves:=0
func _initialize()->void:_run.call_deferred()
func _check(v:bool,msg:String)->void:
 checks+=1
 if not v:fail+=1;printerr("FAIL Durak return: ",msg)
func _tap(button:Button)->void:
 for down in [true,false]:
  var e:=InputEventScreenTouch.new()
  e.index=5;e.pressed=down;e.position=button.get_global_rect().get_center()
  root.push_input(e,true);await process_frame
func _button(parent:Node,caption:String)->Button:
 if parent is Button and parent.text==caption and parent.is_visible_in_tree():return parent
 for ch in parent.get_children():
  var b:=_button(ch,caption)
  if b:return b
 return null
func _open(t:Control)->void:
 _check(Context.focus(t,"dog"),"context selected real Zhuchka")
 await _tap(t.head_look.primary)
func _close(t:Control)->void:
 var b:=_button(t.durak_panel,"Отложить")
 _check(is_instance_valid(b),"visible control pauses the retained game")
 if b:await _tap(b)
 await create_timer(.62).timeout
func _run()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 var shift:=Cards.create(11)
 shift.night=Night.create(11)
 var t:=Table.new();root.add_child(t);t.setup(shift,func(_action):pass,false);await process_frame
 await _open(t)
 var p=t.durak_panel
 # Seed a dog-first deal with cold rules; action still travels through the real UI.
 var seed_id:=0
 var probe:=Rules.new();probe.begin(seed_id)
 while probe.turn()!=Rules.DOG:
  seed_id+=1;probe.begin(seed_id)
 p.close_game();p._start(seed_id);p.open_game()
 p.action_committed.connect(func(by_dog:bool,_a:StringName,_s:int,_gain:bool,_r:StringName,_wait:bool):
  if by_dog:dog_moves+=1)
 var hands:Array=p.rules.hands.duplicate(true)
 await _close(t)
 await create_timer(.62).timeout
 _check(dog_moves==0 and hands==p.rules.hands and not p.visible,"no hidden dog move after its cancelled decision")
 await _open(t);await _close(t);await _open(t)
 _check(p.visible and dog_moves==0 and hands==p.rules.hands,"repeated look-away immediately restores frozen state")
 await create_timer(1.05).timeout
 _check(dog_moves==1 and p.rules.turn()==Rules.HUMAN and p.rules.table.size()==1,"after the repeated resume exactly one dog attack commits")
 p.rules.result="draw";t.zhuchka_link.behavior.ended_round=true;p.close_game()
 _check(not t.zhuchka_link.behavior.playing,"closed completed deal releases the seat")
 print("Durak resumed exactly once: ",checks-fail,"/",checks)
 t.queue_free();await process_frame;quit(1 if fail else 0)
