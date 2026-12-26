extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
## Use the real 3D shift table, not a stand-alone soundboard.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Cards=preload("res://scripts/jobs/freecell.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
var failures:=0
var checks:=0
var allowed:=true
var window_open:=false
var warning:=false
var events:Array[StringName]=[]

func _initialize()->void:_test.call_deferred()

func _test()->void:
 root.size=Vector2i(960,540)
 var hand:=Cards.create(11)
 hand.night=Night.create(11)
 var table:=Table.new()
 table.setup(hand,func(_action):pass,false)
 root.add_child(table)
 table.set_process(false)
 await process_frame
 var tea:Node3D=table.tea
 # This fixture drives the same mounted Foley while simulating the host controls.
 var a:Node=tea.foley
 a.enabled=func():return allowed
 a.outside=func():return window_open
 a.warning=func():return warning
 a.started.connect(func(cue):events.append(cue))
 _check(not a.boil.playing and events.is_empty(),"cold/off kettle silent")
 _check(Context.focus(table,Context.drink_target(table)),"physical drink context")
 await _tap(table.head_look.secondary)
 _check(tea.chosen=="coffee","real touch selected coffee")
 _check(Context.focus(table,Context.drink_target(table)),"physical drink context")
 await _tap(table.head_look.secondary)
 _check(tea.chosen=="tea","ordinary kettle Foley is exercised with free tea")
 _check(Context.focus(table,Context.drink_target(table)),"physical drink context")
 await _tap(table.head_look.primary)
 _advance(table,16.6)
 _check(a.boil.playing and events==[&"boil"] and tea.heating,"boiling loop starts as kettle heats without stacking")
 _check(tea.steam_nodes.any(func(puff):return puff.visible),"steam follows real kettle heat")
 var body:float=a.boil.volume_db
 warning=true
 _advance(table,.02)
 _check(a.boil.volume_db<body-11.5,"boil is ducked for lookout cue")
 warning=false;window_open=true
 _advance(table,.02)
 _check(a.boil.volume_db<body-9.5,"yard view hears a quieter indoor kettle")
 window_open=false
 _advance(table,1.58)
 _check(not tea.heating and events.count(&"boil")==1,"thermostat stops heating, no second loop")
 _advance(table,.21)
 _check(not a.boil.playing and tea.heat>.95,"boiling sound fades out while residual heat stays")
 _check(Context.focus(table,Context.drink_target(table)),"physical drink context")
 await _tap(table.head_look.primary)
 _advance(table,.24)
 _check(tea.kettle.position.y>tea.KETTLE.y+.06 and tea.kettle.rotation.z<-.30,
  "kettle is physically lifted and tilts before the stream")
 _check(not tea.stream.visible and not a.action.playing,"no pour sound before water leaves the kettle")
 _advance(table,.15)
 _check(tea.stream.visible and a.action.playing and a.cue==&"pour","stream and poured-water sound begin together")
 _advance(table,.72)
 _check(not tea.stream.visible and not a.action.playing and events.count(&"pour")==1,
  "pour is short, plays once and stops as the stream ends")
 _advance(table,.32)
 _check(tea.kettle.position.is_equal_approx(tea.KETTLE) and tea.amount==1. and tea.served=="tea",
  "kettle returns to base and cup contains tea")
 _check(Context.focus(table,Context.drink_target(table)),"physical drink context")
 await _tap(table.head_look.primary)
 _advance(table,.17)
 _check(not a.action.playing and tea.cup.position.y>tea.CUP.y,"cup begins lifting before sip audio")
 _advance(table,.11)
 _check(a.action.playing and a.cue==&"sip","one short slurp at cup contact")
 allowed=false
 await process_frame
 _check(not a.action.playing,"mute/focus gating stops an active sip immediately")
 _advance(table,.65)
 _check(tea.amount>.55 and tea.amount<.75 and not a.action.playing,"muting leaves real drinking/amount unchanged")
 allowed=true
 _advance(table,.1)
 _check(events==[&"boil",&"pour",&"sip"],"returning focus does not replay old cues")
 _check(Context.focus(table,Context.drink_target(table)),"physical drink context")
 await _tap(table.head_look.primary)
 _advance(table,.26)
 _check(events.count(&"sip")==2 and a.action.playing,"next independent drink plays once")
 table.queue_free()
 # Let the dummy mixer drain commands enqueued by the accelerated fixture.
 for _cleanup in 4:
  OS.delay_msec(30)
  await process_frame
 _check(not is_instance_valid(a),"leaving table frees all its Foley players")
 print("Guard drink Foley: ",checks," checks, ",failures," failures. Events: ",events)
 quit(1 if failures>0 else 0)

func _advance(table:Control,span:float)->void:
 var pieces:=ceili(span/.02)
 for _step in pieces:table._process(span/float(pieces))

func _tap(control:Button)->void:
 Input.emulate_mouse_from_touch=false
 for pressed:bool in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=control.get_global_rect().get_center()
  event.index=3;event.pressed=pressed
  root.push_input(event,true);await process_frame

func _check(ok:bool,what:String)->void:
 checks+=1
 if ok:print("PASS: ",what)
 else:failures+=1;printerr("FAIL: ",what)
