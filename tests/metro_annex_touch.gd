extends "res://tests/metro_authored_runtime.gd"
## Released station route, real viewport touches (including a second finger),
## physical leaves, both sides, incoming/outgoing cues and old train flow.

func _annex_voices(cue:String)->int:
 var n:=0
 for voice in station.one_shots:
  if is_instance_valid(voice) and not voice.is_queued_for_deletion() and voice.get_meta(&"metro_cue","")==cue and voice.stream!=null:
   n+=1
 return n

func _annex_tick(seconds:float)->void:
 for i in ceili(seconds/.035):station._advance(.035)

func _annex_tap(index:int,walk_held:bool)->void:
 var walking:=Vector2(130.,340.)
 if walk_held:_touch(walking,true,0)
 var at:Vector2=station.action.get_global_rect().get_center()
 _touch(at,true,index)
 await process_frame
 _touch(at,false,index)
 if walk_held:_touch(walking,false,0)
 await process_frame

func _film_wait(frames:int)->void:
 for i in frames:
  station._advance(1./30.)
  await process_frame

func _film_demo(leaf:Dictionary)->void:
 print("ANNEX_CLIP_START ",Engine.get_process_frames())
 await _film_wait(12)
 await _annex_tap(4,true)
 await _film_wait(42)
 await _annex_tap(4,true)
 await _film_wait(48)
 print("ANNEX_CLIP_END ",Engine.get_process_frames())
 _check(is_zero_approx(leaf.a),"filmed opening and closing returned leaf to original state")

func run_door(name_:String,point:Vector2,through:Vector2)->bool:
 var idx:=-1
 var annex=station.gallery.authored.annex
 for i in annex.leaves.size():
  if annex.leaves[i].node.name==name_:idx=i
 if idx<0:return false
 var leaf:Dictionary=annex.leaves[idx]
 if not _walk(point):print("Cannot reach ",name_," ",station.pose);return false
 station._advance(.085)
 var center:=Vector2(leaf.p.x,leaf.p.y+leaf.width*.50)
 var suffix:=str(leaf.node.name)
 var pre:=_annex_voices("annex_open")
 var gmuted:bool=g.sound.muted
 g.sound.muted=false
 _check(not station._can_move(center),suffix+" closed leaf physically solid")
 _check(station._near_door()==idx and station.action.visible,suffix+" live button from outside")
 if name_=="wc":
  station.yaw=-PI*.5;station._advance(.005);await _screen(style+"-door-closed")
  # Cancelling by sliding away must not activate the leaf or play a cue.
  var at:Vector2=station.action.get_global_rect().get_center()
  _touch(at,true,5)
  await process_frame
  _touch(at-Vector2(0.,120.),false,5)
  _annex_tick(.10)
  _check(is_zero_approx(leaf.goal) and _annex_voices("annex_open")==pre,"cancelled tap leaves the door and audio unchanged")
  if "record-door" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
   await _film_demo(leaf)
   pre=_annex_voices("annex_open")
 await _annex_tap(4,true)
 _annex_tick(.82)
 var opened:bool=absf(leaf.a)>deg_to_rad(85.)
 _check(opened,suffix+" first tap of second finger opens fully")
 _check(_annex_voices("annex_open")==pre+1,suffix+" one independent opening recording")
 if name_=="wc":await _screen(style+"-door-open")
 if not opened or not _walk(through):return false
 _check(station._near_door()==idx and station.action.visible,suffix+" stable close target from inside")
 var closing:=_annex_voices("annex_close")
 await _annex_tap(4,true)
 _annex_tick(.83)
 if leaf.blocked:
  _check(is_zero_approx(leaf.goal) and not is_zero_approx(leaf.a),"requested close safely waits for player")
  _check(_annex_voices("annex_close")==closing,"blocked leaf does not fake a latch click")
  if not _walk(through+Vector2(0.,.43)) or not _walk(through+Vector2(.44,.43)):
   print("Could not move away from occupied ",suffix," at ",station.pose);return false
  _annex_tick(.85)
 _check(is_zero_approx(leaf.a) and not station._can_move(center),suffix+" closes on first inside touch; barrier restored")
 _check(_annex_voices("annex_close")==closing+1,suffix+" one independent closing recording")
 # Reopen through the actual button again. The parent test then revisits
 # each open threshold and continues onto the train normally.
 if name_=="wc":
  # Approach just inside the default swing. The earlier leaf jammed here
  # even though its button accepted the command.
  if not _walk(center+Vector2(.33,-.01)):return false
  station._advance(.085)
 await _annex_tap(4,true)
 _annex_tick(.85)
 print("REOPEN ",suffix," here=",station.pose," shown=",station.action.text," door=",station.door_action_index," a=",leaf.a," goal=",leaf.goal," blocked=",leaf.blocked)
 _check(absf(leaf.a)>deg_to_rad(85.),suffix+" opens again from inside")
 if name_=="wc":
  _check(leaf.a<deg_to_rad(-85.),"obstructed inward arc opens away toward clear hall")
  _check(not station._can_move(Vector2(leaf.p.x-.57,leaf.p.y)), "outward leaf is solid in the old concourse region")
  await _screen(style+"-door-outward")
 if not _walk(through):return false
 g.sound.muted=gmuted
 return absf(leaf.a)>deg_to_rad(85.)
