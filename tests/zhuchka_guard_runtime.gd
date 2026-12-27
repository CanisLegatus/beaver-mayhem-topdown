extends SceneTree
# Journey through the shipped controls, not synthetic animation triggers alone.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const FreeCell=preload("res://scripts/jobs/freecell.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Context=preload("res://tests/guard_context_fixture.gd")

var checks:=0
var failures:=0
var cues: Array[StringName]=[]
var actions: Array=[]
var t:Control

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL Zhuchka runtime: "+what)

func _frames(n:=3)->void:
 for _i in range(n):await process_frame

func _tap(at:Vector2)->void:
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=at;event.pressed=pressed;event.index=4
  root.push_input(event,true)
  await process_frame
 await _frames()

func _button(btn:Button)->void:
 _check(btn.visible and not btn.disabled,"available touch control: "+btn.text)
 await _tap(btn.get_global_rect().get_center())

func _step(s:float)->void:
 for _i in range(ceili(s/.05)):t._process(.05)

func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 var shift:=FreeCell.create(4482)
 shift.night=preload("res://tests/guard_raid_fixture.gd").with_visit_after_opening(4482)
 if shift.night.is_empty():quit(1);return
 t=Table.new();t.setup(shift,func(command:String):actions.append(command),false)
 root.add_child(t);await _frames()
 var b:Node=t.zhuchka_link.behavior
 t.zhuchka_link.performance_cue.connect(func(name:StringName,_s:float):cues.append(name))
 _check(Context.focus(t,"kettle"),"actual kettle context")
 await _button(t.head_look.primary)
 _check(t.tea.heating and cues.count(&"ear_right")==1,"actual kettle button toggles heat and one ear reacts")
 var elapsed:float=shift.night.seconds
 _step(7.)
 _check(not t.dog_view and shift.night.seconds>elapsed+6.9 and cues.has(&"blink"),"watch and ambient life continue away from the character")
 _check(Context.focus(t,"dog"),"actual dog context")
 await _button(t.head_look.secondary)
 _check(cues.count(&"pet")==1 and not is_instance_valid(t.durak_panel),"physical pet action is separate from the card game")
 await _button(t.head_look.secondary)
 _check(cues.count(&"pet")==1,"repeat touch during pleasurable hold does not restart the action")
 await _button(t.head_look.primary)
 _check(t.durak_panel.visible and b.playing and t.cozy.dog.travel_active(),"Durak button summons the physical dog")
 await create_timer(4.2).timeout
 _check(t.cozy.dog.pose_name==&"sitting" and t.cozy.dog.global_position.distance_to(t.zhuchka_link.route_marks[&"table"])<.01,"real dog sits at its game stand before paw cues")
 # When opening a player-first deal, start a legal move through the real card.
 if t.durak_panel.rules.turn()==0:
  for card in t.durak_panel._cards.get_children():
   if card is Button and not card.disabled:
    await _button(card);break
 await create_timer(.62).timeout
 _step(3.)
 _check(cues.has(&"card_paw") or cues.has(&"card_sigh"),"successful real rules action emits paw or pickup, not just clicking")
 var time:float=shift.night.seconds
 var alarm:bool=preload("res://tests/guard_raid_fixture.gd").advance_to_first_alarm(t,shift.night)
 _check(alarm and b.alert and b.playing and t.durak_panel.visible and shift.night.seconds>time,"real outside warning interrupts gaze without changing rules or watch")
 _check(Context.window(t),"quick context gesture looks into yard")
 _check(not b.playing and t.durak_tray.visible and not t.durak_panel.visible and shift.night.outside and t.durak_panel.has_live_deal(),"dog returns to bed when checking yard; deal stays intact")
 await _button(t.dogs_button)
 _step(.2)
 _check(not b.alert and shift.night.stage=="flee","the legacy dogs interception remains independently valid")
 _step(Night.DURATION-float(shift.night.seconds)+1.2)
 _check("morning" in actions and not b.live,"morning ends both shift and behavior")
 print("Zhuchka guard runtime: ",checks-failures,"/",checks)
 t.queue_free();await _frames()
 quit(1 if failures>0 else 0)
