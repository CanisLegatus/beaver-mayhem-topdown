extends SceneTree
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
func _initialize()->void:_test.call_deferred()
func _test()->void:
 root.size=Vector2i(640,360)
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var baseline:=AudioServer.bus_count
 for pass_index in 3:
  var t=await mount_table(host)
  if not is_instance_valid(t):return
  var s=t.sound
  if pass_index==0:
   for muted in [false,true,false]:
    host.board.game.sound.muted=muted
    s._process(.016)
    # Isolated mixer ticks with scene clock held still; not whole-frame timing.
    var timings:Array=[]
    for batch in 9:
     var start:=Time.get_ticks_usec()
     for i in 2000:s._process(1./60.)
     timings.append(float(Time.get_ticks_usec()-start)/2000.)
    timings.sort()
    print("AUDIO_BENCH muted=",muted," median_us=",timings[4]," n=",timings.size()*2000)
    if muted:
     for b in s.beds:
      if b.playing:printerr("FAIL muted ambience");quit(2);return
    else:
     if not s.beds.any(func(b):return b.playing):printerr("FAIL resumed ambience");quit(2);return
  host.board.game.sound.muted=false
  s.set_focused(true);s.call_zhuchka(100)
  if not s.player_whistle.playing or s.dog_reply_wait<0:printerr("FAIL whistle not pending");quit(2);return
  s.set_focused(false);s._process(2.)
  if s.dog_reply_wait>=0 or s.player_whistle.playing or s.dog_reply.playing:printerr("FAIL pending call while unfocused");quit(2);return
  var voices:Array=[]
  for n in t.find_children("*","AudioStreamPlayer3D",true,false)+t.find_children("*","AudioStreamPlayer",true,false):voices.append(weakref(n))
  t.queue_free();await process_frame;await process_frame
  if AudioServer.bus_count!=baseline or voices.any(func(w):return w.get_ref()!=null):
   printerr("FAIL leaked voices/private buses pass ",pass_index);quit(2);return
  print("AUDIO_TEARDOWN pass=",pass_index," player_nodes_freed=",voices.size()," bus_delta=",AudioServer.bus_count-baseline)
 print("PASS mounted shift audio mutes/resumes; pending reply cancelled; repeated teardown")
 quit()
func mount_table(host:JobPageContext):
 var hand:=Watch.create_shift(0,13);var n:Dictionary=hand.night
 n.raids=[];n.radio={};n.chatter=[];n.raccoons=R.seed_state(int(n.seed),0,250.)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false);await process_frame
 # Match the actual game Interface.fit_full_frame path.
 t.fit_full_frame(t.get_global_transform_with_canvas().affine_inverse()*root.get_visible_rect())
 await process_frame
 if not Context.checked_in(t):printerr("FAIL check-in fixture");quit(2);return null

 return t
