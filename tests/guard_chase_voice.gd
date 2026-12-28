extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
const Game=preload("res://scripts/game.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",msg)
func click(b:Button)->void:
 if not is_instance_valid(b):check(false,"missing button");return
 for press in [true,false]:
  var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=b.get_global_rect().get_center();e.pressed=press;root.push_input(e,true);await process_frame
 await process_frame
func _test()->void:
 root.size=Vector2i(960,540)
 var g:=Game.new();root.add_child(g);await process_frame;g.sound.muted=false
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 await click(g.view.panel.get_node("GuardShiftLab"))
 var board=g.view.guard_lab
 var seed_value:=1
 while true:
  var plan=Watch.build_plan(seed_value)
  if plan.size()>=2 and int(plan[1][0])-int(plan[0][0])>Watch.COOLDOWN+20:break
  seed_value+=1
 board.contract.shift.night=Watch.create(seed_value);board.screen.shift()
 var t=board.screen.content;check(Context.window(t),"actual lookout gesture");await create_timer(.8).timeout
 var s=t.sound
 check(s.CHASE_CRIES.size()==3 and s.CHASE_CRIES[0]!=s.CHASE_CRIES[1] and s.CHASE_CRIES[1]!=s.CHASE_CRIES[2] and s.CHASE_CRIES[0]!=s.CHASE_CRIES[2],"three actual distinct voice resources")
 var previous:AudioStream
 for i in 2:
  var row:Array=t.night.raids[i];var at:float=float(row[0])+float(row[1])+1.6
  while t.night.seconds<at:
   t.attention.state.energy=1.0 # isolate voice scheduling from fatigue
   t._process(minf(.25,at-float(t.night.seconds)))
  # Deliberately test the command-ready voice path, not hunger at a later raid.
  t.supply_stock.satiety=70.0
  await process_frame;check(not t.dogs_button.disabled,"actual call button enabled")
  var expected:int=s.dog_reply_count+1
  await click(t.dogs_button)
  check(t.night.last=="dogs" and t.night.stage=="flee" and (s.player_whistle.playing or s.dog_reply_wait>=0.),"real dog chase and spatial whistle")
  await create_timer(.38).timeout
  check(s.chase_voice.playing and s.CHASE_CRIES.has(s.chase_voice.stream) and s.chase_voice.stream!=previous,"recorded separate cry plays, nonrepeat")
  previous=s.chase_voice.stream
  await create_timer(.76).timeout
  check(s.dog_reply_count==expected and s.dog_reply.global_position.distance_to(t.cozy.dog.global_position)<.45,"one dog answer from its actual position")
  check(t.night.lost==0,"bag saved")
 g.sound.muted=true;await process_frame;await process_frame
 check(not s.chase_voice.playing,"mute stops extra voice")
 g.queue_free();await process_frame;print("CHASE VOICE: ",checks-failures,"/",checks);quit(1 if failures else 0)
