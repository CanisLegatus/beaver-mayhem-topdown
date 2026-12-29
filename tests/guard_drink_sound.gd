extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
## Use the real 3D shift table, not a stand-alone soundboard.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Cards=preload("res://scripts/jobs/freecell.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
var failures:=0
var checks:=0
var allowed:=true
var window_open:=false
var warning:=false
var events:Array[StringName]=[]
var capture:=""
var paid:=false
var one_photo:=false

func _initialize()->void:_test.call_deferred()

func _test()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=")
  elif arg=="paid":paid=true
  elif arg=="one_photo":one_photo=true
 paid=paid or not capture.is_empty()
 root.size=Vector2i(960,540)
 var hand:=Cards.create(11)
 hand.night=Night.create(11)
 var table:=Table.new()
 # Current paid watch includes the physically mounted tea counter, supplies,
 # check-in and current blank desk. Legacy mode remains covered headlessly.
 if paid:
  hand=Night.create_shift(0,11)
  table.supply_stock=Stock.fresh()
  table.durak_wallet=[func():return 50,func(_delta):return true] as Array[Callable]
 root.add_child(table)
 table.setup(hand,func(_action):pass,false)
 table.set_process(false)
 await process_frame
 if paid:_check(Context.checked_in(table),"actual paid-watch check-in")
 var tea:Node3D=table.tea
 # Isolate real audio/touch from the separate stochastic outage fixture.
 table.power_grid.state.recovery=table.power_grid.RECOVERY_S
 if not capture.is_empty():
  table.toggle_guard_breaker("breaker_8")
  table.toggle_guard_breaker("breaker_7")
  table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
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
 _check(tea.chosen=="tea","ordinary tea, independent of coffee")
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
 await _shot(table,"01-cup-on-table")
 await _tap(table.head_look.primary)
 _advance(table,.35)
 await _shot(table,"02-cup-lift")
 _check(not a.action.playing and tea.cup.position.y>tea.CUP.y,"cup begins lifting before sip audio")
 _advance(table,.32)
 _check(a.action.playing and a.cue==&"sip","real slurp at mouth contact")
 var lip:Vector3=table.camera.to_local(tea.cup.to_global(Vector3(0,.086,.04)))
 _check(lip.z<-.10 and lip.z>-.32 and lip.y<-.01 and lip.y>-.22 and Rect2(Vector2.ZERO,Vector2(table.viewport.size)).has_point(table.camera.unproject_position(tea.cup.to_global(Vector3(0,.086,.04)))),"real model lip is close to eye, below view, outside near clip")
 _check(tea.amount==1. and tea.busy(),"sip has not granted energy or consumed resources before completion")
 var start_take:AudioStream=a.action.stream
 _check(start_take.get_length()>=2.0 and start_take.get_length()/a.action.pitch_scale<tea.DrinkSound.SIP_RELEASE-tea.DrinkSound.SIP_CONTACT,"recorded sip fits contact interval without cutting tail")
 var seen:Dictionary={}
 for i in 25:
  var take:int=a._alternate(&"sip",a.SIP_TAKES.size())
  seen[take]=true
 _check(seen.size()==3,"all three independently recorded variations are available")
 var old_pose:Transform3D=table.camera.transform
 table.camera.rotate_y(.32)
 tea.update_sip_pose()
 var turned:Vector3=table.camera.to_local(tea.cup.to_global(Vector3(0,.086,.04)))
 _check(turned.distance_to(lip)<.04,"cup follows a look turn without camera teleport")
 table.camera.transform=old_pose
 tea.update_sip_pose()
 _advance(table,.85)
 _check(tea.phase=="sip" and tea.cup.position.distance_to(tea.CUP)>.15 and (a.action.playing or not capture.is_empty()),"still sipping at 1.5 seconds, not a snap")
 await _shot(table,"03-drinking")

 allowed=false
 await process_frame
 _check(not a.action.playing,"mute/focus gating stops an active sip immediately")
 _advance(table,2.18)
 await _shot(table,"04-cup-return")
 _check(tea.amount>.55 and tea.amount<.75 and not a.action.playing and tea.cup.position.is_equal_approx(tea.CUP),"muting leaves real drinking/amount unchanged")
 allowed=true
 _advance(table,.1)
 _check(events==[&"boil",&"pour",&"sip"],"returning focus does not replay old cues")
 _check(Context.focus(table,Context.drink_target(table)),"physical drink context")
 await _tap(table.head_look.primary)
 _advance(table,.66)
 _check(events.count(&"sip")==2 and a.action.playing,"next independent drink plays once")
 var before_cancel:float=tea.amount
 tea.cancel_sip()
 _check(tea.phase=="" and tea.cup.position.is_equal_approx(tea.CUP) and tea.amount==before_cancel and not a.action.playing,"interruption restores same cup, no duplicate consumption")
 # Exercise the same three-sip transaction for brewed coffee without rerunning
 # its separate four-second pour/QTE test suite.
 tea.served="coffee";tea.amount=1.;tea.coffee.phase="ready";tea.coffee.elapsed=1.
 table.attention.state.energy=.22
 var before_clock:float=table.night.seconds
 for i in 3:
  _check(Context.focus(table,"cup"),"physical coffee cup target")
  await _tap(table.head_look.primary)
  _advance(table,tea.DrinkSound.SIP_TOTAL+.01)
 _check(tea.amount==0. and tea.coffee.phase=="idle" and table.attention.state.energy>=.999 and table.night.seconds>before_clock+10.,"full coffee restores 100%, time runs, three distinct transactions")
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

func _shot(table:Control,stem:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless" or (one_photo and stem!="03-drinking"):return
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 await process_frame
 RenderingServer.force_draw(false)
 await process_frame
 RenderingServer.force_draw(false)
 var pic:Image=table.viewport.get_texture().get_image()
 _check(pic!=null and not pic.is_empty() and pic.save_png(capture.path_join(stem+".png"))==OK,"native photo "+stem)
 table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
