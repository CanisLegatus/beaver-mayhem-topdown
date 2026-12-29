extends SceneTree
const PowerFixture=preload("res://tests/guard_power_fixture.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
# Actual table, view/camera transition and Android-style touch, not a pure puzzle mock.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Cards=preload("res://scripts/jobs/freecell.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Attention=preload("res://scripts/jobs/guard_attention.gd")
var checks:=0
var failures:=0
var table:Control
var capture_dir:=""
func _initialize()->void:_test.call_deferred()
func _check(v:bool,msg:String)->void:
 checks+=1
 if not v:failures+=1;printerr("FAIL guard attention: "+msg)
func _still(stem:String)->void:
 if capture_dir.is_empty():return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(capture_dir.path_join(stem+".png"))
func _tap(button:Button)->void:
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=button.get_global_rect().get_center();event.pressed=pressed;event.index=3
  root.push_input(event,true);await process_frame
func _drink()->void:
 _check(Context.focus(table,Context.drink_target(table)),"context points to physical drink")
 await _tap(table.head_look.primary)
func _repair_focus()->void:
 _check(Context.focus(table,"diagnostic"),"right-wall shield has visible contextual repair action")
 await _tap(table.head_look.primary)
func _enter(mask:int)->void:
 for i in 3:
  if mask & (1<<i):await _tap(table.diagnostic_picks[i])
 await _tap(table.diagnostic_confirm)
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture_dir=a.trim_prefix("capture=")
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 var mood:Dictionary={};var styles:Dictionary={}
 for seed_value in range(1,151):
  var n:=Watch.create(seed_value);mood[n.raids.size()]=true
  for i in n.raids.size():
   n.index=i;styles[Watch.visitor_style(n)]=true
 _check(mood.size()>=3 and styles.size()==3,"all three thief profiles and variable visit counts")
 for approach in [3,9,16]:
  var n:=Watch.create(1)
  n.raids=[[33,approach,7,0,1,0,0]]
  _check(Watch.tick(n,33.0).is_empty() and n.stage=="approach","no spawn cue")
  _check(Watch.tick(n,.65).has("warning")== (approach==3),"late footsteps exclusive to runner")
  var cues:=Watch.tick(n,approach-.65+.50)
  _check(cues.has("grab")== (approach==9), "only normal profile cues contact")
 # Independent real-time phases at two frame rates, with explicit checks of
 # hold length and smoothness across accelerated virtual watch time.
 for fps in [30,60]:
  var sleepy:=Attention.new();sleepy.setup(Watch.create(7));sleepy.state.energy=.32
  var previous:=0.0;var max_delta:=0.0;var dark_run:=0.0;var holds:Array[float]=[];var yawns:=0;var frames:=0
  while not sleepy.sleeping() and frames < ceili((Attention.AWAKE_TIME*Attention.DROWSY_ENERGY+1.0)*fps):
   sleepy.advance(1.0/fps);frames+=1
   var v:=sleepy.veil(float(frames)*200.0)
   max_delta=maxf(max_delta,absf(v-previous));previous=v
   if sleepy.take_yawn():yawns+=1
   if v>.99:dark_run+=1.0/fps
   elif dark_run>0.0:holds.append(dark_run);dark_run=0.0
  _check(max_delta<.075,"no sudden brightness jumps at %d Hz"%fps)
  _check(holds.size()>=3 and holds[0]>=1.0 and holds[-1]>holds[0]+.5,"progressively longer closures at %d Hz"%fps)
  _check(sleepy.sleeping() and yawns>=3,"exhaustion eventually triggers actual sleep after yawns at %d Hz"%fps)
 var week:=Watch.create(8)
 var reset:=Attention.new();reset.setup(week)
 _check(not reset.heat_started() and reset.state.power,"boiling no longer rolls independent outage")
 reset.state.power=false
 _check(not reset.state.power,"feeder outage recorded")
 var restored:=Attention.new();restored.setup(week)
 _check(not restored.state.power,"outage survives reconstruction of controller")
 var mixed:=Cards.create(11);mixed.night=Watch.create(11)
 mixed.night.raids=[[45,3,7,0,1,0,0]]
 table=Table.new();table.setup(mixed,func(_action):pass,false);root.add_child(table)
 table.set_process(false);await process_frame
 var tea:Node=table.tea
 await _still("01-desk")
 await _drink()
 tea.advance(17.5)
 _check(tea.heating,"interactive heating is not ready at 17.5 seconds")
 tea.advance(.6);table._refresh_watch()
 _check(not tea.heating and tea.heat>.99,"interactive heating ready after 18 seconds")
 table.attention.state.energy=.22
 await _drink();tea.advance(1.4);table._refresh_watch()
 await _drink();tea.advance(3.75);table._refresh_watch()
 _check(is_equal_approx(table.attention.state.energy,.35),"actual cup sip restores energy")
 table.attention.state.energy=.28
 table.attention.advance(.01)
 _check(table.attention.take_yawn() and not table.attention.take_yawn(),"one yawn per drowsiness episode")
 table.attention.advance(.55)
 _check(table.attention.veil()<.02,"yawn precedes closing")
 table.attention.advance(.45)
 _check(table.attention.veil()>.35 and table.attention.veil()<.65,"smooth closure midway")
 table._guard_attention_visuals(false,0.0);await _still("01b-lids-half")
 table.attention.advance(.46)
 _check(table.attention.veil()>.99,"eyes fully closed")
 table._guard_attention_visuals(false,0.0);await _still("01c-lids-closed")
 table.attention.advance(.8)
 _check(table.attention.veil()>.99,"closure held for more than a fleeting blink")
 table.attention.state.energy=0.0
 table._process(.01)
 _check(table._guard_asleep(),"sleep begins at exhaustion")
 table._process(.5)
 _check(table.eyelids.color.a>.95 and table.eyelids.mouse_filter==Control.MOUSE_FILTER_STOP,"sleep blocks actual touch and darkens screen")
 await _still("02-sleep")
 await _tap(table.salt.toggle)
 _check(not table.night.outside,"yard view cannot be opened during sleep")
 for i in 7:table._process(.5)
 _check(not table._guard_asleep() and table.eyelids.color.a<.05,"automatically wakes after compressed sleep")
 _check(is_equal_approx(table.night.seconds,120.01) and table.night.lost==1,"yard watch advances 120 active seconds including a real raid")
 # Reproduce successful logical repair with the desk light left off.
 table.lamp_on=false
 table.set_guard_power_available(false);table._refresh_watch()
 _check(not tea.power_available and Context.focus(table,"diagnostic"),"outage cuts kettle and offers repair")
 await _still("03-power-out")
 await _repair_focus();await create_timer(.62).timeout
 _check(table.diagnostic_view and table.diagnostic_button.text=="Начать ремонт","reaches right-wall repair view")
 await _still("04-closed-panel")
 await _tap(table.diagnostic_button);await create_timer(.45).timeout
 if not table.diagnostic.open or not table.attention.reading:_check(false,"repair starts");quit(1);return
 var sequence:PackedInt32Array=table.attention.sequence
 var unique:Dictionary={}
 _check(sequence.size()==5 and table.diagnostic.hinge.rotation.y< -1.6,"real lid swings into booth and five symbols begin")
 _check(table.attention.lamps()==0,"intro has no lamp")
 for i in sequence.size():
  table.attention.elapsed=Attention.INTRO+(Attention.PULSE+Attention.GAP)*i+.06
  table._refresh_diagnostic()
  unique[table.attention.lamps()]=true
  _check(table.diagnostic.tint_cache==sequence[i],"physical emissive lamps mirror symbol "+str(i))
 _check(unique.size()==5 and not unique.has(0),"all five nonempty symbols distinct")
 await _still("05-diagnostic-pulse")
 table.attention.update(8.0);table._refresh_diagnostic()
 await _enter(2 if sequence[0]==1 else 1)
 _check(table.attention.retry and table.attention.sequence!=sequence and table.attention.reading,"wrong answer rolls another preview")
 table.attention.update(8.0);table._refresh_diagnostic()
 await _still("06-repair-input")
 sequence=table.attention.sequence.duplicate()
 for i in sequence.size():
  await _enter(sequence[i])
  if i<4:_check(table.attention.step==i+1 and not table.power_available,"accepted %d/5"%(i+1))
 _check(table.power_available and tea.power_available and not table.diagnostic.open and not table.diagnostic_view,"real touch sequence restores kettle and closes panel")
 _check(table.attention.state.power and table.yard.power_available and not table.lamp_on and table.shed_light.light_energy==0.0 and table.alarm_face.visible,"fifth success restores mains but lighting remains manually off")
 await create_timer(.65).timeout;await _still("07-power-restored")
 # Simulate live (non-frozen) frame updates during actual button holds.
 table.attention.state.energy=1.0
 table.set_guard_power_available(false);table._refresh_watch()
 await _repair_focus();await create_timer(.65).timeout
 await _tap(table.diagnostic_button)
 table.attention.update(8.0);table._refresh_diagnostic()
 var second:PackedInt32Array=table.attention.sequence.duplicate()
 for mask in second:
  for i in 3:
   if mask & (1<<i):await _tap(table.diagnostic_picks[i]);table._process(.05)
  await _tap(table.diagnostic_confirm);table._process(.05)
 _check(table.power_available and table.yard.power_available and table.shed_light.light_energy==0.0,"second outage restores with refresh between finger presses")
 print("Guard attention: ",checks-failures,"/",checks)
 table.queue_free();await process_frame;quit(1 if failures>0 else 0)
