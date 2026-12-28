extends SceneTree
const PowerFixture=preload("res://tests/guard_power_fixture.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Cards=preload("res://scripts/jobs/freecell.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
var table:Control
var checks:=0
var fails:=0
var capture:=""
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:fails+=1;printerr("FAIL: ",msg)
 else:print("PASS: ",msg)
func tap(button:Button)->void:
 for pressed in [true,false]:
  var e:=InputEventScreenTouch.new();e.position=button.get_global_rect().get_center();e.pressed=pressed;e.index=2
  root.push_input(e,true);await process_frame
  table._process(.05)
func shot(name:String)->void:
 if capture.is_empty():return
 RenderingServer.render_loop_enabled=true
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(capture.path_join(name+".png"))
 RenderingServer.render_loop_enabled=false
func yard_on()->bool:
 return table.yard.lamp.visible and table.yard.lamp.light_energy>1.3 and table.yard.yard_spots.size()==2 and table.yard.yard_spots.all(func(l):return l.visible and l.light_energy>3.5)
func yard_off()->bool:
 return not table.yard.lamp.visible and table.yard.lamp.light_energy==0.0 and table.yard.yard_spots.all(func(l):return not l.visible and l.light_energy==0.0)
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture=a.trim_prefix("capture=")
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 var watch:=Cards.create(25);watch.night=Watch.create(25);watch.night.raids=[];watch.night.seconds=Watch.DURATION*.46
 table=Table.new();table.setup(watch,func(_action):pass,false);root.add_child(table)
 table.set_process(false);await process_frame
 if not capture.is_empty():RenderingServer.render_loop_enabled=false
 PowerFixture.all_on(table)
 table._set_view(true,false);table._process(.15)
 ck(yard_on(),"all three real courtyard fixtures powered at night")
 await shot("yard-before")
 # Simulate the player's actual kettle fault through the existing controller.
 table.power_grid.state.recovery=0.
 table.power_grid.state.hazard=table.power_grid.threshold()
 table._advance_guard_power(.1)
 table._process(.15)
 ck(not table.attention.state.power and not table.tea.power_available and yard_off(),"feeder fault turns off all three lights")
 ck(table.shed_light.light_energy==0.0 and not table.alarm_face.visible,"desk lamp and electric clock off")
 await shot("yard-blackout")
 ck(Context.focus(table,"diagnostic"),"real shield offers contextual inspection")
 await tap(table.head_look.primary);await create_timer(.8).timeout
 ck(table.diagnostic_view,"walk-up diagnostic camera")
 await tap(table.diagnostic_button)
 # Let all five symbols run through the same active clock as gameplay.
 for i in 60:table._process(.1)
 ck(not table.attention.reading and table.attention.sequence.size()==5,"five signals presented")
 var answers:PackedInt32Array=table.attention.sequence.duplicate()
 for n in answers.size():
  for i in 3:
   if answers[n] & (1<<i):await tap(table.diagnostic_picks[i])
  await tap(table.diagnostic_confirm)
  if n<4:ck(table.attention.step==n+1 and yard_off(),"step %d of 5 confirmed; yard stays dark"%(n+1))
 ck(table.power_available and table.attention.state.power and table.tea.power_available,"fifth correct pattern restores the whole electrical circuit")
 ck(yard_off() and table.shed_light.light_energy==0. and table.alarm_face.visible,"repair restores mains and clock but no automatic lighting")
 PowerFixture.all_on(table)
 ck(yard_on() and table.shed_light.light_energy>1.0,"manual breakers restore lighting")
 await create_timer(.8).timeout;await shot("repair-success")
 table._set_view(true,false);table._process(.15);await shot("yard-restored")
 ck(yard_on(),"all exterior fixtures remain lit when player returns to window")
 print("GUARD REAL YARD REPAIR ",checks-fails,"/",checks)
 table.queue_free();await process_frame;quit(fails)
