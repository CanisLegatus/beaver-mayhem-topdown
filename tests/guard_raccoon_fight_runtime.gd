extends SceneTree
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Logic=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
class SoundStub extends RefCounted:
 var muted=false
class GameStub extends RefCounted:
 var mode="jobs"
 var sound=SoundStub.new()
class BoardStub extends RefCounted:
 var game=GameStub.new()
class FixturePage extends Control:
 var page="shift"
 var board=BoardStub.new()
var checks:=0
var bad:=0
var capture:=""
var video:=false
func ck(value:bool,what:String)->void:
 checks+=1
 if not value:bad+=1;printerr("FAIL fight runtime: ",what)
func _initialize()->void:_test.call_deferred()
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(640,360)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=")
  elif arg=="video":video=true
 var hand:=Watch.create_shift(0,23)
 hand.night.raids=[];hand.night.radio={};hand.night.chatter=[]
 hand.night.raccoons=Logic.seed_state(int(hand.night.seed),2,2.)
 var t:=Table.new();t.supply_stock=Stock.fresh();t.supply_stock.satiety=90.
 t.durak_wallet.assign([func():return 100,func(_delta):return true])
 var host:=FixturePage.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 host.add_child(t);t.setup(hand,func(_action):pass,false);t.set_process(false)
 await process_frame
 if not Context.checked_in(t):printerr("FAIL check-in fixture");quit(2);return
 t.sound.set_focused(true)
 ck(t.sound._available(),"real guard sound gate available")
 var c=t.raccoons
 # Repro fixture for a real floor intruder that has already climbed through
 # an open window. No fake animals: use the same imported actors, state and
 # actual dog decision/animation in the paid guard booth.
 t.night.seconds=52.;c.state.last=52.;c.state.phase="active"
 var a:Dictionary=c.state.actors[0]
 a.inside=true;a.phase="inside";a.pos=Vector3(.0,.04,-2.25);a.path=[];a.index=0;a.next=62.;a.loot_next=62.
 a.entry_portal="left"
 c.state.actors[1].at=400.
 if not capture.is_empty():
  t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
  t.camera.global_transform=Transform3D(Basis.looking_at(Vector3(.0,.43,-2.25)-Vector3(.9,1.53,-1.42)),Vector3(.9,1.53,-1.42))
  t.camera.fov=62.
 var saw_fight:=false;var motion_distance:=0.;var prev:=Vector3.ZERO;var frame:=0
 # Simulate contiguous real time; only setup is expedited.
 for i in range(1,361):
  t.night.seconds+=1./60.;c.advance(1./60.)
  if c.fight.active:
   if not saw_fight:
    saw_fight=true;prev=t.cozy.dog.global_position
   motion_distance+=t.cozy.dog.global_position.distance_to(prev);prev=t.cozy.dog.global_position
   if not capture.is_empty() and DisplayServer.get_name()!="headless" and (video and i%4==0 or not video and i%90==0):
    t.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
    await process_frame;RenderingServer.force_draw(false);await process_frame;RenderingServer.force_draw(false)
    var notice:Texture2D=root.get_texture()
    var path:=capture.path_join("fight-%04d.png"%frame);frame+=1
    ck(notice.get_image().save_png(path)==OK,"native frame")
    t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
  if i%60==0 and capture.is_empty():await process_frame
 ck(saw_fight and c.fight.active and c.fight.visible,"actual dog and loaded raccoon fight within game")
 ck(motion_distance>3.0,"dog actually whirls during confrontation")
 ck(not t._guard_dog_action_ready(),"manual call blocked in actual fight")
 var actor:Node3D=c.actors[0].node
 ck(actor.global_position.distance_to(t.cozy.dog.global_position)>.28,"separate actual animal roots inside cloud")
 ck(c.state.actors[0].inside,"fight uses actual intruder")
 ck(c.fight_audio_count>=8 and c.fight_takes.all(func(n):return n>=2),"three independent recorded audio layers played more than once")
 t.night.seconds+=12.
 for j in 180:
  t.night.seconds+=1./60.;c.advance(1./60.)
 ck(not c.fight.active and not c.fight.visible,"dust and paired choreography clean up")
 ck(c.fight_voices.all(func(a):return not a.playing),"fight audio stops on exit")
 print("RACCOON FIGHT RUNTIME %d/%d frames=%d motion=%.2f"%[checks-bad,checks,frame,motion_distance])
 for v in c.voices:v.stop()
 for v in c.fight_voices:v.stop()
 t.sound.set_focused(false);host.queue_free()
 for i in 4:
  OS.delay_msec(30);await process_frame
 quit(int(bad>0))
