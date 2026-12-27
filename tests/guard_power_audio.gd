extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func ck(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL power audio: ",what)
 else:print("PASS power audio: ",what)
func tap(button:Button)->void:
 if not is_instance_valid(button):return
 for pressed in [true,false]:
  var e:=InputEventScreenTouch.new();e.index=0;e.pressed=pressed;e.position=button.get_global_rect().get_center();root.push_input(e,true)
  await process_frame
func _run()->void:
 root.size=Vector2i(2048,921);Input.emulate_mouse_from_touch=true
 var g:=Game.new();root.add_child(g);await process_frame
 g.sound.muted=false;g.sound.music_muted=true
 await tap(g.view.panel.get_node("FrontMenu").actions.Districts)
 var jobs:Button=g.view.panel.get_node_or_null("OpenTestJobs")
 if is_instance_valid(jobs):await tap(jobs)
 var lab:Button=g.view.panel.get_node_or_null("GuardShiftLab")
 ck(is_instance_valid(lab),"actual menu test shift entry")
 if not is_instance_valid(lab):quit(1);return
 await tap(lab)
 var began:=Time.get_ticks_msec()
 while (not is_instance_valid(g.view.guard_lab) or not is_instance_valid(g.view.guard_lab.screen.content)) and Time.get_ticks_msec()-began<120000:await process_frame
 if not is_instance_valid(g.view.guard_lab):quit(1);return
 var t:Control=g.view.guard_lab.screen.content
 while t.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(t):printerr("FAIL check-in fixture");quit(1);return
 var s=t.sound
 s.set_focused(true)
 ck(s._available() and s.power_events==0 and not s.power_voice.playing,"initial power restored silently, live audio available")
 t.night.raids=[];t.night.seconds=310.
 ck(s.POWER_ON is AudioStreamOggVorbis and s.POWER_OFF is AudioStreamOggVorbis,"both real assets imported correctly")
 ck(s.POWER_ON.get_length()>3.0 and s.POWER_OFF.get_length()>3.0 and not s.POWER_ON.loop and not s.POWER_OFF.loop,"finite one-shot on/off samples")
 for i in 40:
  t._guard_heat_started()
  if not t.power_available:break
 await process_frame
 ck(not t.power_available and s.power_events==1 and s.power_voice.playing and s.power_voice.stream==s.POWER_OFF,"actual kettle trip plays OFF exactly once")
 t.set_guard_power_available(false);await process_frame
 ck(s.power_events==1 and s.power_voice.stream==s.POWER_OFF,"duplicate state does not replay")
 ck(not t.yard.lamp.visible and not t.alarm_face.visible,"physical blackout accompanies sound")
 ck(Context.focus(t,"diagnostic"),"actual shield context")
 await tap(t.head_look.primary);await create_timer(.8).timeout
 ck(t.diagnostic_view,"walk-up diagnostic camera")
 await tap(t.diagnostic_button)
 for i in 60:t._process(.1)
 var answers:PackedInt32Array=t.attention.sequence.duplicate()
 ck(answers.size()==5 and not t.attention.reading,"five signals presented")
 for n in answers.size():
  for i in 3:
   if answers[n] & (1<<i):await tap(t.diagnostic_picks[i])
  await tap(t.diagnostic_confirm)
  if n<4:ck(s.power_events==1,"no power cue before confirmed final step")
 ck(t.power_available and s.power_events==2 and s.power_voice.playing and s.power_voice.stream==s.POWER_ON,"real fifth correct press restores lights, plays ON")
 ck(t.yard.lamp.visible and t.alarm_face.visible,"actual fixtures on")
 t.set_guard_power_available(true);ck(s.power_events==2,"duplicate restoration ignored")
 s.set_focused(false);ck(not s.power_voice.playing,"focus loss stops current electricity cue")
 t.set_guard_power_available(false);ck(s.power_events==2,"no playback while unfocused")
 s.set_focused(true);ck(not s.power_voice.playing,"focus restore doesn't replay old state")
 t.set_guard_power_available(true);ck(s.power_events==3 and s.power_voice.playing,"fresh transition still plays")
 s._stop();ck(not s.power_voice.playing,"stop lifecycle cleans power voice")
 print("GUARD POWER AUDIO ",checks-failures,"/",checks)
 g.queue_free();await process_frame;quit(failures)
