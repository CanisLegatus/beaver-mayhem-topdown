extends SceneTree
const Game=preload("res://scripts/game.gd")
const Gate=preload("res://scripts/jobs/guard_lab_gate.gd")
var failures:=0
var checks:=0
func _initialize()->void:_run.call_deferred()
func _check(v:bool,msg:String)->bool:
 checks+=1
 if not v:failures+=1;printerr("FAIL guard lab: ",msg)
 return v
func _click(b:Button)->void:
 var at:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var e:=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT;e.position=at;e.pressed=pressed
  root.push_input(e,true);await process_frame
 await process_frame
# Hold only weak references. AudioStreamPlayer.stop() queues playback removal
# in AudioServer; the mixer/updater, not the booth, can own it for a few frames.
func _watch_audio(owner:Node,cycle:int)->Dictionary:
 var sound=owner.view.guard_lab.screen.content.sound
 for _frame in 5:await process_frame
 var player:AudioStreamPlayer=sound.beds[0]
 if not _check(player.playing and player.has_stream_playback(),"ambience actually plays on cycle "+str(cycle)):return {}
 var state:Dictionary={"sound":weakref(sound),"player":weakref(player),"clip":weakref(player.stream),
  "playback":weakref(player.get_stream_playback()),"bed":sound.bed_bus,"traffic":sound.traffic_bus}
 _check(AudioServer.get_bus_index(state.bed)>0 and AudioServer.get_bus_index(state.traffic)>0,
  "shift owns both acoustic buses on cycle "+str(cycle))
 return state

func _released(state:Dictionary,cycle:int)->void:
 if state.is_empty():return
 var which:=" on cycle "+str(cycle)
 _check(state.sound.get_ref()==null and state.player.get_ref()==null,"booth and its player freed"+which)
 _check(AudioServer.get_bus_index(state.bed)<0 and AudioServer.get_bus_index(state.traffic)<0,
  "booth's acoustic buses removed"+which)
 # There is no delay in the game. Keep the test tree ticking long enough for
 # queued audio removals to drain, then fail if the runtime still owns them.
 await create_timer(.24,true,false,true).timeout
 _check(state.clip.get_ref()==null and state.playback.get_ref()==null,"recording and playback released"+which)

func _run()->void:
 root.size=Vector2i(960,540)
 var g:=Game.new()
 root.add_child(g);await process_frame
 var enabled:=Gate.enabled()
 if enabled:_check(g.lab_front and g.level==null and g.experiment_gate==null,"no atlas or generation before menu")
 if not _check(g.mode=="menu","front screen ready"):quit(1);return
 var front=g.view.panel.get_node("FrontMenu")
 await _click(front.actions.Districts)
 _check(g.mode=="test_options","actual front menu opens tests")
 var b:Button=g.view.panel.get_node_or_null("GuardShiftLab")
 _check(is_instance_valid(b)==enabled,"lab entry exists only with dedicated feature")
 if enabled and is_instance_valid(b):
  var cash:int=g.money
  g.sound.muted=false
  await _click(b)
  if _check(is_instance_valid(g.view.guard_lab),"actual menu click creates disposable shift"):
   var s=g.view.guard_lab.screen
   _check(g.mode=="jobs" and s.page=="shift" and s.content.tea!=null and s.content.cozy.dog!=null,"real guard station is playable")
   _check(s.content.sound._available(),"real guarded sound and Foley are audible")
   _check(g.level==null and g.experiment_gate==null and g.work_board.contract.is_empty(),"no world or persistent campaign contract was created")
   await _click(s.content.dog_button);await _click(s.content.durak_button)
   _check(is_instance_valid(s.content.durak_panel) and s.content.durak_panel.visible,"cards open via actual controls")
   g.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST);await process_frame;await process_frame
   _check(g.mode=="jobs" and not s.content.durak_panel.visible,"Android Back puts cards aside")
   var first:=await _watch_audio(g,1)
   await _click(s.content.back_button);await process_frame
   _check(g.mode=="test_options" and not is_instance_valid(g.view.guard_lab) and g.money==cash,"back returns to tests, no pay")
   await _released(first,1)
   for cycle in [2,3]:
    await _click(g.view.panel.get_node("GuardShiftLab"))
    if not _check(is_instance_valid(g.view.guard_lab),"actual menu click reopens lab on cycle "+str(cycle)):break
    var state:=await _watch_audio(g,cycle)
    g.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
    await process_frame;await process_frame;await process_frame
    _check(g.mode=="test_options" and not is_instance_valid(g.view.guard_lab) and g.money==cash,
     "Android Back closes the shift and returns to tests on cycle "+str(cycle))
    await _released(state,cycle)
 print("Guard lab entry [feature=",enabled,"]: ",checks-failures,"/",checks)
 g.queue_free();await process_frame
 # The same queue also owns the general menu music and button click.
 if enabled:await create_timer(.24,true,false,true).timeout
 quit(1 if failures>0 else 0)
