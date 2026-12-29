extends SceneTree
# Isolated actual Table/Head/Walk UI path, measured with the watch paused.
# Measures synchronous CPU only; not a substitute for phone frame times.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
class GameSoundState extends RefCounted:
 var muted:=false
class GameContext extends RefCounted:
 var mode:="jobs"
 var sound:=GameSoundState.new()
class JobBoardContext extends RefCounted:
 var game:=GameContext.new()
class JobPageContext extends Control:
 var page:="shift"
 var board:=JobBoardContext.new()
var baseline:bool="baseline" in OS.get_cmdline_user_args()
var toggles:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func _signal_toggle()->void:toggles+=1
func stats(samples:Array)->Dictionary:
 var sorted:=samples.duplicate();sorted.sort()
 var total:=0
 for x:int in sorted:total+=x
 return {"mean_us":roundi(float(total)/sorted.size()),"p50_us":sorted[sorted.size()/2],"p95_us":sorted[floori(sorted.size()*.95)]}
func snap(t:Control)->Dictionary:
 var h=t.head_look;var result:Dictionary={}
 for key in ["view_button","dog_button","lamp_button","durak_button","zhuchka_pet_button","tea_button","drink_button","clock_button","undo_button","stack_button","reset_button","new_button","book_button","dogs_button","diagnostic_button"]:
  var b:Button=t.get(key)
  result[key]=[b.visible,b.disabled,b.text]
 for key in ["primary","secondary","back"]:
  var b:Button=h.get(key);result[key]=[b.visible,b.disabled,b.text]
 result.title=t.title_label.text
 result.status=t.status.text
 result.tool=h.tool
 return result
func run(t:Control,scenario:String)->void:
 for i in 10:t._refresh_watch()
 var expected:=snap(t)
 toggles=0
 var watch_times:Array=[]
 for i in 300:
  var begin:=Time.get_ticks_usec()
  t._refresh_watch()
  watch_times.append(Time.get_ticks_usec()-begin)
 var count:=toggles
 if not baseline and (count!=0 or snap(t)!=expected):
  failures+=1;printerr("FAIL unstable settled watch HUD: ",scenario," transient signals=",count)
 var head_times:Array=[];toggles=0
 for i in 300:
  var begin:=Time.get_ticks_usec()
  t.head_look.refresh()
  head_times.append(Time.get_ticks_usec()-begin)
 if not baseline and toggles!=0:
  failures+=1;printerr("FAIL unstable radial HUD: ",scenario)
 print("HUD_PROFILE ",scenario," watch=",JSON.stringify(stats(watch_times))," head=",JSON.stringify(stats(head_times))," toggles=",count," head_toggles=",toggles," equal=",snap(t)==expected," snapshot=",JSON.stringify(expected))
func _test()->void:
 root.size=Vector2i(640,360)
 var hand:=Watch.create_shift(0,13);var n:Dictionary=hand.night
 n.raids=[];n.radio={};n.chatter=[];n.raccoons=R.seed_state(int(n.seed),0,250.)
 var host:=JobPageContext.new();root.add_child(host)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false);await process_frame
 for key in ["view_button","dog_button","lamp_button","durak_button","zhuchka_pet_button","tea_button","drink_button","clock_button","undo_button","stack_button","reset_button","new_button","book_button","dogs_button","diagnostic_button"]:
  t.get(key).visibility_changed.connect(_signal_toggle)
 run(t,"before_checkin")
 if not Context.checked_in(t):printerr("FAIL check-in fixture");quit(2);return
 run(t,"desk")
 var before:=snap(t)
 t._new_deal()
 if not t.guard_overlay_open() or t.head_look.primary.visible or t.dogs_button.visible:
  failures+=1;printerr("FAIL modal opening hid wrong controls")
 run(t,"deal_modal")
 if not t.close_guard_overlay() or snap(t)!=before:
  failures+=1;printerr("FAIL modal closing did not restore exact desk controls")
 t.head_look._start_look()
 run(t,"desk_free_look")
 t.salt.aimed=true;run(t,"battle_fixed_pose");t.salt.aimed=false
 var w=t.head_look.walk
 w.active=true;w.suspended=false;w._reset_motion(Vector3(.1,0.,-2.4));w._set_outdoor(false);t.head_look.looking=true
 run(t,"walk_interior")
 w._reset_motion(Vector3(2.42,.04,-8.2));w._set_outdoor(true)
 run(t,"walk_yard")
 t.sound.set_focused(false);host.queue_free()
 for i in 3:await process_frame
 print("HUD settled visibility regression: ",7-failures,"/7")
 quit(0 if failures==0 else 1)
