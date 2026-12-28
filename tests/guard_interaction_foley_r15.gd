extends "res://tests/guard_walk_runtime.gd"
var props
var events:Array=[]
func _cue(key:String,index:int,at:Vector3)->void:
 events.append([key,index,at])
func names()->Array:return events.map(func(c):return c[0])
func _test()->void:
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 while table.has_meta("guard_warming"):await process_frame
 head=table.head_look;flow=table.supply;walker=head.walk;props=flow.props
 g.sound.muted=false;table.sound.set_focused(true)
 props.interaction_cue.connect(_cue)
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(2);return
 check(names()==["terminal"],"successful physical check-in emits terminal click")
 events.clear()
 for key:String in props.INTERACTION_CUES:
  for id:String in props.INTERACTION_CUES[key]:
   var clip:AudioStreamOggVorbis=props.sound_cache.get(id)
   check(is_instance_valid(clip) and not clip.loop,"preloaded discrete cue "+key+" "+id)
 # Start seated using the real activity, then stand and sit via the actual walker.
 if walker.active:
  walker._reset_motion(walker.STAND)
  walker.sit();await wait(1.5)
 events.clear()
 walker.stand_up();await wait(1.15)
 check(walker.active and names()==["cloth","chair_stand"],"chair stand: cloth and weight release only once")
 walker._reset_motion(walker.STAND)
 walker.sit();await wait(1.5)
 check(not walker.active and names()==["cloth","chair_stand","cloth","chair_sit"],"seat contact on real sitting")
 events.clear()
 props.animate_action("ammo");await wait(.58)
 props.animate_action("ammo");await wait(.58)
 props.animate_action("close");await wait(.48)
 check(names()==["drawer_open","drawer_close_move","drawer_contact"],"drawer open, movement, actual closing contact")
 events.clear();props.animate_action("close");await wait(.45)
 check(events.is_empty(),"no sound for already closed props")
 props.animate_action("water");await wait(.78);props.animate_action("close");await wait(.5)
 check(names()==["jug_move","jug_set"],"jug movement and physical setdown")
 events.clear()
 check(is_instance_valid(props.sound_cache.get("dial")) and props.sound_cache.dial.resource_path.ends_with("phone_dial.ogg") and not props.sound_cache.dial.loop,"real mechanical dial preloaded, not generic latch")
 props.animate_action("phone");await wait(.95);props.animate_action("phone_hangup");await wait(.4)
 check(names()==["phone_hangup"],"physical handset hangup once")
 events.clear()
 for i in range(4):
  check(table.toggle_guard_breaker("breaker_%d"%i),"successful real breaker toggle")
  await wait(.28)
 check(events.map(func(c):return c[1])==[0,1,2,0],"three breaker recording variants rotate without repetition")
 check(props.interaction_voices.breaker.bus==props.outside_audio_bus,"breaker cue spatial acoustic bus")
 events.clear()
 table.tea.heating=false;table.tea.heat=0.;table.tea.cups_left=1;table.tea.amount=0.
 table._tea_action()
 check(table.tea.heating and names()==["kettle_switch"],"actual kettle starts with thermostat click")
 table._tea_action()
 check(not table.tea.heating and names()==["kettle_switch","kettle_switch"],"actual kettle manual stop clicks")
 events.clear()
 table.set_guard_power_available(false)
 table._switch_guard_view("diagnostic",false);await wait(.8)
 table._diagnostic_action();await wait(.12)
 table.attention.update(8.);table._refresh_diagnostic()
 var masks:PackedInt32Array=table.attention.sequence.duplicate()
 check(names()==["repair_open"],"actual repair lid uses distinct recorded metal box opening")
 for mask in masks:
  for i in 3:
   if mask&(1<<i):table._diagnostic_select(i)
  table._diagnostic_enter()
  await wait(.05)
 check(table.power_available and names().has("button") and names().back()=="repair_close","physical repair sequence clicks and small metal lid closes")
 print("GUARD_INTERACTION_FOLEY_R15 ",checks-failure,"/",checks)
 quit(0 if failure==0 else 1)
