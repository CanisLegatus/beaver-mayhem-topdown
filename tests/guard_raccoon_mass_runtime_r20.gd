extends SceneTree
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Cast=preload("res://scripts/jobs/guard_raccoons.gd")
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
var checks:=0;var bad:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL R20: ",msg)
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var hand:=Watch.create_shift(0,34)
 hand.night.raids=[];hand.night.radio={};hand.night.chatter=[]
 hand.night.raccoons=R.seed_state(int(hand.night.seed),20,2.)
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false);t.set_process(false);await process_frame
 ck(Context.checked_in(t),"real paid guard entry");t.sound.set_focused(true)
 ck(t.sound._available(),"real sound gate")
 var c=t.raccoons;var p=t.cozy.portals
 var glass_names:Array=[];var door_names:Array=[]
 for i in 20:
  glass_names.append(Cast.pressure_clip(true,i,.9,5.).resource_path.get_file())
  door_names.append(Cast.pressure_clip(false,i,.9,5.).resource_path.get_file())
 ck(glass_names.has("glass_a.ogg") and glass_names.has("glass_b.ogg") and glass_names.has("frame_a.ogg") and glass_names.has("frame_b.ogg") and not glass_names.has("door_knock.ogg"),"window pressure has independently varied pane and frame recordings")
 ck(door_names.has("door_knock.ogg") and not door_names.any(func(item):return str(item).begins_with("glass_") or str(item).begins_with("frame_")),"door pressure has own heavy wood recording")
 for key in ["window_left","window_right"]:p.opened[key]=false;p.windows[key].rotation.y=0.
 c.state.phase="active";c.state.last=40.;t.night.seconds=40.
 for a:Dictionary in c.state.actors:
  a.phase="yard";a.pos=Vector3(float(a.side)*2.,.04,-6.5);a.next=1000.
 var a:Dictionary=c.state.actors[0]
 a.phase="pressure";a.pressure_portal="left";a.pos=Vector3(-.43,1.30,-4.56);a.next=0.
 var first:=-1.;var opened:=-1.
 for i in range(1,270):
  t.night.seconds=40.+i*.125;c.advance(.125)
  if c.pressure_audio_count>0 and first<0.:first=t.night.seconds
  if p.opened.window_left:
   opened=t.night.seconds;break
 ck(first>=0. and opened-first>=10. and opened-first<=30.,"actual window open through existing physical portal after long pressure")
 ck(c.pressure_audio_count>=5,"multiple actual spatial pressure samples")
 await create_timer(.65).timeout
 ck(absf(p.windows.window_left.rotation.y)>.68 and c.apertures().left,"sash actually visibly opened")
 # A single intact sack is selected explicitly for deterministic timing.
 for b:Dictionary in c.state.actors:
  b.path=[];b.index=0;b.phase="yard";b.inside=false;b.pos=Vector3(float(b.side)*2.,.04,-6.5);b.next=1000.
 var pos:Vector3=c._sack_items()[0].pos
 a=c.state.actors[0];a.phase="sack";a.sack_index=0;a.sack_anchor=pos+Vector3(0.,-.021,-.4);a.sack_start=t.night.seconds;a.sack_next=0.;a.pos=Vector3(pos.x,.66,pos.z)
 var start:float=t.night.seconds
 for i in range(1,240):
  t.night.seconds=start+i*.125;c.advance(.125)
 ck(t.night.lost==0 and not t.yard.torn_bags[0].visible,"no premature sack loss")
 t.night.seconds=start+30.;c.advance(.125)
 ck(t.night.lost==1 and not t.yard.bags[0].visible and t.yard.torn_bags[0].visible,"real ledger loss and torn mesh replace actual bag")
 ck(Watch.spares(t.night).size()==5,"loss counted exactly once")
 for i in 8:
  t.night.seconds+=.125;c.advance(.125)
 ck(t.night.lost==1,"no duplicate sack charge")
 # Actual visible animal participates in the existing fictional game hit selection.
 var b:Dictionary=c.state.actors[1];b.phase="yard";b.path=[];b.index=0;b.pos=Vector3(-.4,.04,-6.1);b.inside=false;b.next=1000.
 c._sync_cast(.016)
 var origin:=Vector3(-.4,1.438,-3.573);var dir:Vector3=(c.actors[1].node.global_position+Vector3.UP*.20-origin).normalized()
 var chosen:Dictionary=t.salt._target_in_sight(origin,dir,70.)
 ck(chosen.get("raccoon",-1)==1,"animal is separately selected by game aiming")
 if chosen.get("raccoon",-1)==1:t.salt._settle_shot(chosen,true)
 ck(b.get("permanent_retreat",false),"actual game hit handler permanently retires the animal")
 # Trophy visibility follows state; save reuses the actual supported codec state.
 c.state.actors[2].trophy_helmet=true;c._sync_cast(.016)
 ck(c.actors[2].helmet.visible,"helmet attached to real raccoon rig")
 ck(R.valid(bytes_to_var(var_to_bytes(c.state))),"extended state survives serialization")
 print("R20 MASS RUNTIME ",checks-bad,"/",checks," pressure seconds=",opened-first," audio=",c.pressure_audio_count," lost=",t.night.lost)
 t.sound.set_focused(false)
 for v in c.pressure_voices:v.stop()
 for v in c.voices:v.stop()
 host.queue_free()
 for i in 4:OS.delay_msec(30);await process_frame
 quit(int(bad>0))
